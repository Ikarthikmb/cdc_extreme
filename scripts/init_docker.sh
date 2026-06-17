#!/usr/bin/env bash
# init_docker.sh — build the simulation image and drop into an interactive shell
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IMAGE=cdc_extreme

echo "==> Building Docker image: ${IMAGE}"
docker build -t "${IMAGE}" "${REPO_ROOT}"

echo ""
echo "==> Launching interactive container (repo mounted at /workspace)"
echo "    To run a simulation: make -C 01_two_ff_synchronizer/sim all"
echo ""
docker run -it --rm \
    -v "${REPO_ROOT}":/workspace \
    -w /workspace \
    "${IMAGE}" bash
