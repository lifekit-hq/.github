#!/usr/bin/env bash
# Self-test for lighthouse.yml's driver (the intent of LIHG-88's page-api-numbers part): a page that
# meets U4's targets passes; the same page with a three-second main-thread block fails the floor
# kept at today's number; the block with no floor only warns (U4 is a new item); a page that answers
# noindex is not read for SEO; a floor lower than the base branch's fails, a higher one passes.
#
#   tests/lighthouse/run.sh     needs node 22 and Chrome (CHROME_PATH names it where it is not on the path);
#                               npm ci --prefix lighthouse installs the driver
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
driver="$here/../../lighthouse/run.mjs"
work=$(mktemp -d)
server=
trap 'if [[ -n "$server" ]]; then kill "$server" 2>/dev/null || true; fi; rm -rf "$work"' EXIT
fails=0
ok() { echo "ok   $1"; }
fail() { echo "FAIL $1"; fails=$((fails + 1)); }

PORT=$((20000 + RANDOM % 20000))
PORT=$PORT node "$here/server.mjs" "$here/site" >"$work/server.log" 2>&1 &
server=$!
for _ in $(seq 1 50); do
  curl -fs "http://127.0.0.1:$PORT/" >/dev/null 2>&1 && break
  sleep 0.2
done

# lighthouse <name> <rc json or empty> <base rc json or empty> <pages> [noindex pages]: runs the driver, leaves its output in $work/<name>.log and its status in $status
lighthouse() {
  local name=$1 rc=$2 base=$3 pages=$4 noindex=${5:-}
  rm -f "$work/rc.json" "$work/base.json"
  [[ -z "$rc" ]] || printf '%s' "$rc" >"$work/rc.json"
  [[ -z "$base" ]] || printf '%s' "$base" >"$work/base.json"
  status=0
  LIGHTHOUSE_BASE_URL="http://127.0.0.1:$PORT" LIGHTHOUSE_RUNS="${RUNS:-3}" LIGHTHOUSE_PAGES="$pages" LIGHTHOUSE_NOINDEX_PAGES="$noindex" \
    LIGHTHOUSE_RC="$work/rc.json" LIGHTHOUSE_BASE_RC="$work/base.json" LIGHTHOUSE_RESULTS="$work/results" \
    node "$driver" >"$work/$name.log" 2>&1 || status=$?
}
show() { sed 's/^/     | /' "$work/$1.log" | tail -40; }

lighthouse good "" "" "/"
# Accessibility and SEO of the page do not move with the host's load, so they carry the reading; its
# Performance and TBT do, and only warn here.
if ((status == 0)) && grep -qE '^[|] .[/]. [|] Accessibility [|] 100 .*meets the target' "$work/good.log" && grep -qE '^[|] .[/]. [|] SEO [|] 100 .*meets the target' "$work/good.log" && grep -q 'mobile' "$work/good.log"; then
  ok "a page that meets the targets passes"
else fail "a page that meets the targets passes (exit $status)"; show good; fi

floor_today='{"floors":{"/blocked.html":{"performance":90,"tbt":300}}}'
lighthouse blocked "$floor_today" "" "/blocked.html"
if ((status == 1)) && grep -q '^::error title=U4::/blocked.html TBT is .* ms, below its floor 300 ms' "$work/blocked.log"; then
  ok "a three-second main-thread block fails the floor kept at today's number"
else fail "a three-second main-thread block fails the floor (exit $status)"; show blocked; fi

lighthouse blocked-no-floor "" "" "/blocked.html"
if ((status == 0)) && grep -q '^::warning title=U4 (new)::/blocked.html TBT is' "$work/blocked-no-floor.log" && grep -q '"floors"' "$work/blocked-no-floor.log"; then
  ok "the same block with no floor only warns and prints the floor to commit"
else fail "the same block with no floor only warns (exit $status)"; show blocked-no-floor; fi

lighthouse noindex "" "" $'/\n/signed-in.html' "/signed-in.html"
if ((status == 0)) && ! grep -q '/signed-in.html. | SEO' "$work/noindex.log" && grep -q '/signed-in.html. | Performance' "$work/noindex.log"; then
  ok "a page that answers noindex is read for everything but SEO"
else fail "a page that answers noindex is read for everything but SEO (exit $status)"; show noindex; fi

base='{"floors":{"/blocked.html":{"performance":50,"tbt":3000}}}'
RUNS=1 lighthouse lowered '{"floors":{"/blocked.html":{"performance":40,"tbt":3000}}}' "$base" "/"
if ((status == 1)) && grep -q '^::error title=U4::the floor /blocked.html Performance went from 50 to 40; a floor only rises' "$work/lowered.log"; then
  ok "a floor lower than the base branch's fails"
else fail "a floor lower than the base branch's fails (exit $status)"; show lowered; fi
RUNS=1 lighthouse raised '{"floors":{"/blocked.html":{"performance":60,"tbt":2500}}}' "$base" "/"
if ((status == 0)); then ok "a floor that rose passes"; else fail "a floor that rose passes (exit $status)"; show raised; fi

((fails == 0)) || { echo "$fails case(s) failed"; exit 1; }
