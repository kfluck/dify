#!/bin/bash
# Build local Dify images.
# Run from the Dify repository root: bash build.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
bash docker/local/build.sh
