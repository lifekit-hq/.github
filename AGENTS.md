# lifekit-hq/.github

## What this is

The repository gold standard and the shared workflows that enforce it, plus the organization's
community-health defaults. Every kept repository calls what is built here. See [VISION.md](VISION.md).

## Commands

```bash
# Check: what CI runs. Needs actionlint, shellcheck and alint (standard/install-alint.sh installs it).
actionlint .github/workflows/*.yml
shellcheck standard/*.sh tests/standard/run.sh
ALINT="$(standard/install-alint.sh | tail -1)" tests/standard/run.sh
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

- A change to a rule in `standard/` fails every repository's next Dependabot pull request until it meets the rule; add the item to the standard's version tag in the same change.
- After merging a standard change, tag a new version and move the major tag (`v2`) to it; callers pin the tag, not `main`.
- `alint` reads a repository with `root_only` and a directory path as "missing"; leave `root_only` off for paths like `.infinitary/settings.json`.
- `standard.yml` checks out this repository at its `standard-ref` input; a caller that bumps the tag without the input runs the new workflow with the old rules.
