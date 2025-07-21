#!/bin/bash
#
# check_cycles.sh
# 순환 의존성 검출 스크립트
#
# Dependencies.swift를 파싱하여 모듈 간 의존성 관계를 추출하고,
# tsort를 이용하여 순환 의존성(Cycle)이 있는지 검사합니다.
#

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEAM_DIR="${SCRIPT_DIR}/../Tuist/ProjectDescriptionHelpers/Team"
DEPS_FILE="${TEAM_DIR}/Dependencies.swift"

# 색상 정의
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo ""
echo "=========================================="
echo "🔍 Checking Cyclic Dependencies"
echo "=========================================="
echo ""

# Dependencies.swift 파일 존재 확인
if [ ! -f "$DEPS_FILE" ]; then
    echo -e "${RED}❌ Error: Dependencies.swift not found at $DEPS_FILE${NC}"
    exit 1
fi

# Dependencies+*.swift 목록 수집 (없으면 빈 배열)
shopt -s nullglob
EXT_FILES=("$TEAM_DIR"/Dependencies+*.swift)
shopt -u nullglob

# dependency_key 정책 검사 (파일명 == public static let key)
for file in "${EXT_FILES[@]}"; do
    expected_key="$(basename "$file")"
    expected_key="${expected_key#Dependencies+}"
    expected_key="${expected_key%.swift}"
    actual_key="$(sed -n 's/.*public static let[[:space:]]\([a-zA-Z0-9_]*\).*/\1/p' "$file" | head -n 1)"
    if [ -z "$actual_key" ]; then
        echo -e "${RED}❌ Error: dependency key not found in $file${NC}"
        exit 1
    fi
    if [ "$actual_key" != "$expected_key" ]; then
        echo -e "${RED}❌ Error: dependency_key policy violation${NC}"
        echo "   File: $file"
        echo "   Expected Key: $expected_key"
        echo "   Actual Key:   $actual_key"
        exit 1
    fi
done

# 임시 파일 생성
TEMP_EDGES=$(mktemp)
trap "rm -f $TEMP_EDGES" EXIT

# Dependencies.swift + Dependencies+*.swift 파싱
# 형식: public static let {모듈명}: [Dependency] = [ .core("의존모듈") ]
# 출력: "모듈명 의존모듈명" (tsort 입력 형식)

# camelCase를 PascalCase로 변환하는 함수 (macOS 호환)
to_pascal_case() {
    local input=$1
    # 첫 글자를 대문자로 변환
    echo "$input" | awk '{print toupper(substr($0,1,1)) substr($0,2)}'
}

# 현재 처리 중인 모듈 이름
current_module=""

# 각 파일의 라인 처리
FILES=("$DEPS_FILE" "${EXT_FILES[@]}")
for file in "${FILES[@]}"; do
    current_module=""
    while IFS= read -r line; do
        # 모듈 정의 라인: public static let {모듈명}:
        if echo "$line" | grep -q "public static let"; then
            module_name=$(echo "$line" | sed -n 's/.*public static let \([a-zA-Z0-9_]*\):.*/\1/p')
            if [ -n "$module_name" ]; then
                current_module=$(to_pascal_case "$module_name")
            fi
        fi

        # 의존성 라인: .core("의존모듈") 또는 .core(name: "의존모듈", path: ...)
        if echo "$line" | grep -q '\.core(' && [ -n "$current_module" ]; then
            # 주석 라인인지 확인
            if echo "$line" | grep -q '^\s*//'; then
                continue
            fi
            # .core(name: "ModuleName", path: ...) 패턴 우선
            dep_module=$(echo "$line" | sed -n 's/.*\.core(name:[[:space:]]*"\([^"]*\)".*/\1/p')
            if [ -z "$dep_module" ]; then
                # .core("ModuleName") 패턴
                dep_module=$(echo "$line" | sed -n 's/.*\.core("\([^"]*\)").*/\1/p')
            fi
            if [ -n "$dep_module" ]; then
                # tsort 입력 형식: "의존하는모듈 의존되는모듈"
                echo "$current_module $dep_module" >> "$TEMP_EDGES"
            fi
        fi
    done < "$file"
done

# 의존성이 없는 경우
if [ ! -s "$TEMP_EDGES" ]; then
    echo -e "${GREEN}✅ No dependencies found. No cycles possible.${NC}"
    echo ""
    exit 0
fi

echo "📋 Detected dependencies:"
cat "$TEMP_EDGES" | while read -r line; do
    echo "   $line"
done
echo ""

# tsort로 순환 의존성 검사
TSORT_OUTPUT=$(tsort "$TEMP_EDGES" 2>&1)
TSORT_EXIT=$?

# tsort는 순환이 있어도 exit code 0을 반환하므로, stderr 출력을 검사
if echo "$TSORT_OUTPUT" | grep -q "cycle"; then
    echo -e "${RED}❌ Cyclic dependency detected!${NC}"
    echo ""
    echo -e "${YELLOW}tsort output:${NC}"
    echo "$TSORT_OUTPUT" | grep -E "(cycle|CoreKit|CoreNetwork|Feature)" | sed 's/^/  /'
    echo ""
    echo -e "${YELLOW}Please review Dependencies.swift and break the cycle.${NC}"
    echo ""
    exit 1
elif [ $TSORT_EXIT -ne 0 ]; then
    echo -e "${RED}❌ tsort failed with unexpected error${NC}"
    echo "$TSORT_OUTPUT"
    exit 1
else
    echo -e "${GREEN}✅ No cyclic dependencies detected.${NC}"
    echo ""
    exit 0
fi
