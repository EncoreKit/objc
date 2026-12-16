#!/usr/bin/env bash
# Releases the EncoreObjC version already set in EncoreObjC.podspec on main:
# tags it, creates the GitHub Release (SPM resolves the tag), and publishes the
# podspec to EncoreKit/cocoapods-specs (CocoaPods trunk is read-only since
# 2 December 2026). The version bump itself lands on main through a PR.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SDK_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PODSPEC="$SDK_ROOT/EncoreObjC.podspec"
SPECS_REPO="${ENCORE_SPECS_REPO:-git@github.com:EncoreKit/cocoapods-specs.git}"
LINT_SOURCES="https://github.com/EncoreKit/cocoapods-specs.git,https://cdn.cocoapods.org/"

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'

cd "$SDK_ROOT"

# Step 1: repo state
echo -e "${BLUE}Step 1: Checking repository state...${NC}"
BRANCH=$(git branch --show-current)
[[ "$BRANCH" == "main" ]] || { echo -e "${RED}Error: must be on main (currently $BRANCH)${NC}"; exit 1; }
git fetch origin main --tags
[[ "$(git rev-parse @)" == "$(git rev-parse @{u})" ]] || { echo -e "${RED}Error: local main out of sync with origin${NC}"; exit 1; }
git diff-index --quiet HEAD -- || { echo -e "${RED}Error: uncommitted changes${NC}"; exit 1; }
for tool in pod gh python3; do
    command -v "$tool" &>/dev/null || { echo -e "${RED}Error: $tool not found${NC}"; exit 1; }
done

# Step 2: version from the podspec
VERSION=$(pod ipc spec "$PODSPEC" | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["version"])')
TAG="v$VERSION"
ENCOREKIT_PIN=$(python3 -I -c "import json,sys; print(json.load(open(sys.argv[1]))['ios']['EncoreKit'])" "$SDK_ROOT/config/sdk-versions.json")
if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null || [[ -n "$(git ls-remote origin "refs/tags/$TAG")" ]]; then
    echo -e "${RED}Tag $TAG already exists. Bump s.version in EncoreObjC.podspec through a PR first.${NC}"
    exit 1
fi

# Everything a later step needs is checked before anything is published: a dry-run push proves
# write access to the spec repo (it is public, so a clone alone proves only read access).
PREFLIGHT_DIR=$(mktemp -d)
git clone --quiet --depth 1 "$SPECS_REPO" "$PREFLIGHT_DIR" \
    || { echo -e "${RED}Error: cannot clone $SPECS_REPO${NC}"; exit 1; }
git -C "$PREFLIGHT_DIR" push --dry-run --quiet origin HEAD \
    || { echo -e "${RED}Error: no push access to $SPECS_REPO${NC}"; exit 1; }
[[ ! -e "$PREFLIGHT_DIR/Specs/EncoreObjC/$VERSION" ]] \
    || { echo -e "${RED}Error: Specs/EncoreObjC/$VERSION already exists in $SPECS_REPO${NC}"; exit 1; }
rm -rf "$PREFLIGHT_DIR"
gh auth status &>/dev/null \
    || { echo -e "${RED}Error: gh is not logged in (gh auth login)${NC}"; exit 1; }

# CI must have passed on the exact commit being released. Always checked, and the
# only lint and test gate when SKIP_LINT=1 (the Xcode 27 path).
HEAD_SHA=$(git rev-parse HEAD)
REQUIRED_CHECKS="pod lib lint,xcodebuild test"
echo -e "${BLUE}Checking CI on $HEAD_SHA...${NC}"
gh api "repos/EncoreKit/objc/commits/$HEAD_SHA/check-runs?per_page=100" \
    | python3 -I "$SCRIPT_DIR/check-ci-green.py" "$REQUIRED_CHECKS" \
    || { echo -e "${RED}Error: CI is not green on $HEAD_SHA (see above). Wait for it or fix it first.${NC}"; exit 1; }
[[ -n "$(git config user.name)" && -n "$(git config user.email)" ]] \
    || { echo -e "${RED}Error: git user.name and user.email must both be set${NC}"; exit 1; }

echo -e "${YELLOW}Release EncoreObjC $TAG (EncoreKit $ENCOREKIT_PIN) from $(git rev-parse --short HEAD)${NC}"
read -p "Proceed? (yes/no): " CONFIRM
[[ "$CONFIRM" == "yes" ]] || { echo -e "${RED}Cancelled${NC}"; exit 1; }

# Step 3: lint (needs Xcode 16; see docs/runbooks/local-development.md for Xcode 27)
if [[ "${SKIP_LINT:-}" != "1" ]]; then
    echo -e "${BLUE}Step 3: pod lib lint${NC}"
    pod lib lint "$PODSPEC" --allow-warnings --sources="$LINT_SOURCES"
fi

# Step 4: tag + GitHub Release
echo -e "${BLUE}Step 4: Tag $TAG and GitHub Release${NC}"
git tag -a "$TAG" -m "Release $TAG"
git push origin "$TAG"
gh release create "$TAG" --repo EncoreKit/objc --title "Release $TAG" --notes "EncoreObjC $VERSION, built against EncoreKit $ENCOREKIT_PIN. See CHANGELOG.md."

# Step 5: podspec JSON to the spec repo (a published spec is never replaced)
echo -e "${BLUE}Step 5: Publish podspec to $SPECS_REPO${NC}"
SPECS_DIR=$(mktemp -d)
git clone --quiet --depth 1 "$SPECS_REPO" "$SPECS_DIR"
SPEC_PATH="Specs/EncoreObjC/$VERSION/EncoreObjC.podspec.json"
if [[ -e "$SPECS_DIR/$SPEC_PATH" ]]; then
    echo -e "${RED}$SPEC_PATH already exists in $SPECS_REPO. Compare it by hand (clone kept at $SPECS_DIR)${NC}"
    exit 1
fi
mkdir -p "$(dirname "$SPECS_DIR/$SPEC_PATH")"
pod ipc spec "$PODSPEC" > "$SPECS_DIR/$SPEC_PATH"
git -C "$SPECS_DIR" add "$SPEC_PATH"
git -C "$SPECS_DIR" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" \
    commit --quiet -m "EncoreObjC $VERSION"
git -C "$SPECS_DIR" push --quiet origin HEAD
rm -rf "$SPECS_DIR"

echo -e "${GREEN}Release $TAG complete${NC}"
echo "   SPM:       .package(url: \"https://github.com/EncoreKit/objc\", .upToNextMinor(from: \"$VERSION\"))"
echo "   CocoaPods: pod 'EncoreObjC', '~> $VERSION', :source => 'https://github.com/EncoreKit/cocoapods-specs.git'"
