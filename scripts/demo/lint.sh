#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

cd "$SDK_ROOT"

echo "==> pod lib lint EncoreObjC.podspec"
# EncoreKit 2.x lives in Encore's spec repo (CocoaPods trunk is read-only); trunk still serves the rest.
pod lib lint EncoreObjC.podspec --allow-warnings \
    --sources=https://github.com/EncoreKit/cocoapods-specs.git,https://cdn.cocoapods.org/
