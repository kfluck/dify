#!/bin/bash
# Start the local Dify stack from existing images. Does not rebuild.

set -euo pipefail

LOCAL_DIR="$(cd "$(dirname "$0")" && pwd)"

require_image() {
  local image="$1"
  if ! docker image inspect "$image" >/dev/null 2>&1; then
    echo "missing image $image, run bash up.sh or bash build.sh from the Dify repository root first" >&2
    exit 1
  fi
}

require_image dify-api:local
require_image dify-web:local
require_image dify-agent-backend:local
require_image dify-agent-local-sandbox:local

bash "$LOCAL_DIR/sync.sh"

# shellcheck source=common.sh
source "$LOCAL_DIR/common.sh"

compose up -d --remove-orphans --no-build
compose ps --all
