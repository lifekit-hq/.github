#!/usr/bin/env bash
# Runs the machine-held items of REPO-STANDARD.md over one repository checkout.
#
#   standard/check.sh <repo-root>
#
# Environment:
#   ALINT           alint binary (default: alint on PATH)
#   YQ              mikefarah yq binary (default: yq on PATH)
#   WAIVERS         one "ITEM: reason" per line; every waiver prints on every run
#   K3_EXCEPTIONS   one "path=lines" per line; a listed file passes at its lines, fails above them, and the cap must equal the file's current length
#   UI              true for a repository with a user interface: U3 holds and F1 allows PRODUCT.md and DESIGN.md
#   PUBLIC          true for a public repository: G3 also requires the health.yml call, and G4 leaves
#                   Dependabot's presence and frozen installs to Scorecard (a private one keeps them)
#   ALERTS          GitHub's reading of the repository's Dependabot alerts setting (true or false); G4
#                   fails a public repository unless it is true (an empty reading fails) and warns a private one
#   REPO            owner/name, for messages only
#
# File-shaped items run in alint (standard/alint.yml). The items that need "some workflow
# has X" (C2, G3, G4, G6, G10, S2, S5, F7's hook gate) run here, because alint's rules judge one file at a time.
# Exit 1 when any item fails after waivers; A5 (the pull request title) runs in standard.yml
# and A1 and A9 in health.yml.
set -euo pipefail

root=${1:?usage: check.sh <repo-root>}
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
alint=${ALINT:-alint}
yq=${YQ:-yq}
"$yq" --version >/dev/null || { echo "::error title=yq missing::set YQ to the binary standard/install-yq.sh prints"; exit 1; }
cd "$root"

violations=$(mktemp)
warnings=$(mktemp)
trap 'rm -f "$violations" "$warnings"' EXIT

add() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$violations"; }
# A rule new in this release warns here. The next major release changes its call to add, so it fails
# from then on (REPO-STANDARD.md, Adoption).
add_new() { printf '%s\t%s\t%s\n' "$1" "$2" "$3" >>"$warnings"; }

# shellcheck source=standard/waivers.sh
source "$here/waivers.sh"
read_waivers

# --- alint: A2, F1-F5, P3, K3, T1 ---
alint_json=$(mktemp)
"$alint" -c "$here/alint.yml" check -f json >"$alint_json" || true
if ! jq -e '.results' "$alint_json" >/dev/null 2>&1; then
  echo "::error title=alint failed::alint produced no result; its output follows"
  cat "$alint_json"
  exit 1
fi
jq -r '.results[] | select(.level != "warning") | .id as $id | (.violations[]?, .analysis_failures[]?) | [$id, (.path // "."), (.message // "analysis failure")] | @tsv' \
  "$alint_json" >>"$violations"
# A rule alint.yml sets to level warning is a new item: it warns until the next major, like add_new.
while IFS=$'\t' read -r id path msg; do
  add_new "${id%%-*}" "$path" "$msg"
done < <(jq -r '.results[] | select(.level == "warning") | .id as $id | .violations[]? | [$id, (.path // "."), (.message // "")] | @tsv' "$alint_json")
rm -f "$alint_json"

# --- K3 listed exceptions ---
if [[ -n "$(tr -d '[:space:]' <<<"${K3_EXCEPTIONS:-}")" ]]; then
  filtered=$(mktemp)
  while IFS=$'\t' read -r id path msg; do
    if [[ "$id" == K3 ]]; then
      limit=$(awk -F= -v p="$path" '{gsub(/[[:space:]]/,"",$1); gsub(/[[:space:]]/,"",$2)} $1==p {print $2}' <<<"$K3_EXCEPTIONS" | head -1)
      actual=$(grep -oE 'file has [0-9]+' <<<"$msg" | grep -oE '[0-9]+' || echo 0)
      if [[ -n "$limit" ]]; then
        if (( actual <= limit )); then continue; fi
        msg="K3: $path grew to $actual lines; its listed exception allows $limit and may not grow"
      fi
    fi
    printf '%s\t%s\t%s\n' "$id" "$path" "$msg" >>"$filtered"
  done <"$violations"
  mv "$filtered" "$violations"
  # A cap is its file's current length: a cap above it, or for a file that is gone, lets the file grow back.
  while IFS='=' read -r path limit; do
    path=${path//[[:space:]]/}; limit=${limit//[[:space:]]/}
    [[ -n "$path" ]] || continue
    if [[ ! -f "$path" ]]; then
      add K3 "$path" "K3: the listed exception for $path allows $limit lines but the file does not exist; remove the entry"
      continue
    fi
    actual=$(awk 'END{print NR}' "$path")
    if (( limit > actual )); then
      add K3 "$path" "K3: the listed exception for $path allows $limit lines but the file has $actual; lower it to $actual or remove it"
    fi
  done <<<"$K3_EXCEPTIONS"
fi

# --- U3: a user-interface repository keeps the impeccable design context at its root. F1 lists
# only README, AGENTS, CLAUDE, VISION, CONTEXT and CHANGELOG, so these two root files are the
# allowance, granted to UI repositories alone. ---
if [[ "${UI:-false}" == true ]]; then
  filtered=$(mktemp)
  while IFS=$'\t' read -r id path msg; do
    if [[ "${id%%-*}" == F1 && ( "$path" == PRODUCT.md || "$path" == DESIGN.md ) ]]; then continue; fi
    printf '%s\t%s\t%s\n' "$id" "$path" "$msg" >>"$filtered"
  done <"$violations"
  mv "$filtered" "$violations"
  for f in PRODUCT.md DESIGN.md; do
    [[ -f $f ]] || add U3 "$f" "U3: a user-interface repository keeps $f at its root as the design context (impeccable)"
  done
fi

# --- workflow-wide items ---
wf=.github/workflows
shared='lifekit-hq/\.github/\.github/workflows'
# An exact release tag: every release, a fix included, gets its own (AGENTS.md).
tag='v[0-9]+\.[0-9]+\.[0-9]+'
# The major tag of version 7 and before; it stays accepted by C2 and warns in G3 for one release.
major_tag='v[0-9]+'
shopt -s nullglob
workflows=("$wf"/*.yml "$wf"/*.yaml)
shopt -u nullglob

calls() { # calls <workflow-file-name>: every caller line for one shared workflow
  grep -hE "uses:[[:space:]]*$shared/$1@" "${workflows[@]}" 2>/dev/null || true
}

# C2: release-please.yml and weekly-release.yml call the shared ones at a version tag.
for name in release-please.yml weekly-release.yml; do
  if ! calls "$name" | grep -qE "@($tag|$major_tag)([[:space:]]|\$)"; then
    add C2 "$wf/$name" "C2: call the shared $name from lifekit-hq/.github at a version tag (uses: lifekit-hq/.github/.github/workflows/$name@v9.11.1); a repository that ships no release waives C2 with a reason"
  fi
done

# G3: shared calls are pinned to a version tag, and standard.yml and secrets-scan.yml run.
if ((${#workflows[@]})); then
  while IFS=: read -r file line text; do
    ref=${text##*@}
    ref=${ref%%[[:space:]#]*}
    if grep -qE "^$major_tag\$" <<<"$ref"; then
      add_new G3 "$file" "G3:$line: shared workflow pinned to the major tag '$ref'; pin it to an exact release tag, such as v9.11.1. This warns in versions 8 and 9 and fails from version 10"
    elif ! grep -qE "^$tag\$" <<<"$ref"; then
      add G3 "$file" "G3:$line: shared workflow pinned to '$ref'; pin it to an exact release tag, such as v9.11.1 (not a branch)"
    fi
  done < <(grep -HnE "uses:[[:space:]]*$shared/[A-Za-z0-9_.-]+@" "${workflows[@]}" 2>/dev/null || true)
fi
for name in standard.yml secrets-scan.yml; do
  if ! calls "$name" | grep -q .; then
    add G3 "$wf" "G3: no workflow calls the shared $name (uses: lifekit-hq/.github/.github/workflows/$name@v9.11.1)"
  fi
done
# The trigger names under on:, in any of its three forms: a name, a list of names or a map keyed
# by them. A description or a branch filter that says "push" is not a trigger.
trigger_names='explode(.) | ... comments="" | .on | (select(tag == "!!str"), select(tag == "!!seq") | .[], select(tag == "!!map") | keys | .[])'

# A public repository also calls health.yml, from a workflow that runs on push and on a schedule.
if [[ "${PUBLIC:-false}" == true ]]; then
  health_runs=false
  for file in "${workflows[@]}"; do
    grep -qE "uses:[[:space:]]*$shared/health\.yml@" "$file" || continue
    triggers=$("$yq" -r "$trigger_names" "$file") || continue
    if grep -qx push <<<"$triggers" && grep -qx schedule <<<"$triggers"; then health_runs=true; fi
  done
  if ! $health_runs; then
    add G3 "$wf" "G3: a public repository calls the shared health.yml on main and weekly, from a workflow triggered by push and schedule (uses: lifekit-hq/.github/.github/workflows/health.yml@v9.11.1)"
  fi
fi

# G4: a version Dependabot proposes is at least 7 days old, each ecosystem groups its minor and
# patch updates and titles its pull requests with a conventional commit prefix (the merge rule itself, dependabot-auto-merge.yml, stays in review). In a public repository Scorecard
# judges whether Dependabot watches it and whether dependencies are pinned (A9); a private
# repository never runs Scorecard, so version 3's two checks stay for it: Dependabot watches every
# ecosystem, GitHub Actions included, and installs are frozen to the lockfile. A global or
# --no-save install is a throwaway tool install, not the project's dependencies.
private=true
[[ "${PUBLIC:-false}" == true ]] && private=false
dependabot=
for f in .github/dependabot.yml .github/dependabot.yaml; do [[ -f $f ]] && dependabot=$f; done
if [[ -z "$dependabot" ]]; then
  if $private; then add G4 ".github/dependabot.yml" "G4: Dependabot config is missing"; fi
else
  ecosystems=$(grep -cE '^[[:space:]]*-?[[:space:]]*package-ecosystem:' "$dependabot" || true)
  cooldowns=$(grep -cE '^[[:space:]]+cooldown:' "$dependabot" || true)
  if $private && (( ecosystems == 0 )); then
    add G4 "$dependabot" "G4: Dependabot watches no ecosystem"
  elif (( cooldowns < ecosystems )); then
    add G4 "$dependabot" "G4: $ecosystems ecosystems but $cooldowns cooldown blocks; each needs cooldown: default-days: 7"
  fi
  groups=$(grep -cE '^[[:space:]]+groups:' "$dependabot" || true)
  if (( groups < ecosystems )); then
    add G4 "$dependabot" "G4: $ecosystems ecosystems but $groups groups blocks; each needs a group that gathers its minor and patch updates into one pull request"
  fi
  # Dependabot titles a pull request "Bump x from 1 to 2", which the A5 title check rejects; a
  # commit-message prefix makes it "chore(deps): bump ..." (Dependabot adds the colon itself).
  prefixes=$(grep -cE '^[[:space:]]+prefix:' "$dependabot" || true)
  if (( prefixes < ecosystems )); then
    add G4 "$dependabot" "G4: $ecosystems ecosystems but $prefixes commit-message prefixes; each needs commit-message: prefix: \"chore(deps)\" so its pull request title passes A5"
  fi
  while IFS= read -r prefix; do
    if ! [[ "$prefix" =~ ^(feat|fix|perf|refactor|docs|chore|test|ci|build|revert|style)(\([a-z0-9-]+\))?!?$ ]]; then
      add G4 "$dependabot" "G4: commit-message prefix '$prefix' is not a conventional commit type; use chore(deps)"
    fi
  done < <(grep -E '^[[:space:]]+prefix(-development)?:' "$dependabot" | sed -E 's/^[^:]*:[[:space:]]*//; s/[[:space:]]+#.*$//; s/^["'"'"']//; s/["'"'"']$//' || true)
  if $private && ! grep -qE 'package-ecosystem:[[:space:]]*"?github-actions' "$dependabot"; then
    add G4 "$dependabot" "G4: Dependabot does not watch github-actions"
  fi
  while IFS= read -r days; do
    if (( days < 7 )); then add G4 "$dependabot" "G4: cooldown default-days is $days; it is at least 7"; fi
  done < <(grep -oE 'default-days:[[:space:]]*[0-9]+' "$dependabot" | grep -oE '[0-9]+' || true)
fi
# Dependabot alerts are the other half of Dependabot's security work and Scorecard never reads them.
# Security updates, which need alerts, are an administrator-only reading, so they stay in review.
if [[ "${ALERTS:-}" != true ]]; then
  if [[ "${PUBLIC:-false}" == true ]]; then
    add G4 "Settings > Advanced Security" "G4: Dependabot alerts are ${ALERTS:-unread} in a public repository; turn on Dependabot alerts and Dependabot security updates"
  else
    add_new G4 "Settings > Advanced Security" "G4: Dependabot alerts are ${ALERTS:-unread} in a private repository; turn on Dependabot alerts (this warns in version 9.11 and fails from version 10)"
  fi
fi
# Dependabot's docker and docker-compose updaters read Docker Hub only: an image on another
# registry (ghcr.io/, mcr.microsoft.com/, localhost:5000/) gets no update or a failed run. The
# entry must ignore each such image Dependabot tracks in its directories. Images, names and
# ignores are read as dependabot-core 0.409.0 reads them (shared_file_parser.rb, the docker and
# docker_compose file_parser.rb, UpdateConfig.wildcard_match?): a first part with a dot, and an
# optional port, is a registry host, which the dependency's name leaves out, so
# ghcr.io/logto-io/logto is logto-io/logto and an ignore that keeps the host matches nothing;
# docker.io is Docker Hub; a dotless host such as localhost stays in the name, up to the first
# colon. The name is lowercase components read from the start, and Dependabot tracks the image
# only when a tag or a sha256 digest follows it, so a variable ends what is read:
# ghcr.io/x/y:${TAG} gives no dependency and ghcr.io/x/y:1.0-${S} gives version 1.0-. The
# docker-compose parser reads an image that opens with ${VAR:-default} as its default; the
# Dockerfile parser reads no default. An ignore matches without regard to case, and * is its only
# wildcard.
registry_host='^[[:alnum:]]([[:alnum:]-]*[[:alnum:]])?(\.[[:alnum:]]([[:alnum:]-]*[[:alnum:]])?)+(:[0-9]+)?$'
image_name='^[a-z0-9]+(([._]|__|-*)[a-z0-9]+)*(/[a-z0-9]+(([._]|__|-*)[a-z0-9]+)*)*'
image_version='^(:[A-Za-z0-9_]|@sha256:[0-9a-f]{64})'
compose_default='^\$\{([^}:]+)(:-([^}]+))?\}'
ignore_matches() { # ignore_matches <dependency-name entry> <name>
  local re
  re=$(sed -E 's/[][\\.^$+?(){}|]/\\&/g; s/\*/.*/g' <<<"${1,,}")
  [[ "${2,,}" =~ ^${re}$ ]]
}
if [[ -n "$dependabot" ]]; then
  # shellcheck disable=SC2016  # $e and $d are yq variables
  docker_entries='.updates[]? | select(.["package-ecosystem"] == "docker" or .["package-ecosystem"] == "docker-compose") | . as $u | .["package-ecosystem"] as $e | ((.directories // []) + [.directory])[] | select(. != null) as $d | [$e, $d, ([$u.ignore[]? | .["dependency-name"]] | join(" "))] | @tsv'
  while IFS=$'\t' read -r eco dir ignores; do
    read -ra patterns <<<"$ignores"
    [[ -n "$eco" ]] || continue
    dir=${dir#/}
    if [[ "$eco" == docker ]]; then pattern=('Dockerfile*'); else pattern=('*compose*.yml' '*compose*.yaml'); fi
    for glob in "${pattern[@]}"; do
      for f in "${dir:-.}"/$glob; do
        [[ -f $f ]] || continue
        if [[ "$eco" == docker ]]; then
          images=$(sed -nE 's/^[[:space:]]*FROM[[:space:]]+(--platform=[^[:space:]]+[[:space:]]+)?([^[:space:]]+).*/\2/Ip' "$f")
        else
          images=$(sed -nE 's/^[[:space:]]*image:[[:space:]]*["'"'"']?([^"'"'"'[:space:]#]+).*/\1/p' "$f")
        fi
        while IFS= read -r image; do
          default_of=''
          if [[ "$eco" == docker-compose && "$image" =~ $compose_default ]]; then
            default_of=${BASH_REMATCH[1]} image=${BASH_REMATCH[3]}
          fi
          [[ "$image" == */* ]] || continue
          host=${image%%/*} rest=${image#*/}
          if [[ "$host" =~ $registry_host && "$rest" =~ $image_name ]]; then
            [[ "$host" != docker.io ]] || continue
          elif [[ "$host" == *:* || "$host" == localhost ]]; then
            host='' rest=$image
          else
            continue
          fi
          [[ "$rest" =~ $image_name ]] || continue
          name=${BASH_REMATCH[0]}
          [[ "${rest:${#name}}" =~ $image_version ]] || continue
          ignored=false hosted=''
          for pat in "${patterns[@]}"; do
            if ignore_matches "$pat" "$name"; then
              ignored=true
            elif [[ -n "$host" ]] && ignore_matches "$pat" "$host/$name"; then
              hosted=$pat
            fi
          done
          $ignored && continue
          if [[ -n "$host" ]]; then
            note="Dependabot reads Docker Hub only and names an image without its registry host"
          else
            note="Dependabot reads Docker Hub only and names this image $name"
          fi
          [[ -z "$hosted" ]] || note+="; the ignore \"$hosted\" matches nothing"
          tracked=${image%%@*}
          [[ -z "$default_of" ]] || tracked+=", the default of \${$default_of}"
          add G4 "$dependabot" "G4: the $eco entry for ${dir:-/} tracks $tracked, which is outside Docker Hub; add ignore: - dependency-name: \"$name\" ($note)"
        done <<<"$images"
      done
    done
  done < <("$yq" -r "$docker_entries" "$dependabot" 2>/dev/null || true)
fi
if $private; then
  install_files=("${workflows[@]}")
  while IFS= read -r f; do install_files+=("$f"); done < <(git ls-files '*Dockerfile*' '**/Dockerfile*' 2>/dev/null | sort -u)
  if ((${#install_files[@]})); then
    frozen_patterns=(
      '\bnpm (install|i)\b(?!.*\s(-g|--global|--no-save)\b)'
      '\bdotnet restore\b(?!.*--locked-mode)'
      '\buv sync\b(?!.*--(locked|frozen))'
      '\byarn install\b(?!.*--(frozen-lockfile|immutable))'
      '\bpnpm install\b(?!.*--frozen-lockfile)'
    )
    for p in "${frozen_patterns[@]}"; do
      while IFS=: read -r file line _; do
        add G4 "$file" "G4:$line: install is not frozen to the lockfile (npm ci, dotnet restore --locked-mode, uv sync --locked, pnpm install --frozen-lockfile)"
      done < <(grep -HnP -- "$p" "${install_files[@]}" 2>/dev/null | grep -vE '^[^:]+:[0-9]+:[[:space:]]*#' || true)
    done
  fi
fi

# G6: a workflow triggered by push or pull_request carries the concurrency block.
for file in "${workflows[@]}"; do
  if ! triggers=$("$yq" -r "$trigger_names" "$file"); then
    add G6 "$file" "G6: not valid YAML, so its triggers cannot be read"
    continue
  fi
  if grep -qxE 'push|pull_request|pull_request_target' <<<"$triggers" \
     && ! grep -qE '^concurrency:' "$file"; then
    add G6 "$file" "G6: runs on push or pull_request but has no top-level concurrency block"
  fi
done

# S2: a repository that deploys runs the shared smoke job and lists its journeys.
deploys=false
for file in "${workflows[@]}"; do
  [[ "$(basename "$file")" == deploy*.y*ml ]] && deploys=true
done
if $deploys; then
  if ! calls smoke.yml | grep -qE "@($tag|$major_tag)([[:space:]]|\$)"; then
    add S2 "$wf" "S2: this repository deploys; call the shared smoke.yml after the deploy job (uses: lifekit-hq/.github/.github/workflows/smoke.yml@v9.11.1)"
  fi
  if ! grep -qE '^## Smoke journeys' AGENTS.md 2>/dev/null; then
    add S2 "AGENTS.md" "S2: this repository deploys; AGENTS.md needs a '## Smoke journeys' section listing the journeys"
  fi
fi

# S5 (new in 9.6.0): a repository with a production compose file reports its errors to the shared
# tracker: the file names the tracker's DSN variable and the release variable, and a tracked
# manifest names Sentry's SDK for the language. It warns until the next major.
prod_composes=()
while IFS= read -r f; do
  [[ -n "$f" ]] && prod_composes+=("$f")
done < <(find . -path ./.git -prune -o -path ./node_modules -prune -o -type f \( -iname '*compose*prod*.yml' -o -iname '*compose*prod*.yaml' -o -ipath '*prod*/*compose*.yml' -o -ipath '*prod*/*compose*.yaml' \) -print | sed 's#^\./##' | sort)
if ((${#prod_composes[@]})); then
  for f in "${prod_composes[@]}"; do
    for var in SENTRY_DSN SENTRY_RELEASE; do
      grep -qE "\b$var\b" "$f" || add_new S5 "$f" "S5: the production compose file does not name $var; a running service reports its errors to the shared tracker with its release set to the deployed commit (REPO-STANDARD.md, S5)"
    done
  done
  sdk_manifests=$( { git ls-files 2>/dev/null || find . -path ./.git -prune -o -type f -print; } | grep -E '(^|/)(package\.json|pyproject\.toml|requirements[^/]*\.txt|uv\.lock|go\.mod|[^/]*\.csproj|Directory\.Packages\.props)$' || true)
  sdk_found=false
  while IFS= read -r m; do
    [[ -n "$m" && -f "$m" ]] || continue
    if grep -qiE '"@sentry/[a-z-]+"|(^|[^a-z-])sentry[-_]sdk|getsentry/sentry-go|Include="Sentry([."]|$)' "$m"; then sdk_found=true; break; fi
  done <<<"$sdk_manifests"
  $sdk_found || add_new S5 "${prod_composes[0]}" "S5: this repository has a production compose file but no manifest names Sentry's SDK (@sentry/*, sentry-sdk, sentry-go or the Sentry NuGet package)"
fi

# F7 (new in 9.7.0): a gate an agent hook runs is also run where Infinitary does not reach.
# Infinitary runs a repository's PreToolUse and PostToolUse hooks and nothing else, so a command
# under any other event of .claude/settings.json (Stop above all) must also appear in a git hook
# or a CI workflow, or a crew task never runs the gate.
if [[ -f .claude/settings.json ]] && jq -e . .claude/settings.json >/dev/null 2>&1; then
  gate_homes=()
  for f in .githooks/* .husky/* lefthook.yml lefthook.yaml .pre-commit-config.yaml "${workflows[@]}"; do
    [[ -f $f ]] && gate_homes+=("$f")
  done
  while IFS=$'\t' read -r event cmd; do
    [[ -n "$cmd" ]] || continue
    # The command as a git hook or workflow would write it: without the project-dir variable and quotes.
    key=${cmd//\"/}
    key=${key//\$\{CLAUDE_PROJECT_DIR\}\//}
    key=${key//\$CLAUDE_PROJECT_DIR\//}
    key=${key#./}
    first=${key%%[[:space:]]*}
    covered=false
    if ((${#gate_homes[@]})); then
      grep -qF -- "$key" "${gate_homes[@]}" 2>/dev/null && covered=true
      [[ $first == */* || $first == *.sh ]] && grep -qF -- "$first" "${gate_homes[@]}" 2>/dev/null && covered=true
    fi
    $covered || add_new F7 ".claude/settings.json" "F7: the $event hook runs '$cmd', which no git hook or CI job also runs; Infinitary runs only PreToolUse and PostToolUse hooks, so a crew task never runs this gate. Run it from a git hook or a CI job as well (REPO-STANDARD.md, F7)"
  done < <(jq -r '(.hooks // {}) | to_entries[] | select(.key != "PreToolUse" and .key != "PostToolUse") | .key as $e | .value[]? | (.hooks // [])[]? | select(.command != null) | [$e, .command] | @tsv' .claude/settings.json)
fi

# G10 (new in 9.9.0): a repository with a user interface explores a throwaway copy of itself every
# night: a workflow that runs on a schedule calls the shared explore.yml. It warns until the next
# major. The rest of the item (the throwaway stack, test data, 02:00 Europe/Dublin) stays in review.
if [[ "${UI:-false}" == true ]]; then
  explores=false
  for file in "${workflows[@]}"; do
    grep -qE "uses:[[:space:]]*$shared/explore\.yml@" "$file" || continue
    triggers=$("$yq" -r "$trigger_names" "$file") || continue
    grep -qx schedule <<<"$triggers" && explores=true
  done
  $explores || add_new G10 "$wf" "G10: a repository with a user interface calls the shared explore.yml from a workflow triggered by schedule (uses: lifekit-hq/.github/.github/workflows/explore.yml@v9.11.1; templates/explore.yml is the caller)"
fi

# U4 (new in 9.9.0): a repository with a user interface measures its pages on a pull request: a
# workflow triggered by pull_request calls the shared lighthouse.yml. It warns until the next major.
# The targets and floors themselves are judged by that workflow.
if [[ "${UI:-false}" == true ]]; then
  measures=false
  for file in "${workflows[@]}"; do
    grep -qE "uses:[[:space:]]*$shared/lighthouse\.yml@" "$file" || continue
    triggers=$("$yq" -r "$trigger_names" "$file") || continue
    grep -qx pull_request <<<"$triggers" && measures=true
  done
  $measures || add_new U4 "$wf" "U4: a repository with a user interface calls the shared lighthouse.yml from a workflow triggered by pull_request (uses: lifekit-hq/.github/.github/workflows/lighthouse.yml@v9.11.1; templates/lighthouse.yml is the caller)"
fi

# F7 (new in 9.10.0): the shared harness skill's copy equals the copy at the pinned tag. A repository
# whose copy is missing or has drifted warns, naming each path, until the next major. This repository
# is the source, so it passes against itself.
if stale=$("$here/harness-sync.sh" check "$here/.." "$PWD"); then :; else
  while IFS= read -r line; do
    [[ -n "$line" ]] && add_new F7 "${line%%:*}" "F7: the shared harness skill is out of date: $line. The weekly harness-sync.yml opens the pull request that fixes it (REPO-STANDARD.md, F7)"
  done <<<"$stale"
fi

# P3 is held once VISION.md is: a repository adopting step by step reports the missing
# VISION.md under F4 alone.
if [[ ! -f VISION.md ]]; then
  grep -v $'^P3[^\t]*\t' "$violations" >"$violations.p3" || true
  mv "$violations.p3" "$violations"
fi

# --- apply waivers, print, decide ---
failed=0
declare -A hit=()
sort -u "$violations" | while IFS=$'\t' read -r id path msg; do
  printf '%s\t%s\t%s\n' "${id%%-*}" "$path" "$msg"
done >"$violations.sorted"
mv "$violations.sorted" "$violations"
while IFS=$'\t' read -r item path msg; do
  if [[ -n "${waived[$item]+x}" ]]; then
    hit[$item]=1
    echo "waived $item: $path - $msg"
    continue
  fi
  echo "::error file=$path,title=$item::$msg"
  failed=1
done <"$violations"
while IFS=$'\t' read -r item path msg; do
  if [[ -n "${waived[$item]+x}" ]]; then hit[$item]=1; else echo "::warning file=$path,title=$item (new)::$msg"; fi
done < <(sort -u "$warnings")
for item in "${!waived[@]}"; do
  # The A items other than A2 are judged elsewhere (the title job, health.yml, review).
  if [[ -z "${hit[$item]+x}" && ( "$item" != A* || "$item" == A2 ) ]]; then
    echo "::warning title=Stale waiver::$item is waived ('${waived[$item]}') but the repository passes it; remove the waiver"
  fi
done

if (( failed )); then
  echo "standard: FAILED ${REPO:+for $REPO}"
  exit 1
fi
echo "standard: passed ${REPO:+for $REPO}"
