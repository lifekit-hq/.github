# lifekit-hq/.github

## What this is

The repository gold standard and the shared workflows that enforce it, plus the organization's
community-health defaults. Every kept repository calls what is built here. See [VISION.md](VISION.md).

## Commands

```bash
# Check: what CI runs. Needs actionlint, shellcheck and alint (standard/install-alint.sh installs it) and yq (standard/install-yq.sh).
actionlint .github/workflows/*.yml
shellcheck standard/*.sh tests/standard/*.sh tests/smoke/*.sh tests/explore/*.sh explore/*.sh explore/api-fuzz/*.sh tests/lighthouse/*.sh
tests/standard/install.sh
tests/standard/dependabot-merge.sh
tests/standard/major-cap.sh
tests/standard/harness-sync.sh
tests/standard/dangerous-workflow.sh
YQ="$(standard/install-yq.sh | tail -1)" tests/standard/weekly-release.sh
ALINT="$(standard/install-alint.sh | tail -1)" YQ="$(standard/install-yq.sh | tail -1)" tests/standard/run.sh
# When smoke.yml or tests/smoke/ change; needs docker.
YQ="$(standard/install-yq.sh | tail -1)" tests/smoke/run.sh
# When explore.yml, explore/ or tests/explore/ change; needs k6, node 22, python3 and a Playwright chromium (npm ci --prefix explore).
tests/explore/run.sh
# When lighthouse.yml, lighthouse/ or tests/lighthouse/ change; needs node 22 and Chrome (CHROME_PATH names it; npm ci --prefix lighthouse).
tests/lighthouse/run.sh
```

## Where truth lives

- The standard: [REPO-STANDARD.md](REPO-STANDARD.md). Its machine-held items are `standard/alint.yml`, `standard/check.sh` and A6's cap on majors, `standard/major-cap.sh`, and A9's Dangerous-Workflow finding added by a pull request, `standard/dangerous-workflow.sh`; `standard/health.sh` judges the health items.
- Shared workflows: `.github/workflows/` (`standard`, `health`, `dependabot-auto-merge`, `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `explore`, `lighthouse`, `python-ci`, `harness-sync`).
- Starting points for a repository: [templates/AGENTS.md](templates/AGENTS.md), [templates/VISION.md](templates/VISION.md) and [templates/README.md](templates/README.md).
- Fixtures for the self-test: `tests/standard/fixtures/`, each taken from a real repository.
- The explore drivers: `explore/` holds the random user (Playwright steered by fast-check) and the API fuzz (Schemathesis, pinned by hash), checked out at `explore.yml`'s `standard-ref` as `standard.yml` checks out its scripts. `tests/explore/run.sh` fails a page that throws after a three-step path, expects the shrink to those three steps and a pass without the throw; `.github/workflows/explore-self-test.yml` runs it and calls `explore.yml` on a throwaway stack.
- The Lighthouse driver: `lighthouse/` holds `run.mjs` (three Lighthouse CI runs per page, the median judged against U4's targets and the floors in the caller's `lighthouserc.json`), checked out at `lighthouse.yml`'s `standard-ref`. `tests/lighthouse/run.sh` passes a healthy page, fails the same page with a 3 s main-thread block against its floor and fails a lowered floor; `.github/workflows/lighthouse-self-test.yml` runs it and calls `lighthouse.yml` on the healthy page.
- The smoke self-test: `tests/smoke/run.sh` runs `smoke.yml`'s steps with the failing journey beside it and reads what the upload would take. `.github/workflows/smoke-self-test.yml` runs it in CI when either changes; locally it needs docker.

## Held paths

Their merge waits for the owner's click, because every kept repository's CI runs them:

- `.github/workflows/`
- `standard/`
- `REPO-STANDARD.md`

## Gotchas

- Release procedure: every release gets its own exact tag, and no tag moves. A change that adds a rule or makes one stricter is a minor (`v9.3.0`), and its new items only warn; a release that turns due warnings into failures, or removes a rule's old form, is a major (`v10.0.0`), shipped at most once per 90 days counted from the newest `vN.0.0` tag (`standard/major-cap.sh` holds it, and `publishes: true` in `self-test.yml` applies it here; the next major comes no earlier than Mar 24, 2027). A change to no rule is a patch (`v9.0.1`). Either way, bump the Version in REPO-STANDARD.md and the `standard-ref` default in every workflow that declares that input (`standard.yml`, `health.yml`, `dependabot-auto-merge.yml`, `explore.yml`, `harness-sync.yml`; `tests/standard/run.sh` checks the class) to the exact tag in the same change, then create the tag at the merged commit (`POST /repos/lifekit-hq/.github/git/refs` with `refs/tags/v9.3.0`). Callers pin the exact tag and Dependabot proposes it. A new item warns in the release that adds it (`add_new` in `standard/check.sh`) and fails from the next major, so a rule change never turns a repository red at once; the cap on majors is an exception and fails at once where `publishes: true` is passed, and so is the Dangerous-Workflow check, which fails only a finding the pull request adds. REPO-STANDARD.md's "What counts as what" decides the kind.
- The tag ruleset "Major tags move only forward" refuses any update of a major tag (`v` and one or two digits) that is not a fast-forward, with `force` true or false. The major tags `v1` to `v7` stay for repositories that still pin them; none moves again. To move one back on purpose, an admin sets the ruleset's enforcement to Disabled for that one update, then back to Active. The ruleset lists no bypass actors, because an admin entry lets every admin sign-in through without a prompt.
- Scorecard publishes only from a workflow that keeps its restrictions; the header of `health.yml` lists them, and a change that breaks one turns every caller's run red.
- `alint` reads a repository with `root_only` and a directory path as "missing"; leave `root_only` off for paths like `.infinitary/settings.json`.
- Every workflow that declares a `standard-ref` input (`standard.yml`, `health.yml`, `dependabot-auto-merge.yml`, `explore.yml`, `harness-sync.yml`) checks out this repository at their `standard-ref` input; callers leave it unset so the default, this workflow's own exact tag, applies. The self-test fails when any workflow's default is not the exact tag the Version names.
