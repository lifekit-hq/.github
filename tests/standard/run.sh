#!/usr/bin/env bash
# Self-test for standard/check.sh against fixtures taken from real repositories.
#
#   ALINT=<alint binary> YQ=<mikefarah yq binary> tests/standard/run.sh
#
# fixtures/pass is built from lifekit-common's release callers, lifekit-stack's CI callers and
# secret scan, and finance-sentry's Dependabot file, deploy workflow header, AGENTS.md headings
# and glossary. fixtures/fail-finance-sentry is finance-sentry's own files from before the
# standard, unchanged except that its README is cut to the first 12 lines. Each case below copies the passing fixture, breaks exactly one item the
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

run pass "$here/fixtures/pass" ""
run fail-finance-sentry-before-the-standard "$here/fixtures/fail-finance-sentry" "C2 F3 F4 G3 G4 G6 S2 T1"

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
mutate G4-unfrozen-npm G4 "sed -i 's/npm ci/npm install/' .github/workflows/ci.yml"
mutate G4-unfrozen-dockerfile-restore G4 "mkdir docker; printf 'FROM sdk\nRUN dotnet restore App.sln\n' > docker/Dockerfile; git init -q; git add -A"
mutate G4-flag-order-throwaway-install-passes "" "echo '      - run: npm install --no-audit --no-save x' >> .github/workflows/ci.yml"
mutate G3-exact-tag-pin G3 "sed -i 's#standard.yml@v2#standard.yml@v2.0.0#' .github/workflows/ci.yml"
mutate P3-held-once-vision-is "" "rm VISION.md .infinitary/settings.json; sed -i 's/ See \\[VISION.md\\](VISION.md)\\.//' AGENTS.md" WAIVERS="F4: adopting step by step"
mutate G4-throwaway-npm-install-passes "" "echo '      - run: npm i --no-save --no-audit @playwright/test@1.62.1' >> .github/workflows/ci.yml"
mutate G4-unlocked-dotnet-restore G4 "sed -i 's/ --locked-mode//' .github/workflows/ci.yml"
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

# K3 exceptions: a listed file passes at its listed length and fails once it grows.
mutate K3-listed-exception-holds "" 'for i in $(seq 1 1100); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1100"
mutate K3-listed-exception-grew K3 'for i in $(seq 1 1101); do echo "const a$i = $i;"; done > big.ts' K3_EXCEPTIONS="big.ts=1100"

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
mutate waiver-for-passing-item-warns "" 'true' WAIVERS="F1: not needed"
if grep -q 'Stale waiver' <<<"$LAST_OUT"; then echo "ok   stale-waiver-warns"; else echo "FAIL stale-waiver-warns"; fails=$((fails + 1)); fi

# standard.yml's standard-ref default is its own major, bumped with each new major (AGENTS.md).
default=$(sed -n '/standard-ref:/,/default:/s/.*default: "\(.*\)"/\1/p' "$here/../../.github/workflows/standard.yml")
version=$(sed -n 's/^Version \([0-9][0-9]*\)\..*/\1/p' "$here/../../REPO-STANDARD.md" | head -1)
if [[ -n "$version" && "$default" == "v$version" ]]; then echo "ok   standard-ref default is v$version"; else echo "FAIL standard-ref default '$default' is not v$version"; fails=$((fails + 1)); fi

if (( fails )); then echo "$fails case(s) failed"; exit 1; fi
echo "all cases passed"
