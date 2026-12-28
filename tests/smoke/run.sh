#!/usr/bin/env bash
# Self-test for .github/workflows/smoke.yml: after a failed smoke, nothing in the folder its upload
# step names holds the smoke email or password, and the runner can remove everything the run left.
# Journeys that outlast their time fail the step at the run's bound and keep what they left.
#
#   YQ=<mikefarah yq binary> tests/smoke/run.sh
#
# It runs the workflow's "Run the journeys" and "Drop results that hold a smoke secret" steps as a
# runner does (bash -e -o pipefail, RUNNER_TEMP, a run id), with stand-in credentials and the
# journey in tests/smoke/e2e, which types them and is then refused. It starts from what a failed
# smoke left on its runner while smoke.yml ran the browser as root: root-owned results that hold
# the password. It then runs the same steps with the journey in tests/smoke/stalled, which outlasts
# a bound shorter than smoke.yml's. The upload step's condition is GitHub's to evaluate and is not
# run here. Needs
# docker, whose containers run as root (as on GitHub-hosted and self-hosted runners), python3 and
# openssl.
# shellcheck disable=SC2016  # GitHub expressions are matched as written, never expanded
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
wf="$root/.github/workflows/smoke.yml"
yq=${YQ:-yq}
version=$("$yq" -r '.on.workflow_call.inputs["playwright-version"].default' "$wf")
bound_ms=$("$yq" -r '.jobs.smoke.steps[] | select(.name == "Run the journeys") | .env.JOURNEYS_TIMEOUT_MS' "$wf")
image="mcr.microsoft.com/playwright:v$version-noble"
work=$(mktemp -d)
# A failing case can leave root-owned results, which only root can remove.
trap 'docker run --rm -v "$work:/w" "$image" find /w -mindepth 1 -delete >/dev/null 2>&1; rm -rf "$work"' EXIT
fails=0

ok() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

step() { # step <name>: the run script of one of smoke.yml's steps
  "$yq" -r ".jobs.smoke.steps[] | select(.name == \"$1\") | .run" "$wf"
}
step "Run the journeys" > "$work/journeys.sh"
step "Drop results that hold a smoke secret" > "$work/scrub.sh"
for script in journeys scrub; do
  if [[ ! -s "$work/$script.sh" ]] || grep -qF '${{' "$work/$script.sh"; then
    echo "FAIL the $script step is missing or reads a GitHub expression this test cannot evaluate"
    exit 1
  fi
done

export SMOKE_EMAIL="smoke-self-test-$RANDOM$RANDOM@example.com"
SMOKE_PASSWORD=$(openssl rand -base64 33)
export SMOKE_PASSWORD
export RUNNER_TEMP="$work/runner-temp" GITHUB_RUN_ID="self-test-$$" GITHUB_RUN_ATTEMPT=1
mkdir "$RUNNER_TEMP"
upload=$("$yq" -r '.jobs.smoke.steps[] | select(.name == "Keep the traces") | .with.path' "$wf")
upload=${upload//'${{ runner.temp }}'/$RUNNER_TEMP}

scan() { # scan <dir>: prints each file or zip member under dir that holds a stand-in
  python3 -I - "$1" <<'PY'
import base64, io, json, os, sys, urllib.parse, zipfile

forms = set()
for v in (os.environ["SMOKE_EMAIL"], os.environ["SMOKE_PASSWORD"]):
    raw = v.encode()
    for f in (v, json.dumps(v)[1:-1], urllib.parse.quote(v, safe=""), urllib.parse.quote_plus(v),
              base64.b64encode(raw).decode(), base64.urlsafe_b64encode(raw).decode()):
        forms.add(f.encode())

def holding(name, data):
    found = [name] if any(f in data or f in name.encode() for f in forms) else []
    if zipfile.is_zipfile(io.BytesIO(data)):
        with zipfile.ZipFile(io.BytesIO(data)) as z:
            for member in z.infolist():
                found += holding(f"{name}!{member.filename}", z.read(member))
    return found

for root, _, files in os.walk(sys.argv[1]):
    for f in files:
        path = os.path.join(root, f)
        with open(path, "rb") as h:
            for name in holding(os.path.relpath(path, sys.argv[1]), h.read()):
                print(name)
PY
}

# Where smoke.yml kept results while it ran the browser as root, as a failed caller's smoke left
# them: a runner-owned folder holding a test folder the root browser wrote.
leftover=smoke-Live-smoke-deployed-stack-chromium-retry1
stale="$RUNNER_TEMP/live-smoke-results/$leftover"
mkdir "$RUNNER_TEMP/live-smoke-results"
docker run --rm -v "$RUNNER_TEMP/live-smoke-results:/r" -e SMOKE_PASSWORD -e LEFTOVER="$leftover" "$image" \
  bash -c 'mkdir "/r/$LEFTOVER" && echo "- textbox \"Password\": $SMOKE_PASSWORD" > "/r/$LEFTOVER/error-context.md"'

journeys=0
(cd "$root" && E2E_LIVE_LOGTO_EMAIL=$SMOKE_EMAIL E2E_LIVE_LOGTO_PASSWORD=$SMOKE_PASSWORD \
  BASE_URL=https://example.com DIRECTORY=tests/smoke CONFIG=playwright.live.config.ts E2E_DIR=e2e \
  PLAYWRIGHT_VERSION=$version JOURNEYS_TIMEOUT_MS=$bound_ms \
  bash --noprofile --norc -eo pipefail "$work/journeys.sh") > "$work/journeys.log" 2>&1 || journeys=$?
if ((journeys != 0)) && grep -q 'signs in as the smoke user' "$work/journeys.log"; then
  ok "the refused sign-in fails the journeys step"
else
  fail "the refused sign-in fails the journeys step (exit $journeys):"
  grep -v '::add-mask::' "$work/journeys.log" | tail -20 | sed 's/^/     | /'
fi
if [[ -n "$(scan "$upload")" ]]; then
  ok "the refused sign-in left the stand-ins in its results"
else
  fail "the refused sign-in left the stand-ins in its results"
fi
if [[ ! -e "$stale" ]]; then
  ok "the run removed the earlier run's root-owned results"
else
  fail "the run removed the earlier run's root-owned results"
fi

scrub=0
E2E_LIVE_LOGTO_EMAIL=$SMOKE_EMAIL E2E_LIVE_LOGTO_PASSWORD=$SMOKE_PASSWORD \
  bash --noprofile --norc -eo pipefail "$work/scrub.sh" > "$work/scrub.log" 2>&1 || scrub=$?
if ((scrub == 0)); then
  ok "the scrub step finishes"
else
  fail "the scrub step finishes (exit $scrub):"
  tail -8 "$work/scrub.log" | sed 's/^/     | /'
fi
held=$(scan "$upload")
if [[ -z "$held" ]]; then
  ok "no file in the upload folder holds a stand-in"
else
  fail "no file in the upload folder holds a stand-in; these do:"
  printf '%s\n' "$held" | sed 's/^/     | /'
fi
if find "$upload" -name '*.png' 2>/dev/null | grep -q .; then
  ok "the failure screenshot, which holds no stand-in, is kept for the upload"
else
  fail "the failure screenshot, which holds no stand-in, is kept for the upload"
fi
# Journeys that outlast their time, as a caller's first smoke after a deploy did. The step
# must fail at the run's bound with Playwright's own timeout: a job limit would cancel the job, and
# a cancelled job skips the scrub and the upload. The bound here is shorter than smoke.yml's and
# the stalled journey's wait outlasts it.
short_bound_ms=30000
stalled=0
(cd "$root" && E2E_LIVE_LOGTO_EMAIL=$SMOKE_EMAIL E2E_LIVE_LOGTO_PASSWORD=$SMOKE_PASSWORD \
  BASE_URL=https://example.com DIRECTORY=tests/smoke CONFIG=playwright.stalled.config.ts E2E_DIR=stalled \
  PLAYWRIGHT_VERSION=$version JOURNEYS_TIMEOUT_MS=$short_bound_ms \
  bash --noprofile --norc -eo pipefail "$work/journeys.sh") > "$work/stalled.log" 2>&1 || stalled=$?
if ((stalled != 0)) && grep -q "Timed out waiting $((short_bound_ms / 1000))s for the test suite to run" "$work/stalled.log"; then
  ok "journeys that outlast their time fail the step at the run's bound"
else
  fail "journeys that outlast their time fail the step at the run's bound (exit $stalled):"
  grep -v '::add-mask::' "$work/stalled.log" | tail -20 | sed 's/^/     | /'
fi
scrub=0
E2E_LIVE_LOGTO_EMAIL=$SMOKE_EMAIL E2E_LIVE_LOGTO_PASSWORD=$SMOKE_PASSWORD \
  bash --noprofile --norc -eo pipefail "$work/scrub.sh" > "$work/scrub.log" 2>&1 || scrub=$?
if ((scrub == 0)) && find "$upload" -name '*.png' 2>/dev/null | grep -q .; then
  ok "the screenshot the finished journey left is kept for the upload"
else
  fail "the screenshot the finished journey left is kept for the upload (scrub exit $scrub)"
  tail -8 "$work/scrub.log" | sed 's/^/     | /'
fi

foreign=$(find "$RUNNER_TEMP" ! -user "$(id -u)" -printf '%P\n')
if [[ -z "$foreign" ]]; then
  ok "the runner owns everything the run left in its temp folder"
else
  fail "the runner owns everything the run left in its temp folder; it does not own:"
  head -5 <<<"$foreign" | sed 's/^/     | /'
fi

if ((fails)); then
  echo "$fails case(s) failed"
  exit 1
fi
echo "all cases passed"
