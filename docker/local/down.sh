#!/bin/bash
# Stop the local Dify stack. Bind-mounted data under DIFY_DEPLOY_ROOT is kept.

set -euo pipefail

# shellcheck source=common.sh
source "$(cd "$(dirname "$0")" && pwd)/common.sh"

if [ ! -f "$DOCKER_DIR/.env" ]; then
  echo "missing docker/.env, run bash sync.sh from the Dify repository root first" >&2
  exit 1
fi

compose down --remove-orphans
