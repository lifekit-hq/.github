#!/usr/bin/env bash
# Self-test for standard/check.sh and standard/health.sh against fixtures taken from real
# repositories.
#
#   ALINT=<alint binary> YQ=<mikefarah yq binary> tests/standard/run.sh
#
# fixtures/pass is built from lifekit-common's release callers, lifekit-stack's CI callers and
# secret scan, and finance-sentry's Dependabot file, deploy workflow header, AGENTS.md headings
# and glossary. fixtures/fail-finance-sentry is finance-sentry's own files from before the
# standard, unchanged except that its README is cut to the first 12 lines. The passing README is
# finance-sentry's text in the Standard Readme layout. fixtures/health holds GitHub's community
# profile readings and Scorecard 5.7.0 results of kept repositories, taken on 2026-12-21, and
# the two answers of GitHub's security-policy query. Each case below copies the passing fixture, breaks exactly one item the
# way a real repository breaks it, and expects exactly that item (and no other) to fail.
# shellcheck disable=SC2016  # the mutation snippets are single-quoted on purpose: they expand inside the copy
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
check="$here/../../standard/check.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
fails=0

# run <name> <repo-dir> <expected failing items, sorted and space-separated> [env assignments...]
run() {
  local name=$1 dir=$2 expected=$3
  shift 3
  local out got
  out=$(env "$@" "$check" "$dir" 2>&1) && status=0 || status=$?
  got=$( (grep -o '^::error [^:]*title=[A-Z0-9a-z ]*' <<<"$out" || true) | sed 's/.*title=//' | sort -u | tr '\n' ' ' | sed 's/ $//')
  if [[ "$got" == "$expected" ]] && { [[ -z "$expected" && $status -eq 0 ]] || [[ -n "$expected" && $status -ne 0 ]]; }; then
    echo "ok   $name${expected:+ -> $expected}"
  else
    echo "FAIL $name: expected '${expected:-none}', got '${got:-none}' (exit $status)"
    printf '%s\n' "${out//$'\n'/$'\n'     | }" | sed '1s/^/     | /'
    fails=$((fails + 1))
  fi
  LAST_OUT=$out
}

# mutate <name> <expected> <shell snippet run inside the copy> [env...]
mutate() {
  local name=$1 expected=$2 snippet=$3
  shift 3
  local copy="$work/$name"
  rm -rf "$copy"
  cp -r "$here/fixtures/pass" "$copy"
  (cd "$copy" && eval "$snippet")
  run "$name" "$copy" "$expected" "$@"
}

# warns <name> <item> <shell snippet run inside the copy> [env...]: passes, and names <item> as a new warning
warns() {
  local name=$1 item=$2 snippet=$3
  shift 3
  mutate "$name" "" "$snippet" "$@"
  if grep -qF "::warning file=" <<<"$LAST_OUT" && grep -qF "title=$item (new)::" <<<"$LAST_OUT"; then
    echo "ok   $name warns $item (new)"
  else
    echo "FAIL $name: no $item (new) warning"
    printf '     | %s\n' "${LAST_OUT//$'\n'/$'\n'     | }"
    fails=$((fails + 1))
  fi
}

run pass "$here/fixtures/pass" ""
run fail-finance-sentry-before-the-standard "$here/fixtures/fail-finance-sentry" "A2 C2 F3 F4 G3 G4 G6 S2 T1"

# A2: Standard Readme's required sections, in order, License last (REPO-STANDARD.md section 1).
mutate A2-no-license-section A2 "sed -i '/^## License/,$ d' README.md"
mutate A2-license-not-last A2 'printf "\n## Thanks\n\nEveryone.\n" >> README.md'
mutate A2-usage-before-install A2 "sed -i 's/^## Install/## @@/; s/^## Usage/## Install/; s/^## @@/## Usage/' README.md"
mutate A2-filled-template-passes "" 'cp "$here/../../templates/README.md" README.md'

# G3: a public repository also calls health.yml, on push and on a schedule; a private one does not.
mutate G3-public-with-health-passes "" 'true' PUBLIC=true ALERTS=true
mutate G3-public-without-health G3 'rm .github/workflows/repo-health.yml' PUBLIC=true ALERTS=true
mutate G3-public-health-not-scheduled G3 "sed -i '/schedule:/,+1d' .github/workflows/repo-health.yml" PUBLIC=true ALERTS=true
mutate G3-private-without-health-passes "" 'rm .github/workflows/repo-health.yml' PUBLIC=false

mutate F1-extra-root-markdown F1 'echo "# notes" > DESIGN.md'
# U3: a user-interface repository keeps PRODUCT.md and DESIGN.md at its root; F1 allows exactly those two, and only with ui: true.
mutate U3-ui-design-context-passes "" 'printf "# Product\n" > PRODUCT.md; printf "# Design\n" > DESIGN.md' UI=true
mutate U3-ui-missing-design-fails U3 'printf "# Product\n" > PRODUCT.md' UI=true
mutate U3-ui-extra-root-markdown-fails F1 'printf "# Product\n" > PRODUCT.md; printf "# Design\n" > DESIGN.md; echo "# notes" > NOTES.md' UI=true
mutate U3-no-ui-design-context-fails F1 'printf "# Product\n" > PRODUCT.md; printf "# Design\n" > DESIGN.md'
mutate F4-missing-vision F4 "rm VISION.md; sed -i 's/ See \[VISION.md\](VISION.md)\.//' AGENTS.md"
mutate F2-claude-md-is-prose F2 'printf "# Claude\nSee AGENTS.md\n" > CLAUDE.md'
mutate F3-agents-over-199-lines F3 'for i in $(seq 1 200); do echo "- filler $i" >> AGENTS.md; done'
mutate F3-agents-section-order F3 "python3 - <<'P'
s=open('AGENTS.md').read()
s=s.replace('## Commands','## @@').replace('## Where truth lives','## Commands').replace('## @@','## Where truth lives')
open('AGENTS.md','w').write(s)
P"
mutate F3-agents-dead-link F3 'echo "See [the plan](docs/plan.md)." >> AGENTS.md'
mutate F4-vision-without-resists F4 "sed -i '/^## Resists/,/^## Success/{/^## Success/!d}' VISION.md"
mutate F5-empty-glossary F5 'echo "# Glossary" > CONTEXT.md'
mutate P3-missing-settings P3 'rm .infinitary/settings.json'
mutate P3-unknown-rigor P3 "sed -i 's/reviewed/strict/' .infinitary/settings.json"
mutate C2-no-weekly-release C2 'rm .github/workflows/weekly-release.yml'
mutate G3-main-ref G3 "sed -i 's#secrets-scan.yml@v2#secrets-scan.yml@main#' .github/workflows/ci.yml"
mutate G3-no-secrets-scan G3 "python3 - <<'P'
s=open('.github/workflows/ci.yml').read()
a=s.index('  gitleaks-full:'); b=s.index('  check:')
open('.github/workflows/ci.yml','w').write(s[:a]+s[b:])
P"
mutate G4-no-cooldown G4 "sed -i '/cooldown:/,+1d' .github/dependabot.yml"
mutate G4-ecosystem-without-group G4 "python3 - <<'P'
s=open('.github/dependabot.yml').read()
open('.github/dependabot.yml','w').write(s[:s.rindex('    groups:')])
P"
# G4: a Dependabot title such as "Bump x from 1 to 2" fails A5, so each ecosystem prefixes it (v7).
mutate G4-ecosystem-without-title-prefix G4 "python3 - <<'P'
s=open('.github/dependabot.yml').read()
i=s.rindex('    commit-message:')
open('.github/dependabot.yml','w').write(s[:i]+s[s.index('    schedule:',i):])
P"
mutate G4-title-prefix-not-a-commit-type G4 "sed -i '0,/prefix: \"chore(deps)\"/s//prefix: \"Bump\"/' .github/dependabot.yml"
mutate G4-title-prefix-with-scope-passes "" "sed -i 's/prefix: \"chore(deps)\"/prefix: \"build(deps-dev)\"/' .github/dependabot.yml"
mutate G4-short-cooldown G4 "sed -i '0,/default-days: 7/s//default-days: 3/' .github/dependabot.yml"
# G4's Dependabot presence and frozen installs: version 4 leaves them to Scorecard in a public
# repository (A9), and keeps them for a private one, which never runs Scorecard.
mutate G4-public-no-dependabot-passes "" 'rm .github/dependabot.yml' PUBLIC=true ALERTS=true
mutate G4-public-unfrozen-install-passes "" "sed -i 's/npm ci/npm install/' .github/workflows/ci.yml" PUBLIC=true ALERTS=true
# G4: a public repository has Dependabot alerts on (v6); GitHub's reading arrives as ALERTS.
mutate G4-public-alerts-off G4 'true' PUBLIC=true ALERTS=false
mutate G4-public-alerts-unread G4 'true' PUBLIC=true
# G4 (version 9.11): a private repository's alerts are checked too, as a new item that warns first.
warns G4-private-alerts-off-warns G4 'true' PUBLIC=false ALERTS=false
warns G4-private-alerts-unread-warns G4 'true' PUBLIC=false
mutate G4-private-alerts-on-passes "" 'true' PUBLIC=false ALERTS=true
mutate G4-private-no-dependabot G4 'rm .github/dependabot.yml' PUBLIC=false
mutate G4-private-no-github-actions-ecosystem G4 "sed -i 's/package-ecosystem: github-actions/package-ecosystem: npm/' .github/dependabot.yml" PUBLIC=false
# G4: Dependabot's docker updaters read Docker Hub only, so a docker or docker-compose entry
# that tracks another registry's image must ignore it (LIS-220, lifekit-stack's ghcr.io image).
# The ignore names the image as dependabot-core 0.409.0's parser and ignore matcher read it:
# without the registry host, case aside, with * as the only wildcard. One that keeps the host
# matches nothing in Dependabot, so it fails.
g4_docker_images='mkdir -p docker; printf "FROM node:22\nFROM ghcr.io/lifekit-hq/base:1.2 AS base\n" > docker/Dockerfile'
mutate G4-docker-hub-image-passes "" 'mkdir -p docker; printf "FROM node:22-slim\nFROM --platform=linux/amd64 library/alpine:3\n" > docker/Dockerfile'
mutate G4-docker-io-image-is-docker-hub-passes "" 'mkdir -p docker; printf "FROM docker.io/library/redis:7.4.12-alpine3.22\n" > docker/Dockerfile'
mutate G4-docker-non-hub-image-unignored G4 "$g4_docker_images"
if grep -qF 'add ignore: - dependency-name: "lifekit-hq/base"' <<<"$LAST_OUT"; then
  echo "ok   G4 suggests the image's name without its registry host"
else
  echo "FAIL G4 did not suggest dependency-name \"lifekit-hq/base\""; fails=$((fails + 1))
fi
mutate G4-docker-non-hub-image-ignored-passes "" "$g4_docker_images; printf '    ignore:\n      - dependency-name: \"lifekit-hq/base\"\n' >> .github/dependabot.yml"
mutate G4-docker-ignore-with-registry-host G4 "$g4_docker_images; printf '    ignore:\n      - dependency-name: \"ghcr.io/lifekit-hq/base\"\n' >> .github/dependabot.yml"
mutate G4-docker-glob-ignore-passes "" "$g4_docker_images; printf '    ignore:\n      - dependency-name: \"lifekit-hq/*\"\n' >> .github/dependabot.yml"
mutate G4-docker-ignore-in-other-case-passes "" "$g4_docker_images; printf '    ignore:\n      - dependency-name: \"LifeKit-HQ/Base\"\n' >> .github/dependabot.yml"
mutate G4-docker-variable-image-passes "" 'mkdir -p docker; printf "ARG BASE=ghcr.io/x/y\nFROM \${BASE}\n" > docker/Dockerfile'
mutate G4-docker-image-outside-entry-directory-passes "" 'mkdir -p other; printf "FROM mcr.microsoft.com/dotnet/sdk:9.0\n" > other/Dockerfile'
mutate G4-compose-non-hub-image-unignored G4 "printf '\n  - package-ecosystem: docker-compose\n    directory: /\n    commit-message:\n      prefix: chore(deps)\n    cooldown:\n      default-days: 7\n    schedule:\n      interval: weekly\n    groups:\n      compose-minor-and-patch:\n        update-types: [minor, patch]\n' >> .github/dependabot.yml; printf 'services:\n  app:\n    image: \"ghcr.io/lifekit-hq/app:1\"\n  db:\n    image: postgres:17\n' > compose.yml"
mutate G4-compose-non-hub-image-ignored-passes "" "printf '\n  - package-ecosystem: docker-compose\n    directory: /\n    commit-message:\n      prefix: chore(deps)\n    cooldown:\n      default-days: 7\n    schedule:\n      interval: weekly\n    groups:\n      compose-minor-and-patch:\n        update-types: [minor, patch]\n    ignore:\n      - dependency-name: lifekit-hq/app\n' >> .github/dependabot.yml; printf 'services:\n  app:\n    image: ghcr.io/lifekit-hq/app:1\n' > compose.yml"
# G4: which images Dependabot tracks, as dependabot-core 0.409.0's parsers read them. The
# docker-compose parser reads an image that opens with ${VAR:-default} as its default. Elsewhere a
# variable ends what is read, and an image tracks only with a tag or digest before that point.
g4_compose_entry="printf '\n  - package-ecosystem: docker-compose\n    directory: /\n    commit-message:\n      prefix: chore(deps)\n    cooldown:\n      default-days: 7\n    schedule:\n      interval: weekly\n    groups:\n      compose-minor-and-patch:\n        update-types: [minor, patch]\n' >> .github/dependabot.yml"
mutate G4-compose-variable-default-unignored G4 "$g4_compose_entry; printf 'services:\n  app:\n    image: \"\${APP_IMAGE:-ghcr.io/lifekit-hq/app:1.0}\"\n' > compose.yml"
if grep -qF 'tracks ghcr.io/lifekit-hq/app:1.0, the default of ${APP_IMAGE}, which is outside Docker Hub; add ignore: - dependency-name: "lifekit-hq/app"' <<<"$LAST_OUT"; then
  echo "ok   G4 names the variable whose default it read and suggests lifekit-hq/app"
else
  echo "FAIL G4 did not name \${APP_IMAGE} and suggest dependency-name \"lifekit-hq/app\""; fails=$((fails + 1))
fi
mutate G4-compose-variable-default-ignored-passes "" "$g4_compose_entry; printf '    ignore:\n      - dependency-name: lifekit-hq/app\n' >> .github/dependabot.yml; printf 'services:\n  app:\n    image: \${APP_IMAGE:-ghcr.io/lifekit-hq/app:1.0}\n' > compose.yml"
mutate G4-compose-variable-docker-hub-default-passes "" "$g4_compose_entry; printf 'services:\n  db:\n    image: \${DB_IMAGE:-postgres:17}\n' > compose.yml"
mutate G4-compose-variables-dependabot-cannot-read-pass "" "$g4_compose_entry; printf 'services:\n  a:\n    image: \${APP_IMAGE}\n  b:\n    image: \${APP_IMAGE:?set it}\n  c:\n    image: \${APP_IMAGE-ghcr.io/lifekit-hq/app:1.0}\n  d:\n    image: ghcr.io/lifekit-hq/app:\${TAG:-1.0}\n  e:\n    image: \${REGISTRY:-ghcr.io}/lifekit-hq/app:1.0\n  f:\n    image: \${A:-\${B:-ghcr.io/lifekit-hq/app:1.0}}\n' > compose.yml"
mutate G4-compose-tag-before-variable-unignored G4 "$g4_compose_entry; printf 'services:\n  app:\n    image: ghcr.io/lifekit-hq/app:1.0-\${SUFFIX}\n' > compose.yml"
mutate G4-docker-tag-before-variable-unignored G4 'mkdir -p docker; printf "FROM ghcr.io/lifekit-hq/base:1.2-\${SUFFIX}\n" > docker/Dockerfile'
mutate G4-untagged-non-hub-images-pass "" "$g4_compose_entry; printf 'services:\n  app:\n    image: ghcr.io/lifekit-hq/app\n  tool:\n    image: ghcr.io/lifekit-hq/tool@sha256:abc123\n' > compose.yml; mkdir -p docker; printf 'FROM ghcr.io/lifekit-hq/base\n' > docker/Dockerfile"
mutate G4-unfrozen-npm G4 "sed -i 's/npm ci/npm install/' .github/workflows/ci.yml"
mutate G4-unfrozen-dockerfile-restore G4 "mkdir docker; printf 'FROM sdk\nRUN dotnet restore App.sln\n' > docker/Dockerfile; git init -q; git add -A"
mutate G4-flag-order-throwaway-install-passes "" "echo '      - run: npm install --no-audit --no-save x' >> .github/workflows/ci.yml"
mutate G4-throwaway-npm-install-passes "" "echo '      - run: npm i --no-save --no-audit @playwright/test@1.62.1' >> .github/workflows/ci.yml"
mutate G4-unlocked-dotnet-restore G4 "sed -i 's/ --locked-mode//' .github/workflows/ci.yml"
# Version 8: an exact release tag is the pin; the major tag warns through version 9 and fails from version 10.
# Intent: a new item warns for one release before it fails (SCR-412 fix 2). The passing fixture pins majors.
run G3-major-tag-pin-warns-and-passes "$here/fixtures/pass" ""
if grep -q '^::warning file=.github/workflows/ci.yml,title=G3 (new)::.*major tag' <<<"$LAST_OUT"; then
  echo "ok   G3 major-tag pin prints its warning"
else
  echo "FAIL G3 major-tag pin printed no warning"; fails=$((fails + 1))
fi
mutate G3-exact-tag-pin-passes "" "sed -i 's#standard.yml@v2#standard.yml@v2.0.0#' .github/workflows/ci.yml"
mutate G3-branch-ref-with-exact-tag G3 "sed -i 's#standard.yml@v2#standard.yml@v2.0.0#; s#secrets-scan.yml@v2#secrets-scan.yml@main#' .github/workflows/ci.yml"
mutate P3-held-once-vision-is "" "rm VISION.md .infinitary/settings.json; sed -i 's/ See \\[VISION.md\\](VISION.md)\\.//' AGENTS.md" WAIVERS="F4: adopting step by step"
mutate G6-no-concurrency G6 "python3 - <<'P'
s=open('.github/workflows/ci.yml').read()
a=s.index('concurrency:'); b=s.index('jobs:')
open('.github/workflows/ci.yml','w').write(s[:a]+s[b:])
P"
# G6 reads the trigger names alone. lifekit-common's reusable screen-baselines.yml is only
# workflow_call, and its input descriptions say "push" and "pull request".
mutate G6-push-in-an-input-description-passes "" 'cp "$here/fixtures/screen-baselines.yml" .github/workflows/'
mutate G6-scalar-trigger G6 'printf "on: push\njobs: {}\n" > .github/workflows/extra.yml'
mutate G6-list-trigger G6 'printf "on: [workflow_dispatch, pull_request_target]\njobs: {}\n" > .github/workflows/extra.yml'
mutate G6-flow-map-trigger G6 'printf "\"on\": {pull_request: {}}\njobs: {}\n" > .github/workflows/extra.yml'
mutate G6-unreadable-workflow G6 'printf "on: [push\n" > .github/workflows/extra.yml'
mutate K3-1001-line-file K3 'for i in $(seq 1 1001); do echo "const a$i = $i;"; done > big.ts'
mutate S2-deploy-without-smoke S2 "python3 - <<'P'
s=open('.github/workflows/deploy.yml').read()
open('.github/workflows/deploy.yml','w').write(s[:s.index('  smoke:')])
P"
mutate T1-copied-secret-scan T1 'echo "      - run: curl -sSfL https://github.com/gitleaks/gitleaks/releases/download/v8.21.2/gitleaks.tgz" >> .github/workflows/ci.yml'

# S5 (version 9.6): a production compose file names the tracker's DSN and release variables and a
# manifest names Sentry's SDK. A new item warns, so a gap exits 0 with a warning that names it.
s5_compose='printf "services:\n  api:\n    environment:\n      SENTRY_DSN: \${SENTRY_DSN}\n      SENTRY_RELEASE: \${GIT_SHA}\n" > docker-compose.prod.yml'
s5_warns() { # s5_warns <name> <snippet> <text the warning holds>
  mutate "$1" "" "$2"
  if grep -q "^::warning file=[^,]*,title=S5 (new)::.*$3" <<<"$LAST_OUT"; then echo "ok   $1 warns"; else echo "FAIL $1 printed no S5 warning holding '$3'"; fails=$((fails + 1)); fi
}
mutate S5-dsn-release-and-npm-sdk-pass "" "$s5_compose; printf '{\"dependencies\":{\"@sentry/node\":\"9.1.0\"}}' > package.json"
mutate S5-python-sdk-passes "" "$s5_compose; printf '[project]\ndependencies = [\"sentry-sdk[fastapi]>=2\"]\n' > pyproject.toml"
mutate S5-nuget-sdk-passes "" "$s5_compose; printf '<Project><ItemGroup><PackageReference Include=\"Sentry.AspNetCore\" Version=\"5.0.0\" /></ItemGroup></Project>' > App.csproj"
mutate S5-no-production-compose-passes "" 'printf "services: {}\n" > docker-compose.yml'
s5_warns S5-compose-without-dsn 'printf "services:\n  api:\n    image: x\n    environment:\n      SENTRY_RELEASE: a\n" > compose.prod.yml; printf "{\"dependencies\":{\"@sentry/node\":\"9\"}}" > package.json' "does not name SENTRY_DSN"
s5_warns S5-compose-without-release 'printf "services:\n  api:\n    environment:\n      SENTRY_DSN: x\n" > compose.prod.yml; printf "{\"dependencies\":{\"@sentry/node\":\"9\"}}" > package.json' "does not name SENTRY_RELEASE"
s5_warns S5-compose-without-sdk "$s5_compose; printf '{\"dependencies\":{\"express\":\"5\"}}' > package.json" "no manifest names Sentry's SDK"
mutate S5-waiver-holds-and-is-not-stale "" 'printf "services: {}\n" > compose.prod.yml' WAIVERS="S5: a batch job that has no errors to report"
if grep -q 'S5 waived' <<<"$LAST_OUT" && ! grep -q 'Stale waiver' <<<"$LAST_OUT" && ! grep -q 'title=S5' <<<"$LAST_OUT"; then echo "ok   S5 waiver prints and is not stale"; else echo "FAIL S5 waiver"; fails=$((fails + 1)); fi

# K3 exceptions: a listed file passes at its listed length and fails once it grows.
mutate K3-listed-exception-holds "" 'for i in $(seq 1 1100); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1100"
mutate K3-listed-exception-grew K3 'for i in $(seq 1 1101); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1100"
mutate K3-listed-exception-stale-cap K3 'for i in $(seq 1 1100); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1200"
mutate K3-listed-exception-file-under-limit K3 'for i in $(seq 1 900); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1100"
mutate K3-listed-exception-file-gone K3 'true' K3_EXCEPTIONS="gone.ts=1100"

# G10 (version 9.8): a repository with a user interface calls the shared explore.yml from a scheduled
# workflow. A new item warns, so a missing call exits 0 with a warning that names it. Intent: the
# overnight-run part of LIHG-88's plan (a warning item for ui: true repositories that call it nightly).
g10_caller='printf "name: Explore\non:\n  schedule:\n    - cron: \"0 2 * * *\"\n      timezone: Europe/Dublin\npermissions: {}\njobs:\n  explore:\n    permissions:\n      contents: read\n    uses: lifekit-hq/.github/.github/workflows/explore.yml@v9.11.5\n    with:\n      compose-file: compose.yml\n" > .github/workflows/explore.yml'
g10_ui='printf "# Product\n" > PRODUCT.md; printf "# Design\n" > DESIGN.md'
mutate G10-ui-with-nightly-explore-passes "" "$g10_ui; $g10_caller" UI=true
mutate G10-ui-without-explore-warns "" "$g10_ui" UI=true
if grep -q '^::warning file=[^,]*,title=G10 (new)::.*explore.yml' <<<"$LAST_OUT"; then echo "ok   G10 missing call warns"; else echo "FAIL G10 missing call printed no warning"; fails=$((fails + 1)); fi
mutate G10-ui-explore-not-scheduled-warns "" "$g10_ui; $g10_caller; sed -i '/schedule:/,+2d; s/^on:/on:\n  workflow_dispatch:/' .github/workflows/explore.yml" UI=true
if grep -q '^::warning file=[^,]*,title=G10 (new)::' <<<"$LAST_OUT"; then echo "ok   G10 unscheduled call warns"; else echo "FAIL G10 unscheduled call printed no warning"; fails=$((fails + 1)); fi
mutate G10-no-ui-needs-no-explore-passes "" "true"
if ! grep -q 'G10' <<<"$LAST_OUT"; then echo "ok   G10 is silent without a user interface"; else echo "FAIL G10 spoke without ui: true"; fails=$((fails + 1)); fi

# U4 (version 9.9): a repository with a user interface calls the shared lighthouse.yml from a workflow
# triggered by pull_request. It warns until the next major. Intent: the page-api-numbers part of
# LIHG-88's plan (page scores on a pull request, warning first).
u4_caller='printf "name: Lighthouse\non:\n  pull_request:\n    paths: [frontend/**]\nconcurrency:\n  group: lh\npermissions: {}\njobs:\n  lighthouse:\n    permissions:\n      contents: read\n    uses: lifekit-hq/.github/.github/workflows/lighthouse.yml@v9.11.5\n    with:\n      serve: npm start\n" > .github/workflows/lighthouse.yml'
u4_warns() { # u4_warns <name> <setup> <expected warning, or empty for none>
  mutate "$1" "" "$g10_ui; $2" UI=true
  if [[ -n "$3" ]]; then
    if grep -q "^::warning file=[^,]*,title=U4 (new)::.*$3" <<<"$LAST_OUT"; then echo "ok   $1 warns"; else echo "FAIL $1 printed no U4 warning"; fails=$((fails + 1)); fi
  elif ! grep -q 'title=U4' <<<"$LAST_OUT"; then echo "ok   $1 is silent"; else echo "FAIL $1 spoke"; fails=$((fails + 1)); fi
}
u4_warns U4-ui-with-lighthouse-on-pull-requests-passes "$u4_caller" ""
u4_warns U4-ui-without-lighthouse-warns "true" "lighthouse.yml"
u4_warns U4-ui-lighthouse-not-on-pull-requests-warns "$u4_caller; sed -i 's/pull_request:/schedule:/; s/    paths: \[frontend\/\*\*\]/    - cron: \"0 2 * * *\"/' .github/workflows/lighthouse.yml" "lighthouse.yml"
mutate U4-no-ui-needs-no-lighthouse-passes "" "true"
if ! grep -q 'U4' <<<"$LAST_OUT"; then echo "ok   U4 is silent without a user interface"; else echo "FAIL U4 spoke without ui: true"; fails=$((fails + 1)); fi

# T1's known copy of lighthouse.yml: finance-sentry's frontend/scripts/measure-lcp.mjs warns until the next major.
mutate T1-measure-lcp-script-warns "" 'mkdir -p frontend/scripts; printf "// cold /login LCP gate\n" > frontend/scripts/measure-lcp.mjs'
if grep -q '^::warning file=frontend/scripts/measure-lcp.mjs,title=T1 (new)::' <<<"$LAST_OUT"; then echo "ok   T1 warns on measure-lcp.mjs"; else echo "FAIL T1 printed no warning for measure-lcp.mjs"; fails=$((fails + 1)); fi

# Waivers: one with a reason turns a failure into a printed line; one without fails; one for an item that passes warns.
mutate waiver-with-reason-passes-and-prints "" "rm VISION.md; sed -i 's/ See \[VISION.md\](VISION.md)\.//' AGENTS.md" WAIVERS="F4: vision lands with the adoption change"
case "$LAST_OUT" in
  *"F4 waived: vision lands with the adoption change"*) echo "ok   waiver-prints-its-reason" ;;
  *) echo "FAIL waiver-prints-its-reason"; fails=$((fails + 1)) ;;
esac
refused() { # refused <name> <waivers>: the run stops on the waiver itself
  local out
  out=$(WAIVERS="$2" "$check" "$here/fixtures/pass" 2>&1) && status=0 || status=$?
  if (( status != 0 )) && grep -q 'Bad waiver' <<<"$out"; then echo "ok   $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi
}
refused waiver-without-reason-is-refused "F1:"
refused waiver-for-unknown-item-is-refused "Z9: because"
refused waiver-for-retired-item-is-refused "D1: because"
# A-ids are waivable, and a version 3 caller's C1 waiver reads as A5. check.sh judges only A2 of
# them, so the others never read as stale.
mutate A2-waiver-holds "" "sed -i '/^## License/,$ d' README.md" WAIVERS="A2: a documentation repository"
mutate C1-waiver-reads-as-A5 "" 'true' WAIVERS=$'C1: titles are generated\nA9: judged by health.yml'
if grep -q '^A5 waived: titles are generated' <<<"$LAST_OUT" && ! grep -q 'Stale waiver' <<<"$LAST_OUT"; then
  echo "ok   C1-prints-as-A5-and-is-not-stale"
else
  echo "FAIL C1-prints-as-A5-and-is-not-stale"; fails=$((fails + 1))
fi
mutate waiver-for-passing-item-warns "" 'true' WAIVERS="F1: not needed"
if grep -q 'Stale waiver' <<<"$LAST_OUT"; then echo "ok   stale-waiver-warns"; else echo "FAIL stale-waiver-warns"; fails=$((fails + 1)); fi

# health.sh: A1 and A9 over real readings.
health="$here/../../standard/health.sh"
readings="$here/fixtures/health"

# verdict <name> <exit status> <text the output holds> <health.sh arguments...>
verdict() {
  local name=$1 want=$2 text=$3 out status
  shift 3
  out=$("$health" "$@" 2>&1) && status=0 || status=$?
  if (( status == want )) && grep -qF -- "$text" <<<"$out"; then
    echo "ok   $name"
  else
    echo "FAIL $name: expected exit $want holding '$text', got exit $status"
    printf '     | %s\n' "${out//$'\n'/$'\n'     | }"
    fails=$((fails + 1))
  fi
}

on="$readings/security-policy-on.json"
off="$readings/security-policy-off.json"
verdict A1-full-profile-passes 0 "health: A1 passed" community "$readings/profile-lifekit-common.json" "$on"
verdict A1-no-security-policy-fails 1 "community profile at 100%; missing: a security policy (SECURITY.md)" \
  community "$readings/profile-lifekit-common.json" "$off"
verdict A1-content-reports-off-names-the-value-that-ticks-it 1 'community profile at 87%; missing: the setting "Repository admins accept content reports" (Settings > Moderation options > Reported content set to "Prior contributors and collaborators", not "All users")' \
  community "$readings/profile-finance-sentry.json" "$on"
verdict A1-bare-repository-names-each-item 1 "missing: a LICENSE; a code of conduct; a CONTRIBUTING file; a pull request template; issue templates; a security policy (SECURITY.md)" \
  community "$readings/profile-basket.json" "$off"
WAIVERS="A1: adopting step by step" verdict A1-waiver-holds-and-prints 0 "waived A1:" community "$readings/profile-basket.json" "$off"

verdict A9-under-threshold-fails 1 "Scorecard score 5.8 is under the threshold 6.0" score "$readings/scorecard-dot-github.json" 6.0
verdict A9-at-threshold-passes 0 "health: A9 passed" score "$readings/scorecard-dot-github.json" 5.8
verdict A9-prints-every-check 1 "0	License: license file not detected" score "$readings/scorecard-basket.json" 6.0
noscore="$work/no-score.json"
jq 'del(.score)' "$readings/scorecard-basket.json" >"$noscore"
verdict A9-results-without-score-fail 1 "hold no score" score "$noscore" 6.0
verdict A9-missing-results-fail 1 "hold no score" score "$work/absent.json" 6.0
verdict A9-threshold-must-be-a-number 1 "is not a number from 0 to 10" score "$readings/scorecard-dot-github.json" six

# R3's CodeQL rule (version 9.5): finance-sentry's main carries FIS-99's rule; lifekit-common's
# main, read before the rule was set there, does not. A new item warns, so a missing rule exits 0.
verdict R3-rule-on-main-passes 0 "health: R3 passed" codeql "$readings/rules-finance-sentry.json"
verdict R3-rule-missing-warns 0 "::warning title=R3 (new)::R3: main has no CodeQL code scanning rule" codeql "$readings/rules-lifekit-common.json"
weaker="$work/rules-weaker-threshold.json"
jq '(.[].parameters.code_scanning_tools[].alerts_threshold) = "warnings"' "$readings/rules-finance-sentry.json" >"$weaker"
verdict R3-alerts-threshold-below-errors-warns 0 "::warning title=R3 (new)::R3: main has no CodeQL code scanning rule" codeql "$weaker"
WAIVERS="R3: the rule is set by a later release" verdict R3-waiver-holds-and-prints 0 "R3 waived:" codeql "$readings/rules-lifekit-common.json"
WAIVERS="A9: advisories wait on upstream" verdict A9-waiver-holds-and-prints 0 "waived A9:" score "$readings/scorecard-basket.json" 6.0

# Each shared workflow's standard-ref default is its own major, bumped with each new major (AGENTS.md).
version=$(sed -n 's/^Version \([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)\. .*/\1/p' "$here/../../REPO-STANDARD.md" | head -1)
# Every workflow that declares the input is checked, so a new one cannot miss a bump.
for path in "$here"/../../.github/workflows/*.yml; do
  workflow=$(basename "$path")
  grep -q '^      standard-ref:$' "$path" || continue
  default=$(sed -n '/^      standard-ref:/,/default:/s/.*default: "\(.*\)"/\1/p' "$path")
  if [[ -n "$version" && "$default" == "v$version" ]]; then
    echo "ok   $workflow standard-ref default is v$version"
  else
    echo "FAIL $workflow standard-ref default '$default' is not v$version"; fails=$((fails + 1))
  fi
done

# Every item id the standard names is written out as an item, an adopted standard or a retired id.
# Version 9.9.0's Adoption entry named S6, service levels, while section 8 stopped at S5.
unwritten_items() { # <REPO-STANDARD.md>: ids it names that it never writes out
  comm -23 <(grep -oE '\b[A-Z][0-9]{1,2}\b' "$1" | sort -u) \
    <({ grep -oE '^- \[ \] \*\*[A-Z][0-9]+\*\*|^\| A[0-9]+ \|' "$1" | grep -oE '[A-Z][0-9]+'
        grep 'are retired' "$1" | grep -oE '\b[A-Z][0-9]+\b'; } | sort -u)
}
root=$(cd "$here/../.." && pwd)
standard_md="$root/REPO-STANDARD.md"
unwritten=$(unwritten_items "$standard_md" | tr '\n' ' ')
if [[ -z "$unwritten" ]]; then echo "ok   every item REPO-STANDARD.md names is written out"
else echo "FAIL REPO-STANDARD.md names items it never writes out: $unwritten"; fails=$((fails + 1)); fi
no_s6="$work/REPO-STANDARD-without-s6.md"
sed '/^- \[ \] \*\*S6\*\*/,/^$/{/^$/!d}' "$standard_md" >"$no_s6"
if [[ "$(unwritten_items "$no_s6")" == S6 ]]; then echo "ok   an item named but not written out is detected"
else echo "FAIL the standard without S6's item went undetected"; fails=$((fails + 1)); fi

# A comment that says which version brought an item names a version whose Adoption entry names that
# item. The 9.9.0 bump replaced every 9.8.0, so G10's comment claimed the release after its own.
mislabelled_items() { # <REPO-STANDARD.md> <file>...: each "ID (new in V)" or "ID (version V)" whose entry lacks ID, by path from the root
  local md=$1 hit path label id v
  shift
  { grep -oHE '\b[A-Z][0-9]+ \((new in|version) [0-9]+(\.[0-9]+)*\)' "$@" || true; } | while IFS= read -r hit; do
    path=${hit%%:*} && label=${hit#*:} && id=${label%% *} && v=${label##* } && v=${v%)}
    awk -v v="$v" 'BEGIN { gsub(/\./, "[.]", v) } /^## / { keep = 0 }
      /^- Version / { keep = $0 ~ ("^- Version " v "([.][0-9]+)*[ ,]") } keep' "$md" | grep -qE "\b$id\b" ||
      echo "${path#"$root/"}: $label"
  done
}
labelled=("$root"/standard/*.sh "$root"/standard/*.yml "$root"/tests/standard/*.sh "$root"/.github/workflows/*.yml)
mislabelled=$(mislabelled_items "$standard_md" "${labelled[@]}")
if [[ -z "$mislabelled" ]]; then echo "ok   every 'new in' label names the release that added its item"
else echo "FAIL labels name a release whose Adoption entry lacks the item: $mislabelled"; fails=$((fails + 1)); fi
g10_label="$work/check-g10-label.sh" wrong=9.9.0
sed "s/^# G10 (new in [0-9.]*)/# G10 (new in $wrong)/" "$root/standard/check.sh" >"$g10_label"
if [[ "$(mislabelled_items "$standard_md" "$g10_label")" == "$g10_label: G10 (new in $wrong)" ]]; then
  echo "ok   a label naming the wrong release is detected"
else echo "FAIL G10's comment labelled 9.9.0 went undetected"; fails=$((fails + 1)); fi

# F7 (version 9.7): AGENTS.md names no retired home, and a gate a hook event other than PreToolUse and
# PostToolUse runs is also run by a git hook or a CI job, because Infinitary runs only those two events.
# The settings are finance-sentry's shape: a Stop hook that runs the repository's self-test script.
f7_stop='mkdir -p .claude; cat > .claude/settings.json <<'"'"'J'"'"'
{"hooks":{"Stop":[{"hooks":[{"type":"command","command":"\"$CLAUDE_PROJECT_DIR\"/scripts/selftest.sh"}]}]}}
J'
f7_warns() { # f7_warns <name> <snippet> <text the warning holds>
  mutate "$1" "" "$2"
  if grep -q "^::warning file=[^,]*,title=F7 (new)::.*$3" <<<"$LAST_OUT"; then echo "ok   $1 warns"; else echo "FAIL $1 printed no F7 warning holding '$3'"; fails=$((fails + 1)); fi
}
f7_silent() { # f7_silent <name> <snippet>
  mutate "$1" "" "$2"
  # The fixture holds no copy of the shared skill; that F7 warning is the cases below's.
  if grep 'title=F7' <<<"$LAST_OUT" | grep -qv 'shared harness skill'; then echo "FAIL $1 printed an F7 warning"; fails=$((fails + 1)); else echo "ok   $1 is silent"; fi
}
f7_warns F7-stop-hook-gate-no-git-hook-or-ci-job-warns "$f7_stop" "the Stop hook runs"
f7_silent F7-stop-hook-gate-also-in-git-hook-passes "$f7_stop; mkdir -p .githooks; printf '#!/bin/sh\nscripts/selftest.sh\n' > .githooks/pre-push"
f7_silent F7-stop-hook-gate-also-in-ci-job-passes "$f7_stop; printf '      - run: scripts/selftest.sh\n' >> .github/workflows/ci.yml"
f7_silent F7-pre-and-post-tool-use-hooks-pass 'mkdir -p .claude; printf "{\"hooks\":{\"PreToolUse\":[{\"hooks\":[{\"command\":\"guard.sh\"}]}],\"PostToolUse\":[{\"hooks\":[{\"command\":\"fmt.sh\"}]}]}}" > .claude/settings.json'
f7_warns F7-session-end-hook-warns 'mkdir -p .claude; printf "{\"hooks\":{\"SessionEnd\":[{\"hooks\":[{\"command\":\"npm run lint\"}]}]}}" > .claude/settings.json' "the SessionEnd hook runs"
f7_warns F7-retired-home-in-agents-md-warns 'printf "\n- Retro cycle: see fleet-policy.\n" >> AGENTS.md' "names a retired home"
mutate F7-waiver-holds-and-is-not-stale "" "$f7_stop" WAIVERS="F7: gate moves to CI next month"
if grep -q 'F7 waived' <<<"$LAST_OUT" && ! grep -q 'title=F7' <<<"$LAST_OUT" && ! grep -q 'Stale waiver' <<<"$LAST_OUT"; then echo "ok   F7 waiver prints and is not stale"; else echo "FAIL F7 waiver"; fails=$((fails + 1)); fi

# F7 (new in 9.10.0): the copy of the shared harness skill equals the copy at the pinned tag. It warns
# (the run passes) and names the path: intent is the task's goal, "a warning check that the copy matches
# the pinned tag's, and the check names a stale copy". The copy comes from this repository's own skill.
f7_warnings() { # <copy dir>: the F7 warning lines check.sh prints for it
  "$check" "$1" 2>&1 | grep '^::warning .*title=F7 (new)' || true
}
f7copy="$work/f7-current"
rm -rf "$f7copy" && cp -r "$here/fixtures/pass" "$f7copy"
f7_missing=$(f7_warnings "$f7copy")
if grep -q 'file=.agents/skills/fix-a-defect,title=F7 (new)::F7: the shared harness skill is out of date: .agents/skills/fix-a-defect: missing' <<<"$f7_missing"; then
  echo "ok   F7 warns that a missing copy is out of date"
else echo "FAIL F7 missing copy: ${f7_missing:-no warning}"; fails=$((fails + 1)); fi
mkdir -p "$f7copy/.agents/skills" "$f7copy/.claude/skills"
cp -R "$here/../../.agents/skills/fix-a-defect" "$f7copy/.agents/skills/fix-a-defect"
ln -s ../../.agents/skills/fix-a-defect "$f7copy/.claude/skills/fix-a-defect"
f7_current=$(f7_warnings "$f7copy")
if [[ -z "$f7_current" ]]; then echo "ok   F7 is quiet for a current copy"; else echo "FAIL F7 current copy: $f7_current"; fails=$((fails + 1)); fi
printf 'a rule one repository added\n' >>"$f7copy/.agents/skills/fix-a-defect/SKILL.md"
f7_stale=$(f7_warnings "$f7copy")
if grep -q 'file=.agents/skills/fix-a-defect/SKILL.md,title=F7 (new)::F7: the shared harness skill is out of date: .agents/skills/fix-a-defect/SKILL.md: differs from the pinned tag' <<<"$f7_stale"; then
  echo "ok   F7 names a stale copy's file"
else echo "FAIL F7 stale copy: ${f7_stale:-no warning}"; fails=$((fails + 1)); fi
run F7-stale-copy-only-warns "$f7copy" ""

# A shared workflow_call workflow with its own top-level concurrency group deadlocks every caller
# that names the same group (G6 requires the caller to carry one): GitHub cancels the run before
# any job starts. Callers own concurrency, so no reusable workflow may declare it.
reusable_with_concurrency() {
  local file
  for file in "$@"; do
    if [[ "$("$YQ" '(.on | has("workflow_call")) and has("concurrency")' "$file")" == "true" ]]; then
      echo "${file##*/}"
    fi
  done
}
offenders=$(reusable_with_concurrency "$here"/../../.github/workflows/*.yml)
if [[ -z "$offenders" ]]; then
  echo "ok   no workflow_call workflow declares top-level concurrency"
else
  echo "FAIL workflow_call workflows declare top-level concurrency: $offenders"; fails=$((fails + 1))
fi
# Pin that the detector fires on the real failing shape: release-please.yml as it stood with the block.
broken="$work/release-please-with-concurrency.yml"
{ sed '/^jobs:/,$ d' "$here/../../.github/workflows/release-please.yml"
  printf 'concurrency:\n  group: release-please-${{ github.repository }}\n  cancel-in-progress: false\n\n'
  sed -n '/^jobs:/,$ p' "$here/../../.github/workflows/release-please.yml"; } >"$broken"
if [[ "$(reusable_with_concurrency "$broken")" == "release-please-with-concurrency.yml" ]]; then
  echo "ok   a workflow_call workflow with top-level concurrency is detected"
else
  echo "FAIL a workflow_call workflow with top-level concurrency went undetected"; fails=$((fails + 1))
fi

if (( fails )); then echo "$fails case(s) failed"; exit 1; fi
echo "all cases passed"
