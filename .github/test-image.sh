#!/usr/bin/env bash
# Runs every test against a built image: bash .github/test-image.sh IMAGE
set -euo pipefail
image=$1
cd "$(dirname "$0")/.."
trap 'docker rm -f latexdiff-test-api latexdiff-test-smoke >/dev/null 2>&1 || true' EXIT

for t in qa/test_security_limits.py qa/run_security_suite.py qa/test_regressions.py qa/test_multifile.py; do
  echo "== $t"
  docker run --rm --privileged -e ENABLE_MULTIFILE=1 -e PLANTED_TEST_VALUE=planted-value-123 \
    -v "$PWD":/src:ro -w /src --entrypoint python3 "$image" "$t"
done

wait_for() {
  for _ in $(seq 30); do curl -sf "$1/health" >/dev/null && return; sleep 1; done
  echo "no answer from $1"; exit 1
}

echo "== qa/api_checks.py"
docker run -d --name latexdiff-test-api --privileged -e ENABLE_MULTIFILE=1 -p 127.0.0.1:8090:8080 "$image" >/dev/null
wait_for http://127.0.0.1:8090
python3 qa/api_checks.py http://127.0.0.1:8090 latexdiff-test-api

# A second server: the first has used most of its 10 diffs a minute.
echo "== test.sh"
docker run -d --name latexdiff-test-smoke -p 127.0.0.1:8091:8080 "$image" >/dev/null
wait_for http://127.0.0.1:8091
bash test.sh http://127.0.0.1:8091
