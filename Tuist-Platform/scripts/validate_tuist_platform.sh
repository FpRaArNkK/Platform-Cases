#!/bin/bash
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

# mise 설치 확인
if ! command -v mise &> /dev/null; then
    echo "❌ Error: mise is not installed"
    echo ""
    echo "This project requires mise for Tuist version management."
    echo "Install mise: https://mise.jdx.dev/getting-started.html"
    echo ""
    echo "Required Tuist version: 4.52.2 (defined in .mise.toml)"
    exit 1
fi

# Tuist 버전 출력
TUIST_VERSION=$(mise exec -- tuist version 2>/dev/null || echo "unknown")
echo "=== Tuist Platform Validation Script ==="
echo "Project Root: $PROJECT_ROOT"
echo "Tuist version: $TUIST_VERSION (via mise)"
echo ""

# Layer 1: File Existence
echo "[Layer 1] Checking files..."
test -f Tuist/ProjectDescriptionHelpers/Platform/ModuleFactory.swift || { echo "❌ ModuleFactory.swift not found"; exit 1; }
test -d Modules/CoreKit || { echo "❌ CoreKit not found"; exit 1; }
test -d Modules/FeatureHome || { echo "❌ FeatureHome not found"; exit 1; }
echo "✅ Layer 1 passed"

# Layer 2: Tuist Generate
echo ""
echo "[Layer 2] Running tuist generate..."
(cd Modules/CoreKit && mise exec -- tuist generate > /dev/null) || { echo "❌ CoreKit generate failed"; exit 2; }
(cd Modules/FeatureHome && mise exec -- tuist generate > /dev/null) || { echo "❌ FeatureHome generate failed"; exit 2; }
echo "✅ Layer 2 passed"

# Layer 3: Build
echo ""
echo "[Layer 3] Building..."
(cd Modules/CoreKit && xcodebuild -scheme CoreKit -workspace CoreKit.xcworkspace -sdk iphonesimulator build > /dev/null 2>&1) || { echo "❌ CoreKit build failed"; exit 3; }
(cd Modules/FeatureHome && xcodebuild -scheme FeatureHome -workspace FeatureHome.xcworkspace -sdk iphonesimulator build > /dev/null 2>&1) || { echo "❌ FeatureHome build failed"; exit 3; }
echo "✅ Layer 3 passed"

# Layer 4: Test
echo ""
echo "[Layer 4] Testing..."
(cd Modules/CoreKit && xcodebuild test -scheme CoreKit -workspace CoreKit.xcworkspace -destination 'platform=iOS Simulator,name=iPhone 14 Pro,OS=16.0' > /dev/null 2>&1) || { echo "❌ CoreKit test failed"; exit 4; }
(cd Modules/FeatureHome && xcodebuild test -scheme FeatureHome -workspace FeatureHome.xcworkspace -destination 'platform=iOS Simulator,name=iPhone 14 Pro,OS=16.0' > /dev/null 2>&1) || { echo "❌ FeatureHome test failed"; exit 4; }
echo "✅ Layer 4 passed"

# Layer 5: Dependency Direction Check
echo ""
echo "[Layer 5] Checking dependency direction enforcement..."
if grep -q "case feature" Tuist/ProjectDescriptionHelpers/Platform/Dependency.swift; then
    echo "❌ FeatureDependency should not have .feature() case"
    exit 5
fi
echo "✅ Layer 5 passed"

# Layer 6: Cycle Check
echo ""
echo "[Layer 6] Checking cyclic dependencies..."
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$SCRIPT_DIR/check_cycles.sh" || { echo "❌ Cycle check failed"; exit 6; }
echo "✅ Layer 6 passed"

# Layer 7: Scaffold Smoke Test
echo ""
echo "[Layer 7] Scaffold smoke test..."
SMOKE_MODULE="SmokeTest$(date +%s)"

# cleanup 함수 정의
cleanup_smoke() {
    if [ -d "Modules/$SMOKE_MODULE" ]; then
        rm -rf "Modules/$SMOKE_MODULE" 2>/dev/null || true
    fi
    if [ -f "Tuist/ProjectDescriptionHelpers/Team/Dependencies+${SMOKE_MODULE}.swift" ]; then
        rm -f "Tuist/ProjectDescriptionHelpers/Team/Dependencies+${SMOKE_MODULE}.swift" 2>/dev/null || true
    fi
}

# trap 설정 (EXIT 시 cleanup 실행)
trap cleanup_smoke EXIT

# Scaffold
mise exec -- tuist scaffold module --name "$SMOKE_MODULE" --module_type core > /dev/null 2>&1 || { echo "❌ Scaffold failed"; exit 7; }

# Generate
(cd "Modules/$SMOKE_MODULE" && mise exec -- tuist generate > /dev/null 2>&1) || { echo "❌ Generate failed"; exit 7; }

# cleanup 명시적 실행
cleanup_smoke
trap - EXIT  # trap 해제

echo "✅ Layer 7 passed"

# Layer 8: Policy Enforcement (Factory + Prefix)
echo ""
echo "[Layer 8] Policy enforcement (Factory + Prefix)..."

for f in Modules/*/Project.swift Modules/*/*/Project.swift; do
    [ -f "$f" ] || continue

    # 예외: Shared/, SmokeTest
    [[ "$f" == Modules/Shared/* ]] && continue
    [[ "$f" == *SmokeTest* ]] && continue

    dir_name=$(basename "$(dirname "$f")")

    # Factory 우회 검사
    if grep -q "= Project(" "$f" && ! grep -q "ModuleFactory\." "$f"; then
        echo "❌ Factory bypass detected: $f"
        echo "   All modules must use ModuleFactory.makeCore() or ModuleFactory.makeFeature()"
        exit 8
    fi

    # Prefix 검사 (makeCore)
    if grep -q "makeCore(" "$f" && [[ ! "$dir_name" =~ ^Core ]]; then
        echo "❌ Prefix violation: $dir_name uses makeCore but name doesn't start with 'Core'"
        exit 8
    fi

    # Prefix 검사 (makeFeature)
    if grep -q "makeFeature(" "$f" && [[ ! "$dir_name" =~ ^Feature ]]; then
        echo "❌ Prefix violation: $dir_name uses makeFeature but name doesn't start with 'Feature'"
        exit 8
    fi
done

echo "✅ Layer 8 passed"

# Layer 9: Dependency Target Validation (.core prefix)
echo ""
echo "[Layer 9] Dependency target validation..."

for dep_file in Tuist/ProjectDescriptionHelpers/Team/Dependencies*.swift; do
    [ -f "$dep_file" ] || continue

    # 주석 제외 후 .core("...") 인자 추출
    grep -v '^\s*//' "$dep_file" | grep -oE '\.core\("[^"]+"\)' | while read -r match; do
        module_name=$(echo "$match" | sed 's/\.core("\(.*\)")/\1/')
        if [[ ! "$module_name" =~ ^Core ]]; then
            echo "❌ Invalid .core() target: \"$module_name\" in $dep_file"
            echo "   .core() must reference a Core-prefixed module"
            exit 9
        fi
    done || exit $?

    # 주석 제외 후 .core(name: "...", path: "...") name 인자 추출
    grep -v '^\s*//' "$dep_file" | grep -oE '\.core\(name:[[:space:]]*"[^"]+"' | while read -r match; do
        module_name=$(echo "$match" | sed 's/.*\.core(name:[[:space:]]*"\([^"]*\)".*/\1/')
        if [[ ! "$module_name" =~ ^Core ]]; then
            echo "❌ Invalid .core(name:) target: \"$module_name\" in $dep_file"
            echo "   .core(name:, path:) must reference a Core-prefixed module"
            exit 9
        fi
    done || exit $?
done

echo "✅ Layer 9 passed"

echo ""
echo "=========================================="
echo "✅ All Layers Passed!"
echo "=========================================="
exit 0
