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
ALINT="$(standard/install-alint.sh | tail -1)" YQ="$(standard/install-yq.sh | tail -1)" tests/standard/run.sh
# When smoke.yml or tests/smoke/ change; needs docker.
YQ="$(standard/install-yq.sh | tail -1)" tests/smoke/run.sh
```

## Where truth lives

- The standard: [REPO-STANDARD.md](REPO-STANDARD.md). Its machine-held items are `standard/alint.yml` and `standard/check.sh`; `standard/health.sh` judges the health items.
- Shared workflows: `.github/workflows/` (`standard`, `health`, `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `python-ci`).
- Starting points for a repository: [templates/AGENTS.md](templates/AGENTS.md), [templates/VISION.md](templates/VISION.md) and [templates/README.md](templates/README.md).
- Fixtures for the self-test: `tests/standard/fixtures/`, each taken from a real repository.
- The smoke self-test: `tests/smoke/run.sh` runs `smoke.yml`'s steps with the failing journey beside it and reads what the upload would take. `.github/workflows/smoke-self-test.yml` runs it in CI when either changes; locally it needs docker.

## Held paths

Their merge waits for the owner's click, because every kept repository's CI runs them:

- `.github/workflows/`
- `standard/`
- `REPO-STANDARD.md`

## Gotchas

- Release procedure: a change to a rule is a new major (`v4`, `v4.0.0`): bump the Version in REPO-STANDARD.md and the `standard-ref` default in `standard.yml` and `health.yml` in the same change, so Dependabot proposes the tag and each repository's pull request fails until it meets the item. A change to no rule moves the current major tag to the fixed commit. Never move a major for a rule change: it fails every repository's next pull request at once.
- Scorecard publishes only from a workflow that keeps its restrictions; the header of `health.yml` lists them, and a change that breaks one turns every caller's run red.
- `alint` reads a repository with `root_only` and a directory path as "missing"; leave `root_only` off for paths like `.infinitary/settings.json`.
- `standard.yml` and `health.yml` check out this repository at their `standard-ref` input; callers leave it unset so the default, this workflow's own major, applies. The self-test fails when the default and the Version differ.
