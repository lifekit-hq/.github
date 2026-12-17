# <repository name>

<!-- Under 200 lines. Facts of this repository only: rules that hold everywhere live in the
     agent platform, the owner's directions and REPO-STANDARD.md, and are not restated here.
     Keep the sections below, in this order. Delete this comment. -->

## What this is

<Two lines: what the repository is and who it serves.> See [VISION.md](VISION.md).

## Commands

```bash
# Setup:
# Check (the one command CI runs):
# Run:
# Deploy (if the repository deploys):
```

## Where truth lives

- <Domain words: [CONTEXT.md](CONTEXT.md)>
- <Architecture, runbook, specs: the path of each>

## Held paths

Paths whose merge waits for the owner's click:

- `<path or glob>` - <why it is held>

## Smoke journeys

<!-- Repositories that deploy only; delete this section otherwise. List the journeys the shared
     smoke.yml runs after each deploy: under 5 minutes, read-only against production, asserting outcomes. -->

- <Journey: what it does and the outcome it asserts>

## Gotchas

<!-- Each one cost a real session. Delete the ones a check now catches. -->

- <What went wrong, and the one thing to do instead>
