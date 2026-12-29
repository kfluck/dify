#!/bin/bash
# Build local Dify images from this repository.
# plugin_daemon and sandbox have no Dockerfile here; pull those official images.

set -euo pipefail

# shellcheck source=common.sh
source "$(cd "$(dirname "$0")" && pwd)/common.sh"

cd "$REPO_ROOT"

API_DOCKERFILE="$LOCAL_DIR/Dockerfile.api"
python3 "$LOCAL_DIR/prepare-api-dockerfile.py" "$REPO_ROOT/api/Dockerfile" "$API_DOCKERFILE"
# BuildKit uses <dockerfile>.dockerignore; keep it aligned with the official API ignore rules.
cp "$REPO_ROOT/api/Dockerfile.dockerignore" "$API_DOCKERFILE.dockerignore"

echo "==> build dify-api:local"
docker build -f "$API_DOCKERFILE" -t dify-api:local .

echo "==> build dify-web:local"
docker build -f web/Dockerfile -t dify-web:local .

echo "==> build dify-agent-backend:local"
docker build -f dify-agent/Dockerfile -t dify-agent-backend:local .

echo "==> build dify-agent-local-sandbox:local"
docker build -f dify-agent-runtime/docker/Dockerfile -t dify-agent-local-sandbox:local .

echo "==> pull images without local Dockerfiles"
docker pull langgenius/dify-plugin-daemon:0.6.17-local
docker pull langgenius/dify-sandbox:0.2.15

echo "local images ready"
