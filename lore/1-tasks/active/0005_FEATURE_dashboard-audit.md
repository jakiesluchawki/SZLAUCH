---
id: "0005"
title: "Audit the 0.5.0 dashboard and correct measurement errors"
type: FEATURE
status: active
related_adr: []
related_tasks: ["0004"]
tags: [macos, dashboard, traffic, design]
links: []
history:
  - date: "2026-12-04"
    status: active
    who: mieszko
    note: "Audit the released app and propose visual alternatives for approval"
---

# Dashboard audit

## Summary

Review 0.5.0 across the main panel, detail views, data sources and release checks.
Keep the installed app and public release unchanged during review.

## Status: Active

> Working fixes verified on Apple silicon. Waiting for visual direction approval.

## Acceptance Criteria

- [x] Verify the baseline with the release checks and native snapshots.
- [x] Cover confirmed data errors with regression tests and rerun checks.
- [x] Present three visual directions and a prioritized audit.
- [ ] Obtain approval before implementing the selected visual direction.

## Design Decisions

### From Plan

- Keep the dashboard and the public 0.5.0 distribution unchanged pending approval.
- Compare three directions: editorial weather, shared transfer chart, stacked transfer rows.

### Emerged

- Move the existing cross-view shortcuts into the header of analytical screens.
  At 384 x 472 points the footer required scrolling or was partially visible.
- Account for elapsed time in the open daily interval. Mark estimated byte
  totals where a rolling window crosses part of a stored minute.
- Batch routes by capture timestamp and defer extra metadata reads to timer ticks.
  Preserve the history format. Do not interpolate across missing short-range samples.
- Accept device place names only for matching coordinates and the current request.
  Suggest a metered Wi-Fi name in the editor instead of silently saving it.
- Guard CPU counter discontinuities, preview writes and shutdown of secondary instances.

## Verification

- Released DMG and bundled app passed release checks including notarization.
- Three new quarter-hour checks failed on the baseline and passed after the fix.
- The optimized universal test build passed all 14 suites and the bundled-font
  check on arm64. Rendered eight fixture screens. Also checked history in a US time zone.
- The host could not run the Intel slice. No live Wi-Fi, VPN, sleep, or login
  changes. Energy profiling, native interaction and multi-display testing remain
  outstanding before release. See task 0003 for cross-Mac acceptance.
