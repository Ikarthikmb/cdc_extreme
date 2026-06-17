#!/usr/bin/env bash
# run_all.sh — build Docker image once, then run every design's run.sh in sequence
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=cdc_extreme

echo "==> Building Docker image"
docker build -t "${IMAGE}" "${REPO_ROOT}"

PASS=0; FAIL=0

for run_script in "${REPO_ROOT}"/[0-9][0-9]_*/run.sh; do
    name="$(basename "$(dirname "${run_script}")")"
    echo ""
    echo "======================================================"
    echo " Simulating: ${name}"
    echo "======================================================"

    if bash "${run_script}"; then
        echo "  => PASS: ${name}"
        PASS=$((PASS + 1))
    else
        echo "  => FAIL: ${name}"
        FAIL=$((FAIL + 1))
    fi
done

echo ""
echo "======================================================"
echo " All done — PASS: ${PASS}  FAIL: ${FAIL}"
echo " Logs and waveforms are in each design's sim/output/"
echo "======================================================"

[[ ${FAIL} -eq 0 ]]
