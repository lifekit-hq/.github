# lifekit-hq/.github

Org-level defaults and standards for every `lifekit-hq` repository.

| File | Role |
|---|---|
| [`REPO-STANDARD.md`](REPO-STANDARD.md) | **The repo gold standard**, version 3: 34 items, each held by a check, a setting or review. Section 9 (UI and UX) holds the user-interface repositories. |
| [`.github/workflows/standard.yml`](.github/workflows/standard.yml) | The shared check that fails a pull request on the machine-held items. Rules and scripts: [`standard/`](standard/) |
| [`.github/workflows/`](.github/workflows/) | The other shared workflows: `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `python-ci` |
| [`templates/`](templates/) | Starting points for a repository's `AGENTS.md` and `VISION.md` |
| [`profile/README.md`](profile/README.md) | The organization's public profile page |
| [`CONTRIBUTING.md`](CONTRIBUTING.md) | Default contribution ground rules (a repo's own copy wins) |
| [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md) · [`SECURITY.md`](SECURITY.md) · [`SUPPORT.md`](SUPPORT.md) | Default community health files inherited by all public repos |

## How the standard propagates

1. `REPO-STANDARD.md` here is the single source; it never forks silently.
2. Each kept repository calls `standard.yml` and `secrets-scan.yml` from here, pinned to the standard's version tag (`v3`). The check fails its pull requests on the machine-held items.
3. An amendment that changes a rule is a new major tag (`v4`). Dependabot proposes it in every repository, and that pull request fails until the repository meets the new items, so each amendment re-audits every repository by itself. A fix that changes no rule moves the current major tag.
4. A repository that genuinely differs passes a waiver to `standard.yml`, with a reason. The check prints every waiver on every run; it never skips an item silently.
