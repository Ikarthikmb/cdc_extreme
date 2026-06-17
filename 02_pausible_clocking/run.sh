#!/usr/bin/env bash
# run.sh — build Docker image and simulate CDC #02: Pausible Clocking
set -euo pipefail

DESIGN_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "${DESIGN_DIR}/.." && pwd)"
IMAGE=cdc_extreme

echo "==> Building Docker image (cached if unchanged)"
docker build -q -t "${IMAGE}" "${REPO_ROOT}"

mkdir -p "${DESIGN_DIR}/sim/output"
mkdir -p "${DESIGN_DIR}/work"

echo "==> Running simulation: $(basename "${DESIGN_DIR}")"
docker run --rm \
    -v "${REPO_ROOT}":/workspace \
    -w /workspace \
    "${IMAGE}" \
    make -C "$(basename "${DESIGN_DIR}")/sim" all \
    2>&1 | tee "${DESIGN_DIR}/work/output.log"

echo ""
echo "==> Log      : ${DESIGN_DIR}/work/output.log"
echo "==> Waveform : ${DESIGN_DIR}/sim/output/waves_pausible.vcd"
