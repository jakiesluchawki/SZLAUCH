---
id: "0008"
title: "Publish and install Szlauch 0.6.2"
type: FEATURE
status: completed
related_adr: []
related_tasks: ["0007"]
tags: [macos, release]
links:
  - "https://github.com/jakiesluchawki/SZLAUCH/releases/tag/v0.6.2"
history:
  - date: "2026-12-05"
    status: completed
    who: mieszko
    note: "Published 0.6.2, verified the public asset and 14 suites, and upgraded both confirmed personal Macs."
  - date: "2026-12-05"
    status: active
    who: mieszko
    note: "Owner approved publication and installation on personal Macs."
---

# Publish and install Szlauch 0.6.2

## Acceptance Criteria

- [x] Verify and push approved application changes to the public repository.
- [x] Sign, notarize and verify a release image before publishing as Latest.
- [x] Upgrade and verify confirmed personal Macs without disturbing unrelated devices.

## Implementation Notes

The version default now matches the public release. The v0.6.2 tag targets
5f0a8bd. Build and secret scan passed on GitHub Actions. Apple accepted
the Developer ID submission. The unauthenticated GitHub download matched
the local stapled image (SHA-256:
`0f30d17b120734f65d25d7f75ce7e4f90429233c4a82c1ac9d961b03c3123e94`).

Both universal slices are present. All 14 suites and the additional
bundled-font check passed on Apple Silicon, including on the mounted
public DMG. Gatekeeper accepted both app and image. Intel runtime and
live network setting changes remain outside this release check (0003).

Verified one launched application at the standard Applications path on
each confirmed Mac, both with the released executable digest. The previous
0.5.0 builds and settings are backed up locally. No existing tests changed.

## Issues Encountered

The example notary profile was absent. The previous release's Apple
submission confirmed access before the new submission. The signing volume
path was canonicalized by macOS; the original keychain list was restored
and verified, and the release keychain was locked.

## Design Decisions

### From Plan

1. **Ship the approved panel.** Keep brand assets as private build inputs.

### Emerged

2. **Protect existing installations.** Keep rollback copies before restarting the app.
3. **Verify actual distribution.** Test the anonymous public download and
   staple the app separately for local installations.
