---
id: "0008"
title: "Publish and install Szlauch 0.6.2"
type: FEATURE
status: active
related_adr: []
related_tasks: ["0007"]
tags: [macos, release]
links: []
history:
  - date: "2026-12-05"
    status: active
    who: mieszko
    note: "Owner approved publication and installation on personal Macs."
---

# Publish and install Szlauch 0.6.2

## Acceptance Criteria

- [ ] Verify and push approved application changes to the public repository.
- [ ] Sign, notarize and verify a release image before publishing as Latest.
- [ ] Upgrade and verify confirmed personal Macs without disturbing unrelated devices.

## Design Decisions

### From Plan

1. **Ship the approved panel.** Keep brand assets as private build inputs.

### Emerged

2. **Protect existing installations.** Keep rollback copies before restarting the app.
