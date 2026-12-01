#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$project_root"
export CLANG_MODULE_CACHE_PATH="$project_root/.build/clang-module-cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$project_root/.build/swift-module-cache"
swift test --disable-sandbox \
    --cache-path "$project_root/.build/cache" \
    --config-path "$project_root/.build/config" \
    --security-path "$project_root/.build/security" "$@"
