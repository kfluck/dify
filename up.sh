#!/bin/bash
# Deploy the local Dify stack: sync, build, and start.
# Run from the Dify repository root: bash up.sh

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"
bash docker/local/up.sh
