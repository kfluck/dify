#!/bin/bash
# Stop the local Dify stack and keep mounted data.
# Run from the Dify repository root: bash down.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
bash docker/local/down.sh
