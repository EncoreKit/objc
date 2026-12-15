#!/usr/bin/env bash
# Check if the latest EncoreKit release is newer than the pin in
# config/sdk-versions.json. If so, update the file + Package.swift and
# stage changes (or open a PR when run in CI).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
VERSIONS_FILE="$SDK_ROOT/config/sdk-versions.json"
PACKAGE_SWIFT="$SDK_ROOT/Package.swift"

CURRENT=$(python3 -c "import json; print(json.load(open('$VERSIONS_FILE'))['ios']['EncoreKit'])")
echo "Current EncoreKit pin: $CURRENT"

# CocoaPods trunk is read-only since 2 December 2026, so the newest release is
# read from the binary distribution's tags (the spec repo and SPM both follow it).
# An explicit version (first argument) wins; otherwise the newest release.
LATEST="${1:-}"
[[ -n "$LATEST" ]] || LATEST=$(git ls-remote --tags --refs https://github.com/EncoreKit/ios-sdk-binary.git 'v*' \
    | sed -E 's|.*refs/tags/v||' | grep -E '^[0-9]+\.[0-9]+\.[0-9]+$' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)

if [[ -z "${LATEST:-}" ]]; then
    echo "ERROR: Could not read the latest EncoreKit version from EncoreKit/ios-sdk-binary tags" >&2
    exit 1
fi
echo "Target EncoreKit version: $LATEST"

vercmp () {
    [[ "$1" == "$2" ]] && { echo 0; return; }
    local a b ra rb
    IFS='.' read -ra a <<< "$1"
    IFS='.' read -ra b <<< "$2"
    for i in 0 1 2; do
        ra="${a[$i]:-0}"; rb="${b[$i]:-0}"
        if (( ra > rb )); then echo 1; return; fi
        if (( ra < rb )); then echo -1; return; fi
    done
    echo 0
}

cmp=$(vercmp "$LATEST" "$CURRENT")
if [[ "$cmp" -eq 0 ]]; then
    echo "Pin is up to date."
    exit 0
fi
# Without an explicit version, never move the pin backwards.
if [[ "$cmp" -lt 0 && -z "${1:-}" ]]; then
    echo "Pin ($CURRENT) is newer than the latest release ($LATEST). Nothing to do."
    exit 0
fi

echo ""
echo "==> Updating EncoreKit pin: $CURRENT -> $LATEST"

python3 - "$VERSIONS_FILE" "$LATEST" <<'PY'
import json, sys
path, latest = sys.argv[1], sys.argv[2]
with open(path) as f: data = json.load(f)
data['ios']['EncoreKit'] = latest
with open(path, 'w') as f:
    json.dump(data, f, indent=2)
    f.write('\n')
PY

sed -i.bak "s|exact: \"[0-9.]*\"|exact: \"$LATEST\"|" "$PACKAGE_SWIFT"
rm "$PACKAGE_SWIFT.bak"

echo "Updated:"
echo "  $VERSIONS_FILE"
echo "  $PACKAGE_SWIFT"
echo ""
echo "Review with: git diff"
