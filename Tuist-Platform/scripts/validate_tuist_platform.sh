#!/bin/bash
set -e

PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_ROOT"

echo "=== Tuist Platform Validation Script ==="
echo "Project Root: $PROJECT_ROOT"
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
(cd Modules/CoreKit && tuist generate > /dev/null) || { echo "❌ CoreKit generate failed"; exit 2; }
(cd Modules/FeatureHome && tuist generate > /dev/null) || { echo "❌ FeatureHome generate failed"; exit 2; }
echo "✅ Layer 2 passed"

# Layer 3: Build
echo ""
echo "[Layer 3] Building..."
(cd Modules/CoreKit && xcodebuild -scheme CoreKit -sdk iphonesimulator build > /dev/null 2>&1) || { echo "❌ CoreKit build failed"; exit 3; }
(cd Modules/FeatureHome && xcodebuild -scheme FeatureHome -sdk iphonesimulator build > /dev/null 2>&1) || { echo "❌ FeatureHome build failed"; exit 3; }
echo "✅ Layer 3 passed"

# Layer 4: Test
echo ""
echo "[Layer 4] Testing..."
(cd Modules/CoreKit && xcodebuild test -scheme CoreKit -destination 'platform=iOS Simulator,id=2A167566-5FDF-4D04-ABD1-3E341C6F2FCF' > /dev/null 2>&1) || { echo "❌ CoreKit test failed"; exit 4; }
(cd Modules/FeatureHome && xcodebuild test -scheme FeatureHome -destination 'platform=iOS Simulator,id=2A167566-5FDF-4D04-ABD1-3E341C6F2FCF' > /dev/null 2>&1) || { echo "❌ FeatureHome test failed"; exit 4; }
echo "✅ Layer 4 passed"

# Layer 5: Dependency Direction Check
echo ""
echo "[Layer 5] Checking dependency direction enforcement..."
if grep -q "case feature" Tuist/ProjectDescriptionHelpers/Platform/Dependency.swift; then
    echo "❌ FeatureDependency should not have .feature() case"
    exit 5
fi
echo "✅ Layer 5 passed"

echo ""
echo "=========================================="
echo "✅ All Layers Passed!"
echo "=========================================="
exit 0
