# Repository gold standard

Version 9.11.5. What every kept repository in lifekit-hq and dsdevq has. Version 5 rests on public
standards: section 1 names each one, what we pick among its options and how it is held, and never
restates it. Sections 2 to 10 hold only the choices that are ours. It replaces version 9.11.4, which
fixed G10's API fuzz on a slow or busy runner; version 9.11.3 had carried the shared skill's copy onto Dependabot's pin bumps; version 9.11.2 had fixed the smoke job's time limit; version 9.11.1 had fixed the weekly release's wait for checks; version 9.11.0 had added Dependabot alerts in a private repository to G4; version 9.10.0 had added the shared bug workflow; version 9.9.0 had added U4, page scores, and S6, service levels, whose item this version writes out; version 9.8.0 had added G10, the nightly exploration; version 9.7.0 had added F7, G9 and K5 and widened K1; version 9.6.1 fixed the weekly release; version 9.6.0
added S5, error reporting for a running service; version 9.5.0 had added R3's CodeQL rule; version 9.4.0 had checked the subject a merge queue lands; version 9.3.1 fixed the weekly release on a merge queue; version 9.3.0 had made A6's cap read what lands; version 9.2.0
added A9's check of dangerous workflows before merge; version 9.1.0 had added A6's cap on majors; version 9 had added a rule on the test environment (G8). Version 8 had replaced version 7, which
let callers pin the major tag; it has them pin an exact release tag and makes a new item
warn for one release before it fails. Version 7 had added to G4 the title prefix on Dependabot's
pull requests. Version 6
had added Dependabot alerts and security updates in public repositories. Version 5 had added G4's
grouping and merge rule to version 4, which had replaced version 3,
which wrote every rule in its own words.

A repository's rules live in two homes. Everything a repository needs to be built, checked,
released, deployed and fixed lives in the repository or in a shared piece it pins: this standard,
lifekit-common and the skills synced from lifekit-hq/.github. Its `AGENTS.md`, `.agents/skills`,
git hooks, agent hooks and CI carry them, so a person or an agent with no agent platform follows
them (F7). Facts of one project live in that repository's `AGENTS.md`. What only the platform's
crew does, such as how it asks the owner, consents, schedules and reports, lives in the platform
and the owner's standing directions, and no repository depends on it. Each rule is kept once, at
the highest layer where it holds, and a rule broken twice gets a check instead of more words.

Each item says how it is held:

- **check**: the shared `standard.yml` fails the pull request. File-shaped items run in
  [alint](https://github.com/zeropier/alint) with `standard/alint.yml`; the workflow-wide ones,
  the waivers and the file-size exceptions run in `standard/check.sh`; the pull request title runs
  in `amannn/action-semantic-pull-request`.
- **health**: the shared `health.yml` fails its run on `main` and its weekly run: the community
  profile and the OpenSSF Scorecard score. Both read the repository as GitHub sees it, so they run
  after merge, not on a pull request. Public repositories only.
- **setting**: a repository setting, recorded in the register below.
- **review**: judged in review. Kept to a few.

## 1. Adopted standards

We follow these as published. Where a standard leaves a choice, our pick is in the third column.

| Id | Standard | Our pick | Held |
| --- | --- | --- | --- |
| A1 | [GitHub Community Standards](https://docs.github.com/en/communities/setting-up-your-project-for-healthy-contributions/about-community-profiles-for-public-repositories) | Every item on the repository's Community Standards page is ticked (health percentage 100, security policy present). The files come from the account's `.github` repository; a repository keeps its own copy only to differ. The one setting among the items, Repository admins accept content reports, is Settings, Moderation options, Reported content set to Prior contributors and collaborators; All users leaves it unticked. | health |
| A2 | [Standard Readme](https://github.com/RichardLitt/standard-readme/blob/main/spec.md) 1.3.0 | [`templates/README.md`](templates/README.md) is the filled-in layout. One extra section, Status, gives each capability its tier: production, experimental or paper. | check (sections) |
| A3 | [choosealicense.com](https://choosealicense.com) and [SPDX](https://spdx.org/licenses/) identifiers | MIT, in `LICENSE` at the root, where GitHub detects its SPDX id. | health (A1) |
| A4 | [Contributor Covenant](https://www.contributor-covenant.org/version/3/0/code_of_conduct/) 3.0 | The account default, unchanged apart from its contact. | health (A1) |
| A5 | [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/) 1.0.0 | The pull request title is the squash subject and carries the highest-ranked type in it: `feat` > `fix` > `perf`/`refactor` > `docs` > `chore`/`test`. | check (title); review (rank) |
| A6 | [Semantic Versioning](https://semver.org/spec/v2.0.0.html) 2.0.0; [CalVer](https://calver.org) for apps | SemVer, cut by release-please, counted as in "What counts as what" below. An app may use CalVer `YYYY.MM.MICRO`; release-please cannot cut it, so that app waives C2 with its release tool named. A repository others install from also holds the cap on majors. | review; the cap is *check* (title job and landing job, `publishes`) |
| A7 | [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) 1.1.0 | release-please's `CHANGELOG.md` stands in for it. | check (C2) |
| A8 | [GitHub Releases](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) via [release-please](https://github.com/googleapis/release-please) | Through the shared workflows in C2. | check (C2) |
| A9 | [OpenSSF Scorecard](https://github.com/ossf/scorecard) | Aggregate score at or above 6.0 (`health.yml`'s `scorecard-threshold`), published to the Scorecard API. In a public repository it also holds what version 3 wrote out: Dependabot present, dependencies pinned, advisories; and what it adds: branch protection as it sees it, token permissions, dangerous workflows. A pull request that adds a dangerous-workflow finding its base branch lacks also fails before merge. | health; the added finding is *check* (`dangerous workflows (A9)` job) |

### What counts as what (A6)

Each kind of release has one test: does an app have to change anything? Only a yes makes a major.

| Release | When | Example |
| --- | --- | --- |
| Patch | It fixes a defect, and apps change nothing. | A wrong default corrected. |
| Minor | It adds something; deprecates an old way that keeps working; removes what no app uses, checked across every app; or adds a rule that only warns. | A new input; `@deprecated` on an old one; a new standard item that warns. |
| Major | An app must change its code, config or checks to keep building, passing and looking the same. | A removed input; a rule that starts failing; a changed default look. |
| App major | A milestone set on purpose with release-please's `release-as`. Apps never mark a change breaking. | finance-sentry 2.0. |
| No release | Docs, tests, CI and chores. | `docs:`, `test:`, `ci:`, `chore:` titles. |

- A breaking change to what others install ships first as a minor that keeps the old way working
  and marks it deprecated; one later major removes the deprecations.
- A repository others install from (lifekit-common's packages, these shared workflows) ships at most
  one major per cap window, 90 days, counted from the date of its newest `vN.0.0` tag. It passes
  `publishes: true` to `standard.yml`, whose title job then checks a title with `!` or a body with a
  `BREAKING CHANGE` footer against the window. There is no bypass label; an exception goes through
  the owner's click.
- A repository that publishes packages has two channels: stable on npm tag `latest`, and next
  builds (`X.Y.Z-next.N`) on npm tag `next`. There are no alpha, beta or release candidates. The
  standard's own experimental stage is a rule that only warns.
- A repository on 0.x sets release-please's `bump-minor-pre-major`, so a breaking change raises the
  minor and never jumps it to 1.0.0.

## 2. Files

- [ ] **F1** Markdown at the root is only `README.md`, `AGENTS.md`, `CLAUDE.md`, `VISION.md`,
      `CONTEXT.md`, plus `CHANGELOG.md` where releases are cut; tool dotfiles are fine. Community
      files a repository keeps for itself sit in `.github/`. Durable docs live in `docs/`, specs in
      `specs/`. *check*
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
- [ ] **F7** Self-contained harness: every rule a repository needs to be built, checked,
      released, deployed and fixed lives in it or in a shared piece it pins (this standard,
      lifekit-common, synced skills): `AGENTS.md`, `.agents/skills`, git hooks, agent hooks and CI.
      `AGENTS.md` points to no retired home (fleet-policy, firstmate) and keeps engineering facts
      in the repository, as the owner's vault decision 0001 set. Infinitary runs a repository's
      `PreToolUse` and `PostToolUse` hooks only and never a Claude plugin, so a gate that a `Stop`
      hook or any other event runs is also run by a git hook or a CI job. The bug workflow is the
      shared skill `.agents/skills/fix-a-defect`, a copy of lifekit-hq/.github's at the pinned tag,
      with `.claude/skills/fix-a-defect` linked to it. The weekly `harness-sync.yml` opens the pull
      request that brings the copy to the tag, and `dependabot-auto-merge.yml` pushes the copy at
      the new tag onto a Dependabot pull request that moves the `standard.yml` pin. *check*
      (warns: a retired name in `AGENTS.md`; a command under a `.claude/settings.json` hook event
      other than `PreToolUse` and `PostToolUse` that no git hook, lefthook or pre-commit config or
      workflow also names; a copy of the shared skill that is missing or differs from the pinned
      tag's; the rest is review)

## 3. Planning

- [ ] **P1** The backlog lives in one place: the agent platform's task record. GitHub issues
      are for reports from outside only; an issue a contributor files is triaged into the task
      record and closed with a link. *review*
- [ ] **P2** Milestones are project tags in the task record, named for the outcome
      (`M<n> — <outcome>`), never a date, and each says when it is done. *review*
- [ ] **P3** `.infinitary/settings.json` carries the repository's scope, taken from what
      `VISION.md` accepts, and its rigor. *check* (present once `VISION.md` is)

## 4. Repository settings

- [ ] **R1** Squash merges only; delete the branch on merge. A squash commit's subject is the pull
      request's title and its message is the pull request's description, so a release footer such
      as `BREAKING CHANGE:` goes in the description. Where a merge queue runs, the commit it lands
      has the subject "title (#N)". *setting*; the landed subject is *check* (`landed subject (R1)`,
      where a repository passes `merge_group`)
- [ ] **R2** Topics name the repository's domain and stack. *setting*
- [ ] **R3** Public repositories: `main` protected by a ruleset with the required checks (Scorecard
      reads rulesets with the default token, not classic protection); secret scanning, push
      protection and private vulnerability reporting on. Private repositories on the free plan
      cannot be protected; the merge review is the gate there. A public repository that runs CodeQL
      also has a `code_scanning` rule in that ruleset: tool CodeQL, security alerts at medium or
      higher, alerts at errors. GitHub does not apply that rule to a merge queue's groups, so it
      gates pull requests only. *setting*; the rule is *health* (`CodeQL rule (R3)`, `health.yml`)

## 5. Releases

- [ ] **C2** release-please keeps the release pull request and `CHANGELOG.md` through the shared
      `release-please.yml`; the shared `weekly-release.yml` merges it on Mondays; both sign in
      as the release bot app, never `GITHUB_TOKEN`. Publishing hangs off the release event. A
      repository that ships no release says so in a waiver. *check*

## 6. CI

- [ ] **G1** One `check` command runs locally exactly what CI runs, and `AGENTS.md` names it.
      *review*
- [ ] **G2** Every pull request runs lint with zero warnings, a format check, the tests and a
      build of every shipped artifact. No soft-fail steps. *review*
- [ ] **G3** Shared jobs come from lifekit-hq/.github, pinned to an exact release tag of the standard (`v9.0.2`):
      `standard.yml` and `secrets-scan.yml` (full history) on every pull request; in public
      repositories, `health.yml` on `main` and weekly. *check* (an exact tag passes; the major tag of version 7 warns in versions 8 and 9 and fails from version 10)
- [ ] **G4** Installs are frozen to the lockfile. Dependabot waits 7 days before proposing a
      version (security updates skip the wait). Dependabot groups each ecosystem's minor and patch
      updates into one pull request; a major stays its own pull request, except that packages
      which must move together (a family such as `@angular/*`) form one group across every update
      type, listed before the catch-all group, so a family bump is one pull request. Each
      ecosystem sets `commit-message: prefix: "chore(deps)"`, so Dependabot titles its pull request
      `chore(deps): bump ...`, a subject A5 accepts. A pull request whose
      every update is a semver patch or minor merges on its own once the required checks pass,
      through GitHub's native auto-merge started by `dependabot-auto-merge.yml`, which signs in as
      the release bot app, never `GITHUB_TOKEN`, so the merge fires push workflows such as
      deploys. A 0.x minor counts as a major. A major gets the label `major` and waits for its
      per-repository task. A repository the Adoption register names, with its reason, passes
      `auto-merge: false`, which only labels, and a person merges its pull requests. Dependency
      install scripts run only for packages on an allowlist. Every kept repository has Dependabot
      alerts on, and a public one has Dependabot security updates on too (Settings > Advanced
      Security); security updates raise the security pull requests that skip the cooldown, and
      Scorecard reads neither. Dependabot's docker and docker-compose
      updaters read Docker Hub only, so an entry that tracks an image on another registry
      (ghcr.io, mcr.microsoft.com) ignores it by `dependency-name`, the name Dependabot gives the
      image: without its registry host, so `logto-io/logto` for `ghcr.io/logto-io/logto`.
      Dependabot tracks an image that has a tag or a digest, and a compose image written as
      `${VAR:-default}` is its default, so `${APP_IMAGE:-ghcr.io/lifekit-hq/app:1.0}` needs the
      ignore `lifekit-hq/app`. *check* (cooldown, grouping, the title prefix,
      Dependabot alerts in every repository and an unignored non-Docker Hub image, and in a private repository Dependabot's presence
      and frozen installs, which Scorecard never reads there; the merge rule, the allowlist and
      security updates, which a workflow's token cannot read, stay in review)
- [ ] **G5** A licence allowlist runs on every pull request; an ignored advisory carries a reason
      and a revisit condition. *review*
- [ ] **G6** Every workflow that runs on `push` or `pull_request` carries the concurrency block;
      caches use the toolchain's own flag; public pull request jobs run on hosted runners and a
      private caller passes its runner labels as an input. *check* (concurrency)
- [ ] **G7** Docker builds copy manifests before sources, never rely on cache-mount contents
      across `RUN` steps, and write the build cache from `main` only. *review*
- [ ] **G8** A test controls what it reads from its environment, so a run on a clean runner
      and a run on a laptop agree. Time comes from one injected clock, never the real one (a
      fixed clock in a test, the system clock only where the app starts). A test that needs
      Docker, a fixed port or a network service starts it itself on a free port, or skips with a
      stated reason when the service is absent (`skip: needs Docker`), and never fails for it.
      A skipped test names its reason in the report, and a CI job that must run it fails when
      it skipped. Every CI job names its runner image by version (`ubuntu-24.04`), never
      `ubuntu-latest`, so an image change arrives as a pull request. *review* (a new item
      raises no warning in version 9; a check may follow once the review shows a stable shape)
- [ ] **G9** Tests follow six rules. **Intent**: a test exists for a stated intent only (the
      request, a standing ruling or a bug being fixed) and names its source. **Fixture**: realistic
      data and real readings, never invented ones. **Failure**: a test fails on a describable bug;
      its expected value is typed, worked out from the input or read from the constant another test
      owns, never computed by the code under test; it asserts what that code did, never what a
      stand-in was set to return; it makes an assertion. **Layer**: the cheapest layer that sees
      the intent. **Owner**: one test owns each fact and states it; a value is pinned only where
      another consumer depends on it, and the pin is derived from its source. **Gate**:
      deterministic checks that finish within five minutes run on every change; probes that can
      fail without a code change and end-to-end journeys run when their coverage changes; the whole
      suite runs before a release. A failing test is a bug report first: diagnose the cause before
      touching its expectation. A test that fails only because the product changed on purpose is
      re-typed only if it serves a stated intent, and is otherwise deleted. An intermittent failure
      is reproduced in its ordering and fixed at its owner (app, test or runner), with no retry or
      sleep. A test file, helper or stand-in a change edits is brought to these rules in the same
      pull request. A test a change adds is run once against code it should reject and seen to
      fail. *review*
- [ ] **G10** A repository with a user interface explores a throwaway copy of itself every night, so
      bugs surface before a person meets them. It calls the shared `explore.yml` from a workflow
      triggered by `schedule`, at 02:00 Europe/Dublin (the `timezone` key of a schedule), on a
      GitHub-hosted `ubuntu-24.04` runner. The run starts the repository's own compose file as a
      throwaway stack, loads test data (never production data) and signs in a test user. A random
      user (Playwright steered by fast-check's model-based runner) and an API fuzz (Schemathesis in
      stateful mode against the OpenAPI document, after a coverage pass of its boundary values
      outside the budget) run for the time budget, 20 minutes each by default, from a seed that
      defaults to the run number. A step fails on an uncaught page error,
      a console error, a response of 500 or above or an empty main region; an API answer fails on a
      5xx or a broken schema. A failure prints its seed, its shortest path and the command that
      replays it, and keeps a scrubbed Playwright trace and the stack's error logs. A failed run on
      `main` reaches triage through S5's failed-run rule. *check* (a repository with `ui: true`
      calls `explore.yml` from a scheduled workflow; the throwaway stack and the test data stay in
      review; the item warns until version 10)

## 7. Code

- [ ] **K1** Follow the repository's existing pattern before any outside one. Adopt first: use
      what already runs in the stack, then a maintained tool used unchanged, and write our own code
      last, only when both are blocked. A pull request that adds a tool or its own code names what
      it checked first. New tools and products are TypeScript, Python where the domain fixes it;
      existing repositories keep their language. *review*
- [ ] **K2** Local-first and containerized; one store per kind of data; scale on a measured
      requirement, not a guess. *review*
- [ ] **K3** No source file over 1,000 lines. Files already over it are listed in the check's
      input and may not grow. *check*
- [ ] **K4** Inside a product, each module owns its schema, reads other modules through ports,
      and an architecture test keeps it liftable in one pull request. *check* (the repository's
      architecture test)

- [ ] **K5** Fix the class: a fix names the class of the problem, not the one case, and puts the
      fix where a check, a hook or a shared library enforces it. A one-off workaround is not a fix.
      *review*

## 8. Running services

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
- [ ] **S5** A running service reports its errors to the shared tracker (Bugsink on lifekit-vps)
      through Sentry's own SDK for its language, a browser app through lifekit-common's shared
      reporter. Its release is set to the deployed commit and it sends no personal data: no
      names, emails, account numbers or request bodies. Each kept repository's failed runs on
      `main` reach the owner's triage through a failed-run rule (a GitHub "A workflow run
      fails" rule). *check* (a repository with a production compose file names `SENTRY_DSN` and
      `SENTRY_RELEASE` in it, and a tracked manifest names Sentry's SDK; the rest is review)
- [ ] **S6** Service levels: a running service with an API answers at least 99.5% of its requests
      without a 5xx and 95% of them within 500 ms, each over 30 days. Both are read from the
      `http.server.request.duration` histogram its `/metrics` serves (S1), the name ASP.NET Core
      and OpenTelemetry give it: the 5xx share by its `http.response.status_code` and the 500 ms
      share from its 0.5 s bucket, one of the bucket edges OpenTelemetry's conventions set.
      lifekit-stack's alerts watch both levels. *review*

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
- [ ] **U4** Page scores: a repository with a user interface measures its pages on every pull
      request that changes it, by the shared `lighthouse.yml`. Lighthouse CI runs three times on
      each page the caller lists, in its mobile configuration, and the median of each reading
      meets these targets: Performance 90 or more, Accessibility 95, Best practices 95, SEO 90
      (read only on a page served without sign-in; a signed-in page answers `noindex`), LCP 2.5 s
      or less, CLS 0.1 or less and TBT 200 ms or less. A repository below a target keeps a floor
      at today's number in `lighthouserc.json`; a pull request below its floor fails, and a floor
      only rises (a pull request that lowers one the base branch has fails). The scores go to the
      job summary. *check* (a repository with `ui: true` calls `lighthouse.yml` from a workflow
      triggered by `pull_request`; the targets and floors are judged by that workflow; the item
      warns until version 10)

## 10. Shared tooling

- [ ] **T1** A workflow, config or component two repositories need is built once: workflows and
      templates in lifekit-hq/.github, packages and presets in lifekit-common. A copy in one
      repository is replaced by the shared piece when it fits unchanged; otherwise a waiver says
      why. *check* (known copies: the secret scan, release-please and merge-class steps of a
      workflow, and a script named `measure-lcp.mjs`, such as finance-sentry's
      `frontend/scripts/measure-lcp.mjs`, which copies `lighthouse.yml`'s run; the script warns
      until version 10)

| Shared piece | Home |
| --- | --- |
| `standard.yml`, `health.yml`, `secrets-scan.yml`, `release-please.yml`, `weekly-release.yml`, `smoke.yml`, `explore.yml`, `lighthouse.yml`, `python-ci.yml`, `dependabot-auto-merge.yml`, `harness-sync.yml`; the `fix-a-defect` skill; `AGENTS.md`, `VISION.md` and `README.md` templates; community files and issue and pull request templates | lifekit-hq/.github |
| `screen-baselines.yml`, `@lifekit-hq/*` packages, lint and format presets | lifekit-common |

## Adoption

- Version 9.11.5 changes no rule. It writes out S6, service levels, which version 9.9.0's entry
  below adds but section 8 left out: its list stopped at S5. S6 stays held in review, so no check
  changes and a repository changes nothing to keep passing. The self-test now fails when the
  standard names an item it never writes out, or when a comment calls an item new in a release
  whose entry does not name it, as `standard/check.sh` did when it called G10 new in 9.9.0; G10
  came in 9.8.0.
- Version 9.11.4 changes no rule. It fixes G10's API fuzz on a slow or busy runner. Under the time
  budget Schemathesis gives its coverage phase only a third of the run, and such a runner ran out
  of it before the OpenAPI document's boundary and schema-breaking values went out, so a 5xx on one
  of them was missed. `explore/api-fuzz/run.sh` now runs a coverage pass without the budget first,
  then the same time-budgeted run as before; the job takes one coverage pass longer. A repository
  that calls `explore.yml` moves its pin to `v9.11.4` to get the fix.
- Version 9.11.3 makes a Dependabot pull request that moves the `standard.yml` pin carry the shared
  skill's copy at the new tag. F7's check compares the copy with the tag `standard.yml` is pinned
  to, so from version 10 such a pull request would fail until the copy moved too, while the weekly
  `harness-sync.yml` on the default branch still reads the old pin. `dependabot-auto-merge.yml`
  gains a harness copy job that runs after its decision and pushes the copy as the release bot, in
  one commit marked `[dependabot skip]` so Dependabot keeps rebasing the pull request. It pushes
  nothing when the pin stays, when `standard.yml` is called at more than one tag, or when the
  repository holds no copy yet, which the weekly sync adopts. The run that push starts keeps the
  decision made on Dependabot's commit. A weekly sync that finds the copy already current closes its
  own open pull request, which would otherwise put an older copy back. A repository already calling
  `dependabot-auto-merge.yml` needs no change: the job runs once its pin reaches 9.11.3. Version
  9.11.3 changes no rule.
- Version 9.11.2 changes no rule. It fixes S2's `smoke.yml`, whose five-minute job limit also had to
  hold the checkout, the browser image and the npm install, so a first smoke after a deploy, with a
  failed first try and a retry that signs in again, was cancelled with a journey unfinished, and a
  cancelled job skips the scrub and the upload. S2's five minutes now bound the journeys themselves,
  retries included, through Playwright's global timeout (a shorter one in the caller's config
  stays), and the job has ten. A run that outlasts the five minutes fails, and the results of its
  finished journeys are scrubbed and kept. A repository that pins `smoke.yml` at an older tag, the
  major tag `v4` included, moves its pin to `v9.11.2` to get the fix.
- Version 9.11.1 changes no rule. It fixes C2's `weekly-release.yml`, whose 10-minute job timeout
  could end the Monday run while it waited for the release commit's checks. When the release branch
  is behind main, the job updates it, and the new commit's checks run in full: about 13 minutes in
  one repository and 28 in the slowest. The job's timeout is now 60 minutes, and the self-test
  replays both repositories' recorded checks after a branch update against it. A repository that
  pins `weekly-release.yml` at an older tag moves its pin to `v9.11.1` to get the fix.
- Version 9.11.0 adds to G4 Dependabot alerts in a private repository: a private one without them
  warns in this release and fails from version 10, as a public one already does. The reading comes
  from the same GraphQL query as a public repository's, read for every repository now, so a private
  one whose workflow token cannot read it warns "unread". Security updates stay in review: their
  reading needs an administrator's token.
- Version 9.10.0 adds the shared bug workflow, `.agents/skills/fix-a-defect/SKILL.md`, and the way it
  reaches a repository. Its steps are detect, triage, reproduce, fix the class, verify and learn. A
  repository calls the new `harness-sync.yml` weekly and on demand with the release bot app's id and
  key; each run opens or updates one pull request that copies the skill folder at the caller's pinned
  tag and links `.claude/skills/fix-a-defect` to it, so a person or an agent opening Claude Code by
  hand finds it. The script is `standard/harness-sync.sh`; actions-template-sync would need
  an ignore file in every repository to stay on one folder, and a file the copy drops stays unless
  its non-default force-deletion option is set. F7 gains a warning, run in
  `check`, for a missing or changed copy; it fails from version 10 like every new item, and `F7:`
  waives it with a reason. Version 9.10.0 changes no other rule.
- Version 9.9.0 adds U4, page scores, and S6, service levels, and the shared `lighthouse.yml` and
  a k6 step in `explore.yml`. `check` in `standard.yml` warns when a repository with `ui: true` calls
  no `lighthouse.yml` from a workflow triggered by `pull_request`, and warns on a script named
  `measure-lcp.mjs` (T1's known copy); `U4:` and `T1:` waive them with a reason, and both fail from
  version 10 like every new item. S6 is held in review, since its alerts live in lifekit-stack. A
  repository adopts U4 by copying `templates/lighthouse.yml` and listing the pages it serves without
  sign-in; where a page is below a target it commits the floors the job prints in
  `lighthouserc.json`. A repository with an API adopts the nightly load step by passing
  `read-routes` to `explore.yml`. Version 9.9.0 changes no other rule.
- Version 9.8.0 adds G10, the nightly exploration, and the shared `explore.yml` with the two
  drivers it runs (`explore/`). `check` in `standard.yml` warns when a repository with `ui: true`
  calls no `explore.yml` from a scheduled workflow, and `G10:` waives it with a reason; it fails
  from version 10 like every new item. The workflow takes the caller's compose file, the command
  that loads its test data, the base and OpenAPI URLs (which must be localhost, so it never runs
  against a deployed app), the sign-in command, minutes and a seed. A repository adopts it by copying
  `templates/explore.yml` and writing a compose file, a data command and a sign-in command. Version
  9.8.0 changes no other rule.
- Version 9.7.0 adds F7, G9 and K5, and widens K1. All are held in review except F7's two
  warnings, which run in `check` and fail from version 10 like every new item; `F7:` waives them
  with a reason. F7 warns when `AGENTS.md` names fleet-policy or firstmate, and when a command under
  a `.claude/settings.json` hook event other than `PreToolUse` and `PostToolUse` (a `Stop` hook
  above all) is named by no git hook, lefthook or pre-commit config or workflow, because
  Infinitary never runs those events. G9 states the test rules the platform serves its crew, in the
  standard's own words. K1's adopt-first order and K5, fix the class, move here from the owner's
  standing directions, and the item a repository adopts is the one this file names. Version 9.7.0
  changes no other rule.
- Version 9.6.1 changes no rule. It fixes C2's `weekly-release.yml`, which stopped the Monday merge
  on a check run that a newer run of the same workflow had replaced. Release Please pushes the
  release branch and then edits its description, and a workflow that runs on both events with
  `cancel-in-progress` leaves the push's run cancelled beside the edit's. The job now sets aside a
  workflow run once every check in it has a newer run of the same name, as a pull request's required
  checks count only each workflow's newest run. A failed or cancelled check that nothing replaced
  still stops the merge, as does a failed job whose name another workflow also uses. A repository
  that pins `weekly-release.yml` at an older tag, the major tag `v4` included, moves its pin to
  `v9.6.1` to get the fix.
- Version 9.6.0 adds S5, error reporting for a running service, held by `check` in `standard.yml`.
  A repository with a production compose file (a name that holds `compose` and `prod`) names
  `SENTRY_DSN` and `SENTRY_RELEASE` in it, and a tracked manifest (`package.json`,
  `pyproject.toml`, `requirements*.txt`, `uv.lock`, `go.mod`, a `.csproj` or
  `Directory.Packages.props`) names Sentry's SDK. The check warns for each gap, and fails from
  version 10 as every new item does; `S5:` waives it with a reason. A browser app, which has no
  compose file, and the failed-run rule are judged in review. Version 9.6.0 changes no other rule.
- Version 9.5.0 adds R3's CodeQL rule to the main ruleset of each public repository that runs CodeQL,
  with the settings finance-sentry's ruleset carries (FIS-99): tool CodeQL, security alerts at medium
  or higher, alerts at errors. The rule gates pull requests, and an alert holds one only where its
  lines are in that pull request's diff. A merge queue's groups are outside the rule, so a queue's
  landing is not gated by it. `health.yml`'s `CodeQL rule (R3)` job warns while `main` lacks the rule
  (`R3:` waives it with a reason) and fails from version 10, as every new item does. Version 9.5.0
  changes no other rule.
- Version 9.4.0 sets R1's squash settings in its text and checks what lands. A squash commit's
  subject is the pull request's title and its message is the pull request's description
  (`squash_merge_commit_title` PR_TITLE, `squash_merge_commit_message` PR_BODY), so A5's title is the
  subject every time, and a release footer goes in the description, which A6's title job already reads.
  GitHub refuses a queued merge that names its own commit words, so under a merge queue the subject
  is whatever the settings give. The `landed subject (R1)` job of `standard.yml` reads the commit the
  queue lands on a `merge_group` event: its subject must be the pull request's title and `(#N)`, N read
  from the queue branch's name. A
  repository adds the `merge_group` trigger, grants `pull-requests: read` to its standard call and
  requires `standard / landed subject (R1)`. Like the landing cap it fails at once, because only a queue
  runs it, so no pull request turns red until it adds the trigger. A repository that pins `standard.yml`
  at an older tag gets the job when it moves its pin to `v9.6.0`.
- Version 9.2.0 adds A9's check of dangerous workflows before merge, held by `check` in the
  `dangerous workflows (A9)` job of `standard.yml`. It runs Scorecard's Dangerous-Workflow check, the
  one `health.yml` scores, on the pull request and on its base commit, and fails when the pull
  request adds a finding the base lacks. Like A6's cap, it fails at once in a minor, because it only
  fails new findings, so a warning would protect no repository that is green today. A finding the base
  already has passes, and Health keeps reporting it. A pull request that moves a flagged workflow to a
  new file counts as adding it. A repository waives it with `A9:` and a reason. The job's name is the
  check callers' branch protection requires; a repository that pins `standard.yml` at an older tag
  gets the check only after it moves its pin to `v9.2.0`.
- Version 9.3.0 makes A6's cap read what lands. A squash merge can set its own message, so a
  breaking change could land under a message no pull request check read. The `major cap on landing
  (A6)` job of `standard.yml` runs the cap on a merge group's commit message when the repository
  passes `publishes: true`. A repository adds the `merge_group` trigger to its caller, turns on a
  merge queue and requires `standard / major cap on landing (A6)`, so the queue refuses a major
  inside the cap before it reaches the default branch. Without a queue the pull request check is the
  only gate. Like the pull request check it fails at once where `publishes` is on.
- Version 9.3.1 changes no rule. It fixes C2's `weekly-release.yml` on a default branch that
  requires a merge queue, where `gh pr merge` refused the Monday merge. There the job adds the release
  pull request to the queue at the commit whose checks passed and keeps its branch, and the queue
  merges it once its `merge_group` checks pass. It queues with GitHub's `enqueuePullRequest`, so the
  repository needs no Allow auto-merge. A branch without a queue keeps the direct squash merge. A
  repository that pins `weekly-release.yml` at an older tag, the major tag `v4` included, moves its
  pin to `v9.3.1` before it turns on a queue.
- Version 9.1.0 adds A6's cap on majors, held by `check` in the title job of `standard.yml`, and
  writes down what counts as a patch, a minor and a major. A repository others install from passes
  `publishes: true` to `standard.yml`; until then the check does not run. Unlike a new item, it
  fails at once where it is on, because it only fails new breaking pull requests, so a warning would
  protect no repository that is green today. While the repository's newest `vN.0.0` tag is under
  90 days old, a pull request title with `!` or a body with a `BREAKING CHANGE` footer fails, and its message
  names the date the cap ends; ship a deprecation as a minor instead. A repository on 0.x sets
  `bump-minor-pre-major` in `release-please-config.json`. Version 9.1.0 also changes how the
  standard counts its own releases: a rule that adds or tightens is a minor, and the next
  major (`v10.0.0`) cannot ship before Mar 24, 2027, 90 days after `v9.0.0`. This repository
  passes `publishes: true` to its own call.
- Version 9.0.2 changes no rule. It fixes which images G4's check counts as tracked. A compose
  image written as `${VAR:-default}` was skipped, though Dependabot tracks its default, so an
  unignored one outside Docker Hub now fails. So does a tag followed by a variable, as in
  `app:1.0-${SUFFIX}`. An image with no tag or digest, which Dependabot never tracks, no longer
  needs an ignore.
- Version 9.0.1 changes no rule. It fixes G4's check of images outside Docker Hub, which wanted
  the ignore to keep the registry host (`ghcr.io/logto-io/logto`); Dependabot names the image
  without it (`logto-io/logto`), so that ignore matched nothing. The check now reads names and
  ignores as Dependabot does, and an image on `docker.io` counts as Docker Hub. A repository whose
  ignore keeps the host drops the host in the change that takes `v9.0.1`.
- Version 9 adds G8, the test environment: one injected clock, a skip with a reason where Docker
  or another service is absent, and runners pinned by version. It is held in review, so no repository
  turns red; a repository meets it by reading its tests and workflows against the item. It also
  moves the end of G3's warning for the major tag from version 9 to version 10, because version 9
  changes a rule other than G3.
- Version 7 adds to G4 the title prefix on each Dependabot ecosystem, held by `check`. A
  repository meets it once every ecosystem in `.github/dependabot.yml` sets
  `commit-message: prefix: "chore(deps)"`. Dependabot titles a pull request when it opens it, so one
  already open as "Bump ..." keeps that title: comment `@dependabot recreate` on it after the
  prefix is on the default branch. The pull request that moves a repository to v7 is itself such a
  title, so a repository sets the prefix before it takes the tag.
- Version 6 adds to G4 Dependabot alerts and security updates in public repositories. A
  repository meets it once both are on; its pull requests fail until alerts are, and a person
  confirms security updates in review.
- Version 5 adds to G4 the grouping of minor and patch updates, held by `check`, and the merge rule
  through `dependabot-auto-merge.yml`, held in review. A repository meets it once each Dependabot
  ecosystem has a group for minor and patch updates and it calls the workflow with the app's ID
  and private key. The release bot app's private key is also stored as a Dependabot secret,
  because a Dependabot pull request reads only those.
- Label-only register: lifekit-stack passes `auto-merge: false` until one revert of an auto-merged
  update has been rehearsed there. This repository's Dependabot pull requests are not auto-merged: its workflows
  are held paths, so the owner merges them. Every other repository auto-merges.
- Version 4 moves to section 1 what version 3 wrote out: D1 (README) to A2, C1 (commit format)
  to A5, R2's description to A1, and, in public repositories, G4's Dependabot and pin checks and G5's advisories to A9.
  Item ids do not change, so D1 and C1 are retired, not reused. It adds `health.yml`.
- A repository meets version 4 once its README follows A2, its community profile is at 100%, its
  Scorecard score meets the threshold and it calls `health.yml`.
- Version 8 changes how releases are cut. Every release gets its own exact tag, a fix included:
  `v8.0.0`, then `v8.0.1` for a fix that changes no rule. Callers pin that exact tag and
  Dependabot proposes each new one, so a fix reaches a repository through a pull request that
  runs its CI first; no tag moves after it is cut. G3 holds it: an exact tag passes, the major
  tag warns in versions 8 and 9 and fails from version 10. It replaces the rule that a fix moves the
  current major tag, which put a fix into every repository at once.
- A new item warns in the minor release that adds it and fails from the next major. The warning
  names the item and the major it starts failing in. `standard/check.sh` holds a new item behind
  `add_new`, which warns; the next major release changes the call to `add`.
- An amendment that adds a rule or makes one stricter raises the minor (`v9.1.0`), and its new
  items only warn. Only a release that turns due warnings into failures, or removes a rule's old
  form, raises the major (`v10.0.0`), and the standard ships at most one major per 90 days, counted
  from its newest `vN.0.0` tag. Every release bumps the `standard-ref` defaults of every workflow that
  declares that input to its exact tag in the same change, and Dependabot
  proposes the new tag in every repository.
- A release that changes no rule raises the patch (`v9.0.1`) and bumps the same `standard-ref`
  defaults.
- Waivers are inputs to `standard.yml` and `health.yml` in the repository's own CI, each with
  its reason; the check prints them on every run.
- A1 and A9 hold for public repositories. A private one does not call `health.yml`: GitHub keeps no
  community profile for it, and Scorecard's action needs paid Advanced Security there.
- Frozen repositories are exempt until they are unfrozen; adoption is then their first change.
- This repository holds the organization's community-health files at its root, so it waives F1
  for them, and it calls its own workflows from the same commit, so it waives C2, G3 and T1;
  its waivers print on every run like any other.
- Out of scope: archived repositories, configuration mirrors written by a sync job, and
  personal practice repositories that hold no product.

| Repository | Tier | Version | Waivers |
| --- | --- | --- | --- |
| memory (private) | production | v4 | A2, C2, F1, F3, F4, G4, G6; the reasons sit in the repository's own standard workflow |
| fundamentals | production | v4 | F4, C2; the reasons sit in the repository's own standard workflow |
| lifekit-stack | production | v4 | F4; the reasons sit in the repository's own standard workflow |
| finance-sentry | production | v4 | None; its standard workflow passes no waivers |
| lifekit-common | production | v4 | F4; the reasons sit in the repository's own standard workflow |
| basket | production | v4 | F4, S2, U3; the reasons sit in the repository's own standard workflow |
| (filled in by each adoption) | | | |
