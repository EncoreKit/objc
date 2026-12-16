# Release Runbook

EncoreObjC ships two ways from one git tag:

- **Swift Package Manager** resolves the `vX.Y.Z` tag of `https://github.com/EncoreKit/objc` directly.
- **CocoaPods** resolves the `EncoreObjC` podspec in `EncoreKit/cocoapods-specs`. CocoaPods trunk is read-only since 2 December 2026, so nothing is pushed to trunk.

## Prerequisites

| Requirement | Notes |
|:---|:---|
| Push access to `EncoreKit/objc` tags and `EncoreKit/cocoapods-specs` | The spec repo is written over `git@github.com:` (override with `ENCORE_SPECS_REPO`). |
| `gh` authenticated | Creates the GitHub Release. |
| Xcode 16 for the lint step | On Xcode 27, run with `SKIP_LINT=1` and rely on CI's lint (see `local-development.md`). The script refuses to release unless `pod lib lint` and `xcodebuild test` passed on HEAD in CI. |

## Versioning

EncoreObjC has **its own semver**, independent of `EncoreKit`. The dependency is pinned via `config/sdk-versions.json` (exact pin, no `~>`), mirrored in `Package.swift`. See `docs/ARCHITECTURE.md` for the evolution model.

While the major version is 0, a minor bump may change or remove an `@objc` symbol; list it in `CHANGELOG.md`. From 1.0: patch for fixes and pin bumps, minor for additions, major for removals, renames, signature changes and `EncoreErrorCode` raw-value changes.

## Running a Release

1. Land a PR on `main` that sets `s.version` in `EncoreObjC.podspec`, adds the `CHANGELOG.md` entry and updates the README compatibility table.
2. From an up-to-date `main`:

   ```bash
   make release
   ```

   `scripts/release/publish-release.sh` reads the version from the podspec, checks CI passed on HEAD (`scripts/release/check-ci-green.py`), lints, tags `vX.Y.Z`, pushes the tag, creates the GitHub Release, and commits `Specs/EncoreObjC/X.Y.Z/EncoreObjC.podspec.json` to `EncoreKit/cocoapods-specs`. A spec that is already there is never replaced.

The tag push also runs `.github/workflows/release.yml`, which lints the tagged podspec.

### If the script stops part way

Each step after the lint publishes something, so a re-run refuses once the tag exists. Check what is already public, then finish the rest by hand from the same `main` checkout:

```bash
git ls-remote origin refs/tags/vX.Y.Z                       # empty: the tag push failed; push it with git push origin vX.Y.Z
gh release view vX.Y.Z --repo EncoreKit/objc                 # an error: create it with the gh release create line from the script
gh api repos/EncoreKit/cocoapods-specs/contents/Specs/EncoreObjC/X.Y.Z  # 404: run Step 5 of the script by hand
```

Never move or re-push a tag that is already public: SPM consumers pin its commit.

## Post-Release Smoke Test

```ruby
# Fresh Podfile
platform :ios, '15.0'
target 'SmokeTest' do
  use_frameworks!
  pod 'EncoreObjC', 'X.Y.Z', :source => 'https://github.com/EncoreKit/cocoapods-specs.git'
  pod 'EncoreKit', :source => 'https://github.com/EncoreKit/cocoapods-specs.git'
end
```

```bash
pod install --repo-update
```

Build the workspace (add the README's `post_install` on Xcode 27). `@import EncoreObjC;` should resolve and `[EncoreClient shared]` should be callable from any `.m` file. For SPM, add `https://github.com/EncoreKit/objc` at `X.Y.Z` to a fresh Obj-C app and build.

## Rolling Back

A published tag or spec is never moved or deleted: consumers cache both. Release `X.Y.Z+1` with the fix and update the README's compatibility table.

## Automated Dependency Sync

`.github/workflows/bump-native-sdk.yml` runs weekly (and on manual dispatch). It reads the newest `EncoreKit/ios-sdk-binary` tag, compares it with `config/sdk-versions.json`, and if newer updates `config/sdk-versions.json` and `Package.swift` and opens a PR. Bump `s.version` and the CHANGELOG in that PR before merging, then release.
