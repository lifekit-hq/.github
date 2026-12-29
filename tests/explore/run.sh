#!/usr/bin/env bash
# Self-test for explore.yml's drivers (the intent of LIHG-88's overnight-run part): the random user
# fails on a page that throws after a three-step path and shrinks to those three steps, replays
# from the seed and path it prints, and passes once the throw is removed; the API fuzz fails on a
# 5xx and passes without it; the local-only guard refuses a deployed host; the scrub removes a
# sign-in's value from a trace; the load step (S6's read-route numbers) passes on a route that answers
# at once, and fails on a route that waits 1 s and on one that answers 500.
#
#   tests/explore/run.sh        needs k6, node 22, python3 with venv, chromium for Playwright (npm ci
#                               --prefix explore, then npm exec --prefix explore -- playwright install chromium)
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
explore="$here/../../explore"
work=$(mktemp -d)
server=
stop() {
  if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; fi
  server=
}
trap 'stop; rm -rf "$work"' EXIT
fails=0
ok() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

serve() { # serve <site dir> [env assignments...]: starts the stand-in app on a free port, sets PORT
  local site=$1
  shift
  stop
  PORT=$((20000 + RANDOM % 20000))
  env "$@" PORT=$PORT node "$here/server.mjs" "$site" >"$work/server.log" 2>&1 &
  server=$!
  for _ in $(seq 1 50); do
    curl -fs "http://127.0.0.1:$PORT/openapi.json" >/dev/null 2>&1 && return 0
    sleep 0.2
  done
  echo "the stand-in app did not start:"; cat "$work/server.log"; exit 1
}

# The page as committed throws on the third click; the safe copy has that line removed.
cp -r "$here/site" "$work/throwing"
cp -r "$here/site" "$work/safe"
sed -i '/THROW-GUARD/d' "$work/safe/index.html"
if cmp -s "$here/site/index.html" "$work/safe/index.html"; then
  echo "FAIL the throw guard marker is gone from the page; the safe copy is the page itself"; exit 1
fi

random_user() { # random_user <minutes> [env...]: prints the driver's output, returns its status
  local minutes=$1
  shift
  env EXPLORE_BASE_URL="http://127.0.0.1:$PORT" EXPLORE_MINUTES="$minutes" EXPLORE_SEED=1 \
    EXPLORE_RESULTS="$work/results" "$@" node "$explore/random-user/run.mjs"
}

# --- random user on the throwing page ---
serve "$work/throwing"
status=0
random_user 4 >"$work/throwing.log" 2>&1 || status=$?
steps=$(sed -n '/^steps:/,/^replay:/p' "$work/throwing.log" | grep -E '^ +[0-9]+\. ' | sed -E 's/^ +[0-9]+\. //' || true)
expected=$'click button "Step one"\nclick button "Step two"\nclick button "Step three"'
if ((status == 1)) && [[ "$steps" == "$expected" ]]; then
  ok "the throwing page fails and shrinks to its three steps"
else
  fail "the throwing page fails (exit $status) and shrinks to its three steps; the run printed:"
  sed 's/^/     | /' "$work/throwing.log" | tail -25
fi
if grep -q '^EXPLORE FAILED: uncaught page error: the third step broke the page' "$work/throwing.log"; then
  ok "the failure names the page error"
else
  fail "the failure names the page error"
fi
if [[ -s "$work/results/trace.zip" ]] && python3 -I -c 'import sys, zipfile; sys.exit(0 if any(n.endswith(".trace") for n in zipfile.ZipFile(sys.argv[1]).namelist()) else 1)' "$work/results/trace.zip"; then
  ok "the shortest path's Playwright trace is kept"
else
  fail "the shortest path's Playwright trace is kept"
fi

# --- the printed command replays the failure ---
path=$(sed -n 's/^path: //p' "$work/throwing.log")
status=0
random_user 4 EXPLORE_REPLAY="$path" >"$work/replay.log" 2>&1 || status=$?
replayed=$(sed -n '/^steps:/,/^replay:/p' "$work/replay.log" | grep -E '^ +[0-9]+\. ' | sed -E 's/^ +[0-9]+\. //' || true)
if ((status == 1)) && [[ "$replayed" == "$expected" ]]; then
  ok "the printed path replays the same three steps"
else
  fail "the printed path replays the same three steps (exit $status)"
  sed 's/^/     | /' "$work/replay.log" | tail -15
fi

# --- random user on the page with the throw removed ---
serve "$work/safe"
status=0
random_user 1 >"$work/safe.log" 2>&1 || status=$?
if ((status == 0)); then ok "the page without the throw passes"; else
  fail "the page without the throw passes (exit $status)"; sed 's/^/     | /' "$work/safe.log" | tail -15
fi

# --- API fuzz ---
# Schemathesis keeps a crash cache in its working directory; running in the throwaway folder starts
# each run without one, as on the hosted runner, and leaves none in the working copy.
run_fuzz() ( cd "$work" && EXPLORE_OPENAPI_URL="http://127.0.0.1:$PORT/openapi.json" EXPLORE_API_BASE_URL="http://127.0.0.1:$PORT" EXPLORE_MINUTES=1 EXPLORE_SEED=1 EXPLORE_RESULTS="$work/fuzz" "$explore/api-fuzz/run.sh" )
serve "$work/safe" BUG=1
status=0
run_fuzz >"$work/fuzz-bug.log" 2>&1 || status=$?
if ((status != 0)) && grep -q 'GET /api/items/' "$work/fuzz-bug.log" && grep -qi 'server error' "$work/fuzz-bug.log"; then
  ok "the API fuzz fails on a 500 for a negative id"
else
  fail "the API fuzz fails on a 500 for a negative id (exit $status)"; sed 's/^/     | /' "$work/fuzz-bug.log" | tail -20
fi
serve "$work/safe"
status=0
run_fuzz >"$work/fuzz-ok.log" 2>&1 || status=$?
if ((status == 0)); then ok "the API fuzz passes on the same API without the 500"; else
  fail "the API fuzz passes on the same API without the 500 (exit $status)"; sed 's/^/     | /' "$work/fuzz-ok.log" | tail -20
fi
stop

# --- load: 20 requests per second on the read routes (explore/load/read-routes.js) ---
command -v k6 >/dev/null || { echo "FAIL k6 is not installed; the load cases need it"; exit 1; }
run_load() { # run_load <routes> <seconds>
  mkdir -p "$work/load"
  EXPLORE_BASE_URL="http://127.0.0.1:$PORT" EXPLORE_READ_ROUTES="$1" EXPLORE_LOAD_SECONDS="$2" EXPLORE_RESULTS="$work/load" \
    k6 run --quiet "$explore/load/read-routes.js"
}
serve "$work/safe" BUG=1
status=0
run_load $'/api/ping' 60 >"$work/load-ok.log" 2>&1 || status=$?
reached=$(sed -n 's/^load: reached \([0-9.]*\) requests per second.*/\1/p' "$work/load-ok.log")
if ((status == 0)) && [[ -n "$reached" ]] && awk -v r="$reached" 'BEGIN { exit !(r >= 19 && r <= 21) }'; then
  ok "the load step passes on a route that answers at once and prints the $reached requests per second it reached"
else
  fail "the load step passes on a route that answers at once (exit $status)"; sed 's/^/     | /' "$work/load-ok.log" | tail -15
fi
if grep -q '^## Read-route load' "$work/load/load-summary.md" 2>/dev/null; then ok "the load step writes its job summary"; else fail "the load step writes its job summary"; fi
status=0
run_load $'/api/ping\n/api/slow' 60 >"$work/load-slow.log" 2>&1 || status=$?
if ((status != 0)) && grep -q '^load: p95 .* FAILED' "$work/load-slow.log"; then
  ok "the load step fails when a route waits 1 s"
else
  fail "the load step fails when a route waits 1 s (exit $status)"; sed 's/^/     | /' "$work/load-slow.log" | tail -15
fi
status=0
run_load $'/api/items/-1' 10 >"$work/load-5xx.log" 2>&1 || status=$?
if ((status != 0)) && grep -q '^load: 5xx .* FAILED' "$work/load-5xx.log"; then
  ok "the load step fails when more than 0.5% of the answers are 5xx"
else
  fail "the load step fails on 5xx answers (exit $status)"; sed 's/^/     | /' "$work/load-5xx.log" | tail -15
fi
stop

# --- the guard against a deployed target ---
for url in http://localhost:8080 http://127.0.0.1:3000/openapi.json http://app.localhost:80 "http://[::1]:8080/x"; do
  if "$explore/local-only.sh" "$url" >/dev/null 2>&1; then ok "local-only accepts $url"; else fail "local-only accepts $url"; fi
done
for url in https://finance.example.com http://localhost.evil.example http://evil.example/localhost http://localhost@evil.example; do
  if "$explore/local-only.sh" "$url" >/dev/null 2>&1; then fail "local-only refuses $url"; else ok "local-only refuses $url"; fi
done

# --- the scrub ---
python3 - "$work/results-scrub" <<'PY'
import sys, zipfile, os
folder = sys.argv[1]
os.makedirs(folder)
with zipfile.ZipFile(os.path.join(folder, "trace.zip"), "w") as z:
    z.writestr("0-trace.trace", '{"headers":[{"name":"Cookie","value":"session=s3cr3t-cookie-value"}]}')
open(os.path.join(folder, "stack-errors.log"), "w").write("error: token=s3cr3t-cookie-value rejected\n")
open(os.path.join(folder, "secrets"), "w").write("s3cr3t-cookie-value\n")
PY
python3 -I "$explore/scrub.py" "$work/results-scrub" "$work/results-scrub/secrets"
if grep -rq 's3cr3t' "$work/results-scrub" || python3 -I -c 'import sys, zipfile; sys.exit(0 if b"s3cr3t" in zipfile.ZipFile(sys.argv[1]).read("0-trace.trace") else 1)' "$work/results-scrub/trace.zip"; then
  fail "the scrub removes the sign-in value from a trace and a log"
else
  ok "the scrub removes the sign-in value from a trace and a log"
fi

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
