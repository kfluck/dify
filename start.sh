#!/bin/bash
# Start the local Dify stack from existing images.
# Run from the Dify repository root: bash start.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
bash docker/local/start.sh
