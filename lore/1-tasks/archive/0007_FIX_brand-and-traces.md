---
id: "0007"
title: "Restore brand type, palette selection and smooth transfer traces"
type: FIX
status: completed
related_adr: []
related_tasks: ["0006"]
tags: [macos, design, charts]
links: []
history:
  - date: "2026-12-05"
    status: completed
    who: mieszko
    note: "Built and launched 0.6.2 in laptop Downloads with both font families, gesture tests and isolated appearance."
  - date: "2026-12-05"
    status: active
    who: mieszko
    note: "Owner requires Romie, Roobert, usable palette choices and smoother, accurate graphs."
---

# Compact panel corrections

> Completed. Base: 62833ab. Local preview only, no publication.

## Acceptance Criteria

- [x] Use Romie and Roobert for text and readings throughout.
- [x] Restore palette control, including in the laptop preview.
- [x] Increase chart resolution and smooth scrolling without fabricating data.
- [x] Test and deliver a side-by-side preview on the laptop.

## Design Decisions

### From Plan

- Keep the 316 x 350 pt viewport and passive tap return.

### Emerged

- Separate preview appearance preferences from the installed app. Keep the
  wordmark button and drag controls, and add named choices to the gear menu.
- Render a live rolling second up to ten times per second while visible.
  Only regular samples feed accounting. Weight averages by measured duration
  and keep the five-minute day chart stepped.
- Verified the optimized universal build, all 14 test suites, required font
  loading and offscreen interactions. Repeated signature, font and interaction
  checks on the laptop. See design-qa.md for the sleeping display caveat.
