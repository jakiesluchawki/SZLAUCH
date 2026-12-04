---
id: "0006"
title: "Compact matte panel and forecast return"
type: FEATURE
status: completed
related_adr: []
related_tasks: ["0005", "0003"]
tags: [macos, design, weather]
links: []
history:
  - date: "2026-12-04"
    status: completed
    who: mieszko
    note: "0.6.1 preview running in Downloads. Verified 316 x 350 pt window, 14 suites and native interactions on two Macs."
  - date: "2026-12-04"
    status: active
    who: mieszko
    note: "Owner requests a smaller, fully redesigned, reflection-free preview on the laptop, including passive return from weather."
---

# Compact panel

> Completed. Base: the local 0.6.0 candidate, not the public release.

## Acceptance Criteria

- [x] Replace the reflective styling throughout the native panel.
- [x] Reduce the real fixed window size without dropping features.
- [x] Return on passive forecast clicks without breaking controls.
- [x] Test and launch a side-by-side preview in Downloads on the MacBook Pro M2.

## Design Decisions

### From Plan

- Preserve the installed version, shared traffic scale and dashboard shortcuts.
- Make the forecast follow the same passive return rule as the chart.

### Emerged

- Move related readouts into the fixed detail header. Place the Wi-Fi and
  hotspot rows together. Keep the 30-second graph and shorten the history
  chart to make space for the table. Use SF Rounded rates and Roobert labels.
- Use one background button behind the scroll contents. Static weather
  summary, hours and conditions pass taps to it; editors and buttons do not.
- Give preview its own close button and Cmd+W, and omit its extra menu-bar
  item. The installed monitor stays active. Production retains its popover.

## Verification

- Navigation tests now expect the forecast to dismiss. With only these
  tests changed, the old behavior and old size failed as expected.
- Model tests alone missed scroll-view hit testing. Added an opt-in AppKit
  fixture test for the forecast round trip, hours, conditions, empty space,
  text input, traffic ranges, CPU/RAM tabs and hotspot history.
- Optimized universal build: 14 suites, font requirement, 10 fixtures in
  each renderer, and the panel test passed. Verified ad hoc signature and
  repeated the panel test on the target MacBook Pro M2. Launched the preview
  via Podglad.command. Its visible frame was 316 x 350 pt.
- No production install, public release, or live VPN/sleep changes. Wider
  hardware and release acceptance remain tracked by 0003.
