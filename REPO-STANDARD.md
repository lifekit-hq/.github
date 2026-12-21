# Repository gold standard

Version 3. What every kept repository in lifekit-hq and dsdevq has. It replaces version 2, which had
31 items and left section 9 reserved; this version has 34 items and holds 18 by check: 15 in
`standard.yml`, K4 in each repository's own architecture test, and U1 and U2 in lifekit-common's checks.

This file is one layer of several. Rules that hold for all work live above it and are not
restated here: the agent platform's own rules (changes land through a reviewed pull request
at green, its test rules, consent before anything sensitive), the owner's standing directions,
and the guard hook on the server. Facts of one project live below it, in that repository's
`AGENTS.md`. Each rule is kept once, at the highest layer where it holds, and a rule broken
twice gets a check instead of more words.

Each item says how it is held:

- **check**: the shared `standard.yml` workflow fails the pull request. File-shaped items
  run in [alint](https://github.com/zeropier/alint) with `standard/alint.yml`; the
  workflow-wide ones, the waivers and the file-size exceptions run in `standard/check.sh`; the
  pull request title runs in `amannn/action-semantic-pull-request`.
- **setting**: a repository setting, recorded in the register below.
- **review**: judged in review. Kept to a few.

## 1. Files

- [ ] **F1** Markdown at the root is only `README.md`, `AGENTS.md`, `CLAUDE.md`, `VISION.md`,
      `CONTEXT.md`, plus `CHANGELOG.md` where releases are cut. `LICENSE` where public; tool
      dotfiles are fine. Durable docs live in `docs/`, specs in `specs/`. *check*
- [ ] **F2** `CLAUDE.md` is the single line `@AGENTS.md`, for sessions opened by hand. *check*
- [ ] **F3** `AGENTS.md` is under 200 lines, with these sections in this order: What this is
      (two lines and a link to `VISION.md`), Commands (setup, check, run, deploy), Where truth
      lives, Held paths (paths whose merge waits for the owner's click), Smoke journeys (repos
      that deploy), Gotchas (each one cost a real session). It restates nothing from this file,
      and its relative links resolve. *check*
- [ ] **F4** `VISION.md`, under 100 lines: purpose, who it serves, what it accepts and what it
      resists (scope written as rules a reviewer can test a change against), and how success is
      measured. Milestones live with the backlog, not here. *check* (present, sections)
- [ ] **F5** `CONTEXT.md` is the domain glossary; code, docs and agents use its words. *check*
- [ ] **F6** A procedure agents repeat (a release step, screen baselines, a new module) is a skill
      in `.agents/skills/<name>/SKILL.md`, not prose in `AGENTS.md`. *review*

## 2. Planning

- [ ] **P1** The backlog lives in one place: the agent platform's task record. GitHub issues
      are for reports from outside only; an issue a contributor files is triaged into the task
      record and closed with a link. *review*
- [ ] **P2** Milestones are project tags in the task record, named for the outcome
      (`M<n> — <outcome>`), never a date, and each says when it is done. They live with the
      backlog, not in `VISION.md` and not as GitHub milestones. *review*
- [ ] **P3** `.infinitary/settings.json` carries the repository's scope, taken from what
      `VISION.md` accepts, and its rigor. *check* (present once `VISION.md` is)

## 3. Repository settings

- [ ] **R1** Squash merges only; delete the branch on merge. *setting*
- [ ] **R2** A one-sentence description of what the repository is, and topics. *setting*
- [ ] **R3** Public repositories: `main` protected with the required checks; GitHub secret
      scanning, push protection and private vulnerability reporting on. Private repositories on
      the free plan cannot be protected; the merge review is the gate there. *setting*

## 4. Commits and releases

- [ ] **C1** Conventional commits. The pull request title is the squash subject and carries the
      highest-ranked type in it (`feat` > `fix` > `perf`/`refactor` > `docs` > `chore`/`test`).
      *check*
- [ ] **C2** release-please keeps the release pull request and `CHANGELOG.md` through the shared
      `release-please.yml`; the shared `weekly-release.yml` merges it on Mondays; both sign in
      as the release bot app, never `GITHUB_TOKEN`. Publishing hangs off the release event. A
      repository that ships no release says so in a waiver. *check*

## 5. CI

- [ ] **G1** One `check` command runs locally exactly what CI runs, and `AGENTS.md` names it.
      *review*
- [ ] **G2** Every pull request runs lint with zero warnings, a format check, the tests and a
      build of every shipped artifact. No soft-fail steps. Which tests get written is the
      platform's built-in test rule, so there is no coverage floor to chase. *review*
- [ ] **G3** Shared jobs come from lifekit-hq/.github, pinned to the standard's version tag:
      `standard.yml` and `secrets-scan.yml` (full history) on every pull request. *check*
- [ ] **G4** Installs are frozen to the lockfile (`npm ci`, `dotnet restore --locked-mode`,
      `uv sync --locked` or hashed requirements). A global or `--no-save` install of a tool is not
      the project's dependencies and is fine. Dependabot watches every ecosystem, GitHub
      Actions included, with a 7-day cooldown; security updates skip the cooldown. Dependency
      install scripts run only for packages on an allowlist. *check* (installs and Dependabot
      for npm, dotnet, uv, yarn and pnpm; the allowlist and pip's hashed requirements stay in
      review)
- [ ] **G5** Dependency advisories and a licence allowlist run on every pull request; an ignored
      advisory carries a reason and a revisit condition. *review*
- [ ] **G6** Every workflow that runs on `push` or `pull_request` carries the concurrency block;
      caches use the toolchain's own flag; public pull request jobs run on hosted runners and a
      private caller passes its runner labels as an input. *check* (concurrency)
- [ ] **G7** Docker builds copy manifests before sources, never rely on cache-mount contents
      across `RUN` steps, and write the build cache from `main` only. *review*

## 6. Code

- [ ] **K1** Follow the repository's existing pattern before any outside one. New tools and
      products are TypeScript, Python where the domain fixes it; existing repositories keep
      their language. *review*
- [ ] **K2** Local-first and containerized; one store per kind of data; scale on a measured
      requirement, not a guess. *review*
- [ ] **K3** No source file over 1,000 lines. Files already over it are listed in the check's
      input and may not grow. *check*
- [ ] **K4** Inside a product, each module owns its schema, reads other modules through ports,
      and an architecture test keeps it liftable in one pull request. *check* (the repository's
      architecture test)

## 7. Running services

For repositories that deploy.

- [ ] **S1** The platform contract, owned by lifekit-stack and checked by its deploy: health and
      readiness, `/metrics`, JSON logs with the trace id, OTLP traces, behind the edge, runs
      alone. Its own topics once the events platform exists.
- [ ] **S2** Deploys run only from `main` through CI. The shared `smoke.yml` then runs the
      journeys `AGENTS.md` lists: under 5 minutes, read-only against production, asserting
      outcomes. A failure fails the deploy. *check*
- [ ] **S3** `docs/runbook.md` is shaped as failure modes: one distinguishing check and one
      action each. *review*
- [ ] **S4** A repository that runs untrusted code ships `docs/threat-model.md`. *review*

## 8. README

- [ ] **D1** What it is and how to run it come first; every capability claim carries its tier
      (production, experimental, paper); non-goals are listed; a docs map and the licence close
      it. No process history and no claim a reader cannot verify. *review*

## 9. UI and UX

For repositories with a user interface, which the shared `standard.yml` takes as `ui: true`.

- [ ] **U1** Screens are built from `@lifekit-hq/*` tokens and components at lifekit-common's
      current major, never from copied values. lifekit-chrome-check holds it with its version-lag
      rule. *check* (lifekit-common)
- [ ] **U2** Screens follow lifekit-common's
      [UI/UX principles](https://github.com/lifekit-hq/lifekit-common/blob/main/docs/design/guardrails.md);
      its checks and consumer lint hold their rules. *check* (lifekit-common)
- [ ] **U3** `PRODUCT.md` and `DESIGN.md` sit at the root as the design context for impeccable.
      They are the only root Markdown beyond F1's list, and only where `ui: true`. *check*

## 10. Shared tooling

- [ ] **T1** A workflow, config or component two repositories need is built once: workflows and
      templates in lifekit-hq/.github, packages and presets in lifekit-common. A copy in one
      repository is replaced by the shared piece when it fits unchanged; otherwise a waiver says
      why. *check* (known copies)

| Shared piece | Home |
| --- | --- |
| `standard.yml`, `secrets-scan.yml`, `release-please.yml`, `weekly-release.yml`, `smoke.yml`, `python-ci.yml`, `AGENTS.md` and `VISION.md` templates | lifekit-hq/.github |
| `screen-baselines.yml`, `@lifekit-hq/*` packages, lint and format presets | lifekit-common |

## Adoption

- Version 2 removes from version 1: the `merge:auto` and `merge:review` labels (and
  `merge-class.yml`), branch names from `gh issue develop`, `CLAUDE.md` as the main harness
  file, the required pre-commit hook, `SECURITY.md` in each repository (the organization
  default in this repository covers it) and the coverage floor.
- Version 3 adds section 9 (U1 to U3) and the `ui` input of `standard.yml`. A repository without a
  user interface meets version 3 unchanged; a user-interface repository meets it once it passes `ui: true`
  and keeps `PRODUCT.md` and `DESIGN.md` at its root.
- Each amendment that changes a rule raises the version: a new major tag (`v4`) on the shared
  workflows, with `standard.yml`'s `standard-ref` default bumped to it in the same change.
  Dependabot proposes the new tag in every repository, and that pull request fails until the
  repository meets the new items, so an amendment re-audits every repository by itself. A fix
  that changes no rule moves the major tag (`v3`) to the fixed commit; callers pin the major.
- Waivers are inputs to `standard.yml` in the repository's own CI, each with its reason; the
  check prints them on every run.
- Frozen repositories are exempt until they are unfrozen; adoption is then their first change.
- This repository holds the organization's community-health files at its root, so it waives F1
  for them, and it calls its own workflows from the same commit, so it waives C2, G3 and T1;
  its waivers print on every run like any other.
- Out of scope: archived repositories, configuration mirrors written by a sync job, and
  personal practice repositories that hold no product.

| Repository | Tier | Version | Waivers |
| --- | --- | --- | --- |
| lifekit-stack | Kept | 2 | F4: VISION.md lands with the backlog and milestones, planned separately |
