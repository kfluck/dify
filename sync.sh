#!/bin/bash
# Prepare runtime files for the local Dify deploy.
# Run from the Dify repository root: bash sync.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
bash docker/local/sync.sh
