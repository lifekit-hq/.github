# lifekit-hq/.github

## What this is

The repository gold standard and the shared workflows that enforce it, plus the organization's
community-health defaults. Every kept repository calls what is built here. See [VISION.md](VISION.md).

## Commands

```bash
# Check: what CI runs. Needs actionlint, shellcheck and alint (standard/install-alint.sh installs it) and yq (standard/install-yq.sh).
actionlint .github/workflows/*.yml
shellcheck standard/*.sh tests/standard/*.sh tests/smoke/*.sh
tests/standard/install.sh
tests/standard/dependabot-merge.sh
ALINT="$(standard/install-alint.sh | tail -1)" YQ="$(standard/install-yq.sh | tail -1)" tests/standard/run.sh
# When smoke.yml or tests/smoke/ change; needs docker.
YQ="$(standard/install-yq.sh | tail -1)" tests/smoke/run.sh
```

## Where truth lives

- The standard: [REPO-STANDARD.md](REPO-STANDARD.md). Its machine-held items are `standard/alint.yml` and `standard/check.sh`; `standard/health.sh` judges the health items.
- Shared workflows: `.github/workflows/` (`standard`, `health`, `dependabot-auto-merge`, `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `python-ci`).
- Starting points for a repository: [templates/AGENTS.md](templates/AGENTS.md), [templates/VISION.md](templates/VISION.md) and [templates/README.md](templates/README.md).
- Fixtures for the self-test: `tests/standard/fixtures/`, each taken from a real repository.
- The smoke self-test: `tests/smoke/run.sh` runs `smoke.yml`'s steps with the failing journey beside it and reads what the upload would take. `.github/workflows/smoke-self-test.yml` runs it in CI when either changes; locally it needs docker.

## Held paths

Their merge waits for the owner's click, because every kept repository's CI runs them:

- `.github/workflows/`
- `standard/`
- `REPO-STANDARD.md`

## Gotchas

- Release procedure: a change to a rule is a new major (`v7`, `v7.0.0`): bump the Version in REPO-STANDARD.md and the `standard-ref` default in `standard.yml`, `health.yml` and `dependabot-auto-merge.yml` in the same change, so Dependabot proposes the tag and each repository's pull request fails until it meets the item. A change to no rule moves the current major tag forward to the fixed commit: read the tag first, then update it through the API (`PATCH /repos/lifekit-hq/.github/git/refs/tags/v7` with `"force": false`). Never move a major for a rule change: it fails every repository's next pull request at once.
- The tag ruleset "Major tags move only forward" refuses any update of a major tag (`v` and one or two digits) that is not a fast-forward, with `force` true or false. `force: false` alone does not guard a tag: GitHub checks fast-forwards only for branches. The ruleset lists no bypass actors, because an admin entry lets every admin sign-in through without a prompt; to move a major back on purpose, an admin sets the ruleset's enforcement to Disabled for that one update, then back to Active.
- Scorecard publishes only from a workflow that keeps its restrictions; the header of `health.yml` lists them, and a change that breaks one turns every caller's run red.
- `alint` reads a repository with `root_only` and a directory path as "missing"; leave `root_only` off for paths like `.infinitary/settings.json`.
- `standard.yml`, `health.yml` and `dependabot-auto-merge.yml` check out this repository at their `standard-ref` input; callers leave it unset so the default, this workflow's own major, applies. The self-test fails when any workflow's default and the Version differ.
