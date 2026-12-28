# lifekit-hq/.github

Org profile and shared community defaults

This repository holds the repository gold standard, the shared workflows that check it and the
organization's community defaults.

Every kept repository in lifekit-hq and dsdevq meets [REPO-STANDARD.md](REPO-STANDARD.md), version 7.
It points to public standards and states only the choices that are ours. Scope is in [VISION.md](VISION.md).

## Table of Contents

- [Install](#install)
- [Usage](#usage)
- [How the standard propagates](#how-the-standard-propagates)
- [Status](#status)
- [Contributing](#contributing)
- [License](#license)

## Install

A repository calls the shared workflows, pinned to an exact release tag of the standard:

```yaml
jobs:
  standard:
    permissions:
      contents: read
      pull-requests: read
    uses: lifekit-hq/.github/.github/workflows/standard.yml@v9.11.4
  secrets-scan:
    permissions:
      contents: read
    uses: lifekit-hq/.github/.github/workflows/secrets-scan.yml@v9.11.4
    with:
      mode: git
```

Every repository also calls `harness-sync.yml` weekly, which opens the pull request that copies the shared `fix-a-defect` skill at that tag. When Dependabot moves the pin, `dependabot-auto-merge.yml` pushes the copy at the new tag onto Dependabot's pull request, so the two land together.

A public repository also calls `health.yml` on `main` and weekly; the header of
[health.yml](.github/workflows/health.yml) holds that caller.

## Usage

| File | Role |
|---|---|
| [`REPO-STANDARD.md`](REPO-STANDARD.md) | The standard: nine adopted public standards and our own items, each held by a check, a health run, a setting or review |
| [`.github/workflows/standard.yml`](.github/workflows/standard.yml) | Fails a pull request on the machine-held items. Rules and scripts: [`standard/`](standard/) |
| [`.github/workflows/health.yml`](.github/workflows/health.yml) | Fails on `main` and weekly when the community profile is under 100% or the OpenSSF Scorecard score is under the threshold |
| [`.github/workflows/`](.github/workflows/) | The other shared workflows: `secrets-scan`, `release-please`, `weekly-release`, `smoke`, `explore`, `lighthouse`, `python-ci`, `harness-sync` |
| [`templates/`](templates/) | Starting points for a repository's `AGENTS.md`, `VISION.md` and `README.md` |
| [`profile/README.md`](profile/README.md) | The organization's public profile page |

[`CONTRIBUTING.md`](CONTRIBUTING.md), [`CODE_OF_CONDUCT.md`](CODE_OF_CONDUCT.md),
[`SECURITY.md`](SECURITY.md), [`SUPPORT.md`](SUPPORT.md) and the issue and pull request templates are
the defaults every public `lifekit-hq` repository inherits.

The check and its self-test run locally with the commands in [AGENTS.md](AGENTS.md).

## How the standard propagates

1. `REPO-STANDARD.md` here is the single source; it never forks silently.
2. Each kept repository calls `standard.yml` and `secrets-scan.yml`, a public one `health.yml`, one with Dependabot `dependabot-auto-merge.yml`, and every one `harness-sync.yml` weekly (the header of [harness-sync.yml](.github/workflows/harness-sync.yml) holds that caller), and one with a user interface `explore.yml` nightly and `lighthouse.yml` on pull requests, pinned to an exact release tag of the standard (`v9.11.4`).
3. An amendment that adds a rule or makes one stricter is a minor release (`v9.12.0` after this version); a release that turns due warnings into failures is a major (`v10.0.0`), at most one per 90 days. A release that changes no rule is a patch (`v9.11.5` after this version). Every release gets its own exact tag and no tag moves. Dependabot proposes each one in every repository. A new item only warns in the minor release that adds it and fails from the next major, so each amendment re-audits every repository without turning them all red at once.
4. A repository that genuinely differs passes a waiver to the workflow, with a reason. Every run prints every waiver; nothing is skipped silently.

## Status

| Capability | Tier |
|---|---|
| `standard.yml`, `secrets-scan.yml`, `release-please.yml`, `weekly-release.yml`, `smoke.yml` | production |
| `health.yml`, `explore.yml`, `lighthouse.yml` | experimental |

## Contributing

Ask questions in [the issues](https://github.com/lifekit-hq/.github/issues). Pull requests are
accepted; see [CONTRIBUTING.md](CONTRIBUTING.md) and the [code of conduct](CODE_OF_CONDUCT.md).

## License

[MIT](LICENSE) © Denys Sychov
