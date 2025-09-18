#!/bin/bash
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT_DIR="$PROJECT_ROOT/scripts"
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
DEFAULT_VALIDATION_DESTINATION='platform=iOS Simulator,name=iPhone 14 Pro,OS=16.0'
VALIDATION_DESTINATION="${VALIDATION_DESTINATION:-$DEFAULT_VALIDATION_DESTINATION}"
echo "=== Tuist Platform Validation Script ==="
echo "Project Root: $PROJECT_ROOT"
echo "Tuist version: $TUIST_VERSION (via mise)"
echo "Validation destination: $VALIDATION_DESTINATION"
echo ""

# Validation destination 유효성 사전 검증
DEST_NAME=$(echo "$VALIDATION_DESTINATION" | sed -n "s/.*name=\([^,]*\).*/\1/p")
DEST_OS=$(echo "$VALIDATION_DESTINATION" | sed -n "s/.*OS=\([^,]*\).*/\1/p")

if [ -z "$DEST_NAME" ] || [ -z "$DEST_OS" ]; then
    echo "❌ Invalid VALIDATION_DESTINATION format"
    echo "   Current: $VALIDATION_DESTINATION"
    echo "   Expected: platform=iOS Simulator,name=<Device Name>,OS=<Version>"
    exit 11
fi

AVAILABLE_DEVICES=$(xcrun simctl list devices available 2>/dev/null || true)
if ! echo "$AVAILABLE_DEVICES" | awk -v expected_os="$DEST_OS" -v expected_name="$DEST_NAME" '
    BEGIN { in_ios_runtime = 0; found = 0 }
    function runtime_matches(runtime, expected, exact_prefix, prefix_exact) {
        exact_prefix = runtime "."
        prefix_exact = expected "."
        return runtime == expected || index(expected, exact_prefix) == 1 || index(runtime, prefix_exact) == 1
    }
    /^--[[:space:]]iOS[[:space:]]/ {
        runtime = $0
        sub(/^--[[:space:]]iOS[[:space:]]*/, "", runtime)
        sub(/[[:space:]]*--$/, "", runtime)
        in_ios_runtime = runtime_matches(runtime, expected_os)
        next
    }
    /^--[[:space:]]/ {
        in_ios_runtime = 0
        next
    }
    {
        if (!in_ios_runtime) {
            next
        }

        device = $0
        sub(/^[[:space:]]+/, "", device)
        sub(/[[:space:]]+\([0-9A-Fa-f-]+\).*/, "", device)

        if (device == expected_name) {
            found = 1
            exit 0
        }
    }
    END {
        if (found == 1) {
            exit 0
        }
        exit 1
    }
'; then
    echo "❌ Validation destination is not available"
    echo "   Current: $VALIDATION_DESTINATION"
    echo "   Please set VALIDATION_DESTINATION to an available simulator."
    echo "   Example: VALIDATION_DESTINATION='platform=iOS Simulator,name=iPhone 14 Pro,OS=16.0' ./scripts/validate_tuist_platform.sh"
    exit 11
fi

# Layer 1: File Existence
echo "[Layer 1] Checking files..."
test -f Tuist/ProjectDescriptionHelpers/Platform/ModuleFactory.swift || { echo "❌ ModuleFactory.swift not found"; exit 1; }
for module in AppMain CoreDomain CoreNetwork CorePersistence CoreTestSupport FeatureHome; do
    test -d "Modules/$module" || { echo "❌ $module not found"; exit 1; }
done
echo "✅ Layer 1 passed"

# Layer 2: Tuist Generate
echo ""
echo "[Layer 2] Running tuist generate..."
for module in AppMain CoreDomain CoreNetwork CorePersistence CoreTestSupport FeatureHome; do
    (cd "Modules/$module" && mise exec -- tuist generate > /dev/null) || { echo "❌ $module generate failed"; exit 2; }
done
echo "✅ Layer 2 passed"

# Layer 3: Build
echo ""
echo "[Layer 3] Building..."
for module in AppMain CoreDomain CoreNetwork CorePersistence CoreTestSupport FeatureHome; do
    (cd "Modules/$module" && xcodebuild -scheme "$module" -workspace "$module.xcworkspace" -sdk iphonesimulator build > /dev/null 2>&1) || { echo "❌ $module build failed"; exit 3; }
done
echo "✅ Layer 3 passed"

# Layer 4: Test
echo ""
echo "[Layer 4] Testing..."
for module in AppMain CoreDomain CoreNetwork CorePersistence CoreTestSupport FeatureHome; do
    if [ -d "Modules/$module/Tests" ] && find "Modules/$module/Tests" -name '*.swift' | grep -q .; then
        (cd "Modules/$module" && xcodebuild test -scheme "$module" -workspace "$module.xcworkspace" -destination "$VALIDATION_DESTINATION" > /dev/null 2>&1) || { echo "❌ $module test failed"; exit 4; }
    fi
done
echo "✅ Layer 4 passed"

# Layer 5: Dependency Direction Check
echo ""
echo "[Layer 5] Checking dependency direction enforcement..."
if awk '
    /public enum FeatureDependency/ { in_feature = 1; next }
    in_feature && /^}/ { in_feature = 0 }
    in_feature && /case feature/ { found = 1 }
    END { exit(found ? 0 : 1) }
' Tuist/ProjectDescriptionHelpers/Platform/Dependency.swift; then
    echo "❌ FeatureDependency should not have .feature() case"
    exit 5
fi
echo "✅ Layer 5 passed"

# Layer 6: Cycle Check
echo ""
echo "[Layer 6] Checking cyclic dependencies..."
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

    # 예외: SmokeTest
    [[ "$f" == *SmokeTest* ]] && continue

    dir_name=$(basename "$(dirname "$f")")

    # Factory 우회 검사
    if grep -q "= Project(" "$f" && ! grep -q "ModuleFactory\." "$f"; then
        echo "❌ Factory bypass detected: $f"
        echo "   All modules must use ModuleFactory.makeCore()/makeFeature()/makeApp()"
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

    # Prefix 검사 (makeApp)
    if grep -q "makeApp(" "$f" && [[ ! "$dir_name" =~ ^App ]]; then
        echo "❌ Prefix violation: $dir_name uses makeApp but name doesn't start with 'App'"
        exit 8
    fi
done

echo "✅ Layer 8 passed"

# Layer 9: Dependency Target Validation (.core/.feature prefix)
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

    # 주석 제외 후 .feature("...") 인자 추출
    grep -v '^\s*//' "$dep_file" | grep -oE '\.feature\("[^"]+"\)' | while read -r match; do
        module_name=$(echo "$match" | sed 's/\.feature("\(.*\)")/\1/')
        if [[ ! "$module_name" =~ ^Feature ]]; then
            echo "❌ Invalid .feature() target: \"$module_name\" in $dep_file"
            echo "   .feature() must reference a Feature-prefixed module"
            exit 9
        fi
    done || exit $?

    # 주석 제외 후 .feature(name: "...", path: "...") name 인자 추출
    grep -v '^\s*//' "$dep_file" | grep -oE '\.feature\(name:[[:space:]]*"[^"]+"' | while read -r match; do
        module_name=$(echo "$match" | sed 's/.*\.feature(name:[[:space:]]*"\([^"]*\)".*/\1/')
        if [[ ! "$module_name" =~ ^Feature ]]; then
            echo "❌ Invalid .feature(name:) target: \"$module_name\" in $dep_file"
            echo "   .feature(name:, path:) must reference a Feature-prefixed module"
            exit 9
        fi
    done || exit $?
done

echo "✅ Layer 9 passed"

# Layer 10: Dependency Source Policy (Dependencies.* only)
echo ""
echo "[Layer 10] Dependency Source Policy..."

for f in Modules/*/Project.swift Modules/*/*/Project.swift; do
    [ -f "$f" ] || continue

    # 예외: SmokeTest
    [[ "$f" == *SmokeTest* ]] && continue

    # Core/Feature/App Factory 모듈만 검사
    if ! grep -q "makeCore(\|makeFeature(\|makeApp(" "$f"; then
        continue
    fi

    dep_lines=$(grep -n "dependencies[[:space:]]*:" "$f" || true)
    [ -z "$dep_lines" ] && continue

    while IFS=: read -r line_no line_content; do
        [ -z "$line_no" ] && continue

        # trailing inline comment 제거
        line_content=$(echo "$line_content" | sed 's/[[:space:]]*\/\/.*$//')
        line_trimmed=$(echo "$line_content" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')

        # 허용: dependencies: Dependencies.<key>
        if echo "$line_trimmed" | grep -Eq '^dependencies[[:space:]]*:[[:space:]]*Dependencies\.[A-Za-z_][A-Za-z0-9_]*,?$'; then
            continue
        fi

        # 명시 금지: inline array
        if echo "$line_trimmed" | grep -Eq '^dependencies[[:space:]]*:[[:space:]]*\['; then
            echo "❌ Dependency source policy violation: $f:$line_no"
            echo "   Inline dependencies array is not allowed."
            echo "   Use: dependencies: Dependencies.<key>"
            exit 10
        fi

        # multiline 형태: dependencies: 다음 라인 검사
        if echo "$line_trimmed" | grep -Eq '^dependencies[[:space:]]*:[[:space:]]*$'; then
            next_line=$(tail -n +"$((line_no + 1))" "$f" \
                | sed -n '/^[[:space:]]*$/d; /^[[:space:]]*\/\//d; p' \
                | head -n 1 \
                | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s/[[:space:]]*\/\/.*$//')

            if echo "$next_line" | grep -Eq '^Dependencies\.[A-Za-z_][A-Za-z0-9_]*,?$'; then
                continue
            fi

            if echo "$next_line" | grep -Eq '^\['; then
                echo "❌ Dependency source policy violation: $f:$line_no"
                echo "   Inline dependencies array is not allowed."
                echo "   Use: dependencies: Dependencies.<key>"
                exit 10
            fi

            echo "❌ Dependency source policy violation: $f:$line_no"
            echo "   Invalid dependencies source."
            echo "   Use: dependencies: Dependencies.<key>"
            exit 10
        fi

        echo "❌ Dependency source policy violation: $f:$line_no"
        echo "   Invalid dependencies source."
        echo "   Use: dependencies: Dependencies.<key>"
        exit 10
    done <<< "$dep_lines"
done

echo "✅ Layer 10 passed"

# Layer 11: M22 Clean Architecture Example (conditional)
echo ""
echo "[Layer 11] M22 clean architecture example validation..."

M22_REQUIRED_MODULES=(AppMain CoreDomain CoreNetwork CorePersistence FeatureHome CoreTestSupport)
M22_TRIGGER_MODULES=(AppMain CoreDomain CoreNetwork CorePersistence)
M22_MODE=0

for module in "${M22_TRIGGER_MODULES[@]}"; do
    if [ -d "Modules/$module" ]; then
        M22_MODE=1
        break
    fi
done

if [ "$M22_MODE" -eq 0 ]; then
    echo "ℹ️ Layer 11 skipped (M22 example modules not present)"
else
    # 11-1) Required module set check
    for module in "${M22_REQUIRED_MODULES[@]}"; do
        if [ ! -d "Modules/$module" ]; then
            echo "❌ M22 module missing: Modules/$module"
            echo "   Required set: ${M22_REQUIRED_MODULES[*]}"
            exit 12
        fi
    done

    # 11-2) Feature -> CoreNetwork/CorePersistence 금지
    FEATURE_BOUNDARY_VIOLATION=$(awk '
        {
            line = $0
            sub(/[[:space:]]*\/\/.*/, "", line)

            if (line ~ /public[[:space:]]+static[[:space:]]+let[[:space:]]+feature[A-Za-z0-9_]*[[:space:]]*:[[:space:]]*\[FeatureDependency\]/) {
                in_feature = 1
                next
            }

            if (in_feature && line ~ /\.core\(/ && line ~ /CoreNetwork|CorePersistence/) {
                print FILENAME ":" NR ":" line
                bad = 1
            }

            if (in_feature && line ~ /^[[:space:]]*\][[:space:]]*,?[[:space:]]*$/) {
                in_feature = 0
            }
        }
        END {
            if (bad == 1) exit 1
            exit 0
        }
    ' Tuist/ProjectDescriptionHelpers/Team/Dependencies*.swift 2>/dev/null) || true

    if [ -n "$FEATURE_BOUNDARY_VIOLATION" ]; then
        echo "❌ M22 boundary violation: Feature cannot depend on CoreNetwork/CorePersistence"
        echo "$FEATURE_BOUNDARY_VIOLATION"
        exit 12
    fi

    # 11-3) CoreDomain -> CoreNetwork/CorePersistence 금지
    DOMAIN_BOUNDARY_VIOLATION=$(awk '
        {
            line = $0
            sub(/[[:space:]]*\/\/.*/, "", line)

            if (line ~ /public[[:space:]]+static[[:space:]]+let[[:space:]]+coreDomain[[:space:]]*:[[:space:]]*\[CoreDependency\]/) {
                in_domain = 1
                next
            }

            if (in_domain && line ~ /\.core\(/ && line ~ /CoreNetwork|CorePersistence/) {
                print FILENAME ":" NR ":" line
                bad = 1
            }

            if (in_domain && line ~ /^[[:space:]]*\][[:space:]]*,?[[:space:]]*$/) {
                in_domain = 0
            }
        }
        END {
            if (bad == 1) exit 1
            exit 0
        }
    ' Tuist/ProjectDescriptionHelpers/Team/Dependencies*.swift 2>/dev/null) || true

    if [ -n "$DOMAIN_BOUNDARY_VIOLATION" ]; then
        echo "❌ M22 boundary violation: CoreDomain cannot depend on CoreNetwork/CorePersistence"
        echo "$DOMAIN_BOUNDARY_VIOLATION"
        exit 12
    fi

    # 11-4) App fixture test support regression guard
    if ! rg -q "hasTests:\\s*true" "Modules/AppMain/Project.swift"; then
        echo "❌ M24 regression: AppMain must keep hasTests: true"
        exit 12
    fi

    if ! find "Modules/AppMain/Tests" -name '*.swift' | grep -q .; then
        echo "❌ M24 regression: AppMain must keep at least one real test file"
        exit 12
    fi

    # 11-5) Example module generate/build/test smoke
    for module in "${M22_REQUIRED_MODULES[@]}"; do
        (cd "Modules/$module" && mise exec -- tuist generate > /dev/null 2>&1) || {
            echo "❌ M22 generate failed: $module"
            exit 12
        }

        (cd "Modules/$module" && xcodebuild -scheme "$module" -workspace "$module.xcworkspace" -sdk iphonesimulator build > /dev/null 2>&1) || {
            echo "❌ M22 build failed: $module"
            exit 12
        }

        if [ -d "Modules/$module/Tests" ] && find "Modules/$module/Tests" -name '*.swift' | grep -q .; then
            (cd "Modules/$module" && xcodebuild test -scheme "$module" -workspace "$module.xcworkspace" -destination "$VALIDATION_DESTINATION" > /dev/null 2>&1) || {
                echo "❌ M22 test failed: $module"
                exit 12
            }
        fi
    done

    echo "✅ Layer 11 passed"
fi

echo ""
echo "=========================================="
echo "✅ All Layers Passed!"
echo "=========================================="
exit 0
