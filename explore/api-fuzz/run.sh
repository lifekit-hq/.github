#!/usr/bin/env bash
# The API fuzz of explore.yml: Schemathesis, pinned by hash in requirements.txt, in stateful mode
# against the app's OpenAPI document. A 5xx answer or an answer that breaks its schema fails the run.
#
#   EXPLORE_OPENAPI_URL=http://localhost:8080/openapi.json [EXPLORE_TOKEN_FILE=token] \
#   [EXPLORE_MINUTES=20] [EXPLORE_SEED=7] [EXPLORE_RESULTS=explore-results] explore/api-fuzz/run.sh
set -euo pipefail

here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
url=${EXPLORE_OPENAPI_URL:?set EXPLORE_OPENAPI_URL to the OpenAPI document}
minutes=${EXPLORE_MINUTES:-20}
seed=${EXPLORE_SEED:-1}
results=${EXPLORE_RESULTS:-explore-results}
mkdir -p "$results"

venv=$(mktemp -d)
trap 'rm -rf "$venv"' EXIT
python3 -m venv "$venv"
"$venv/bin/pip" install --quiet --require-hashes --no-deps -r "$here/requirements.txt"

args=(
  --checks "not_a_server_error,response_schema_conformance"
  --phases "examples,coverage,fuzzing,stateful"
  --seed "$seed"
  --max-time "$((minutes * 60))"
  --no-color
)
# The sign-in step's token, if it wrote one, goes in as a bearer header.
if [[ -n "${EXPLORE_TOKEN_FILE:-}" && -s "$EXPLORE_TOKEN_FILE" ]]; then
  args+=(-H "Authorization: Bearer $(tr -d '\n' <"$EXPLORE_TOKEN_FILE")")
fi
# A caller whose API is mounted under a path the document does not name sets EXPLORE_API_BASE_URL.
[[ -n "${EXPLORE_API_BASE_URL:-}" ]] && args+=(--url "$EXPLORE_API_BASE_URL")

status=0
"$venv/bin/schemathesis" run "$url" "${args[@]}" 2>&1 | tee "$results/api-fuzz.log" || status=$?
if ((status != 0)); then
  {
    echo "API FUZZ FAILED (seed $seed). Replay with the same seed:"
    echo "  EXPLORE_OPENAPI_URL=$url EXPLORE_SEED=$seed explore/api-fuzz/run.sh"
  } | tee -a "$results/api-fuzz.log"
fi
exit "$status"
