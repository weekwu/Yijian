#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [ -d /Applications/Xcode.app/Contents/Developer ]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
check_dir="$(mktemp -d)"
trap 'rm -rf "$check_dir"' EXIT
for config in App/Info.plist Widget/Info.plist App/Yijian.entitlements Widget/YijianWidget.entitlements App/YijianDebug.entitlements Widget/YijianWidgetDebug.entitlements Yijian.xcodeproj/project.pbxproj; do
    plutil -lint "$config"
done
xcrun swiftc -module-cache-path "$check_dir/cache" Shared/Poem.swift Tests/RotationChecks.swift -o "$check_dir/rotation"
"$check_dir/rotation"
xcrun swiftc -typecheck -module-cache-path "$check_dir/cache" -target "$(uname -m)-apple-macosx14.0" Shared/*.swift App/*.swift
xcrun swiftc -typecheck -application-extension -module-cache-path "$check_dir/cache" -target "$(uname -m)-apple-macosx14.0" Shared/*.swift Widget/YijianWidget.swift
sed 's/@main struct PoetryWidgets/struct PoetryWidgets/' Widget/YijianWidget.swift > "$check_dir/WidgetChecks.swift"
xcrun swiftc -module-cache-path "$check_dir/cache" Shared/*.swift "$check_dir/WidgetChecks.swift" Tests/IntentChecks.swift -o "$check_dir/intent"
mkdir -p "$check_dir/home"
CFFIXED_USER_HOME="$check_dir/home" "$check_dir/intent"
xcrun swiftc -module-cache-path "$check_dir/cache" Shared/Poem.swift App/ReadingStore.swift Tests/ReadingChecks.swift -o "$check_dir/reading"
CFFIXED_USER_HOME="$check_dir/home" "$check_dir/reading" App/FullPoems.json App/PoemCollections.json
xcrun swiftc -module-cache-path "$check_dir/cache" Shared/*.swift App/ArtLibraryView.swift Tests/PersonalArtChecks.swift -o "$check_dir/personal-art"
"$check_dir/personal-art"
if xcodebuild -version >/dev/null 2>&1; then
    xcodebuild -project Yijian.xcodeproj -scheme Yijian -configuration Debug -derivedDataPath "$check_dir/build" CODE_SIGNING_ALLOWED=NO build
    python3 Tests/WidgetMetadataChecks.py "$check_dir/build/Build/Products/Debug/Yijian.app"
    python3 Tests/PaintingResourceChecks.py "$check_dir/build/Build/Products/Debug/Yijian.app/Contents/PlugIns/YijianWidget.appex/Contents/Resources/Paintings"
else
    echo "Source checks passed. Full bundle build requires Xcode."
fi
