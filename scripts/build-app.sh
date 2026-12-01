#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
export CLANG_MODULE_CACHE_PATH="$project_root/.build/clang-module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$project_root/.build/swift-module-cache"

swift build -c release -debug-info-format none --disable-sandbox \
    --cache-path "$project_root/.build/cache" \
    --config-path "$project_root/.build/config" \
    --security-path "$project_root/.build/security"

swift "$project_root/scripts/make-icon.swift" "$project_root/.build/AppIcon.icns"
for language in ko en; do
    if [ "$language" = en ]; then
        app_path="$project_root/dist/Veil English.app"
    else
        app_path="$project_root/dist/Veil.app"
    fi
    mkdir -p "$app_path/Contents/MacOS" "$app_path/Contents/Resources"
    # Replace the executable atomically so a running earlier version keeps its mapped binary.
    cp "$project_root/.build/release/Veil" "$app_path/Contents/MacOS/Veil.next"
    mv -f "$app_path/Contents/MacOS/Veil.next" "$app_path/Contents/MacOS/Veil"
    cp "$project_root/Resources/Info.plist" "$app_path/Contents/Info.plist"
    cp "$project_root/.build/AppIcon.icns" "$app_path/Contents/Resources/AppIcon.icns"
    if [ "$language" = en ]; then
        /usr/libexec/PlistBuddy -c 'Set :VeilLanguage en' "$app_path/Contents/Info.plist"
        /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier com.local.veil.english' "$app_path/Contents/Info.plist"
        /usr/libexec/PlistBuddy -c 'Set :CFBundleDisplayName Veil English' "$app_path/Contents/Info.plist"
        /usr/libexec/PlistBuddy -c 'Set :CFBundleName Veil English' "$app_path/Contents/Info.plist"
        /usr/libexec/PlistBuddy -c 'Set :CFBundleDevelopmentRegion en' "$app_path/Contents/Info.plist"
    fi
    codesign --force --sign - "$app_path"
    codesign --verify --strict "$app_path"
    printf '\nBuilt: %s\n' "$app_path"
done
