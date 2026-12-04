# Lore Index

> Auto-generated on 2026-12-04 16:38. Do not edit manually.
> Use `lore_generate-index` tool to regenerate.

Quick reference for task dependencies, status, and ADR relationships.

## Quick Stats

| Active | Blocked | Backlog | Completed | ADRs |
|:------:|:-------:|:-------:|:---------:|:----:|
| 1 | 0 | 1 | 3 | 1 |

## Ready to Start

These tasks have no blockers (or all blockers completed):

- **Task 0005**: [Audit the 0.5.0 dashboard and correct measurement errors](lore/1-tasks/active/0005_FEATURE_dashboard-audit.md) — blocks 0 tasks (low)

## Dependency Graph

```mermaid
flowchart LR
    subgraph Completed
        T0001["0001: Zgrywa panel redesign and..."]
        T0002["0002: Verify and publish the si..."]
        T0004["0004: Show the local date and i..."]
    end
    subgraph Active
        T0005["0005: Audit the 0.5.0 dashboard..."]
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
| 0005 | [Audit the 0.5.0 dashboard and corre...](lore/1-tasks/active/0005_FEATURE_dashboard-audit.md) | FEATURE | **active** | — | — | — |
| 0003 | [Complete native and cross-Mac accep...](lore/1-tasks/backlog/0003_FEATURE_native-cross-mac-acceptance.md) | FEATURE | backlog | — | — | — |
| 0001 | [Zgrywa panel redesign and audit fix...](lore/1-tasks/archive/0001_FEATURE_zgrywa-panel-and-audit-fixes/README.md) | FEATURE | completed | — | — | 0001 |
| 0002 | [Verify and publish the signed 0.4 r...](lore/1-tasks/archive/0002_FEATURE_signed-release-acceptance/README.md) | FEATURE | completed | — | — | 0001 |
| 0004 | [Show the local date and improve das...](lore/1-tasks/archive/0004_FEATURE_date-and-dashboard-flow.md) | FEATURE | completed | — | — | — |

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
