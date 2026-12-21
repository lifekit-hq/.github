# lifekit-hq/.github

## What this is

The repository gold standard and the shared workflows that enforce it, plus the organization's
community-health defaults. Every kept repository calls what is built here. See [VISION.md](VISION.md).

## Commands

```bash
# Check: what CI runs. Needs actionlint, shellcheck and alint (standard/install-alint.sh installs it) and yq (standard/install-yq.sh).
actionlint .github/workflows/*.yml
shellcheck standard/*.sh tests/standard/run.sh
ALINT="$(standard/install-alint.sh | tail -1)" YQ="$(standard/install-yq.sh | tail -1)" tests/standard/run.sh
```

## Where truth lives

- The standard: [REPO-STANDARD.md](REPO-STANDARD.md). Its machine-held items are `standard/alint.yml` and `standard/check.sh`.
- Shared workflows: `.github/workflows/` (`standard`, `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `python-ci`).
- Starting points for a repository: [templates/AGENTS.md](templates/AGENTS.md) and [templates/VISION.md](templates/VISION.md).
- Fixtures for the self-test: `tests/standard/fixtures/`, each taken from a real repository.

## Held paths

Their merge waits for the owner's click, because every kept repository's CI runs them:

- `.github/workflows/`
- `standard/`
- `REPO-STANDARD.md`

## Gotchas

- Release procedure: a change to a rule is a new major (`v3`, `v3.0.0`): bump the Version in REPO-STANDARD.md and the `standard-ref` default in `standard.yml` in the same change, so Dependabot proposes the tag and each repository's pull request fails until it meets the item. A change to no rule moves the current major tag to the fixed commit. Never move a major for a rule change: it fails every repository's next pull request at once.
- `alint` reads a repository with `root_only` and a directory path as "missing"; leave `root_only` off for paths like `.infinitary/settings.json`.
- `standard.yml` checks out this repository at its `standard-ref` input; callers leave it unset so the default, this workflow's own major, applies. The self-test fails when the default and the Version differ.
