#!/bin/bash
# Sync runtime files, build local images, then start the Dify stack.

set -euo pipefail

LOCAL_DIR="$(cd "$(dirname "$0")" && pwd)"

bash "$LOCAL_DIR/sync.sh"
bash "$LOCAL_DIR/build.sh"

# shellcheck source=common.sh
source "$LOCAL_DIR/common.sh"

compose up -d --remove-orphans
compose ps --all
