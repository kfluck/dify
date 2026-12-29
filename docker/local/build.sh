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

# Build RUN steps do not inherit the daemon proxy. Pass the current environment
# through so package downloads can leave the container network.
proxy_build_args=()
for proxy_var in HTTP_PROXY HTTPS_PROXY NO_PROXY http_proxy https_proxy no_proxy; do
  if [[ -n "${!proxy_var:-}" ]]; then
    proxy_build_args+=(--build-arg "${proxy_var}=${!proxy_var}")
  fi
done

docker_build() {
  docker build "${proxy_build_args[@]}" "$@"
}

echo "==> build dify-api:local"
docker_build -f "$API_DOCKERFILE" -t dify-api:local .

echo "==> build dify-web:local"
docker_build -f web/Dockerfile -t dify-web:local .

echo "==> build dify-agent-backend:local"
docker_build -f dify-agent/Dockerfile -t dify-agent-backend:local .

echo "==> build dify-agent-local-sandbox:local"
docker_build -f dify-agent-runtime/docker/Dockerfile -t dify-agent-local-sandbox:local .

echo "==> pull images without local Dockerfiles"
docker pull langgenius/dify-plugin-daemon:0.6.17-local
docker pull langgenius/dify-sandbox:0.2.15

echo "local images ready"
