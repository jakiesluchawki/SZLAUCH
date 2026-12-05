# Lore Index

> Auto-generated on 2026-12-05 11:24. Do not edit manually.
> Use `lore_generate-index` tool to regenerate.

Quick reference for task dependencies, status, and ADR relationships.

## Quick Stats

| Active | Blocked | Backlog | Completed | ADRs |
|:------:|:-------:|:-------:|:---------:|:----:|
| 0 | 0 | 1 | 7 | 1 |

## Dependency Graph

```mermaid
flowchart LR
    subgraph Completed
        T0001["0001: Zgrywa panel redesign and..."]
        T0002["0002: Verify and publish the si..."]
        T0004["0004: Show the local date and i..."]
        T0005["0005: Audit the 0.5.0 dashboard..."]
        T0006["0006: Compact matte panel and f..."]
        T0007["0007: Restore brand type, palet..."]
        T0008["0008: Publish and install Szlau..."]
    end
    subgraph Backlog
        T0003["0003: Complete native and cross..."]
    end
    subgraph ADRs
        ADR0001[/"ADR 0001: Preserve the traffic..."/]
    end


    ADR0001 -.-> T0001
    ADR0001 -.-> T0002
```

## Task Status

| ID | Title | Type | Status | Blocked By | Blocks | ADRs |
|:---|:------|:-----|:-------|:-----------|:-------|:-----|
| 0003 | [Complete native and cross-Mac accep...](lore/1-tasks/backlog/0003_FEATURE_native-cross-mac-acceptance.md) | FEATURE | backlog | — | — | — |
| 0001 | [Zgrywa panel redesign and audit fix...](lore/1-tasks/archive/0001_FEATURE_zgrywa-panel-and-audit-fixes/README.md) | FEATURE | completed | — | — | 0001 |
| 0002 | [Verify and publish the signed 0.4 r...](lore/1-tasks/archive/0002_FEATURE_signed-release-acceptance/README.md) | FEATURE | completed | — | — | 0001 |
| 0004 | [Show the local date and improve das...](lore/1-tasks/archive/0004_FEATURE_date-and-dashboard-flow.md) | FEATURE | completed | — | — | — |
| 0005 | [Audit the 0.5.0 dashboard and corre...](lore/1-tasks/archive/0005_FEATURE_dashboard-audit.md) | FEATURE | completed | — | — | — |
| 0006 | [Compact matte panel and forecast re...](lore/1-tasks/archive/0006_FEATURE_compact-panel/README.md) | FEATURE | completed | — | — | — |
| 0007 | [Restore brand type, palette selecti...](lore/1-tasks/archive/0007_FIX_brand-and-traces.md) | FIX | completed | — | — | — |
| 0008 | [Publish and install Szlauch 0.6.2](lore/1-tasks/archive/0008_FEATURE_release-062.md) | FEATURE | completed | — | — | — |

## Architecture Decision Records

| ID | Title | Status | Related Tasks |
|:---|:------|:-------|:--------------|
| 0001 | [Preserve the traffic ledger when resetting hotspot statistics](lore/2-adrs/0001_preserve-traffic-ledger-on-hotspot-reset.md) | accepted | 0001, 0002 |

## Legend

**Task Status:**
- `active` — Work can proceed
- `blocked` — Waiting on dependencies
- `backlog` — Planned but not yet started
- `completed` — Done, in archive

**Graph Arrows:**
- `A --> B` — A blocks B (B depends on A)
- `ADR -.-> Task` — ADR informs Task
