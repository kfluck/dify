#!/bin/bash
# Shared paths and compose invocation for the local Dify deploy.
# Callers run from the Dify repository root.

set -euo pipefail

LOCAL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOCKER_DIR="$(cd "$LOCAL_DIR/.." && pwd)"
REPO_ROOT="$(cd "$DOCKER_DIR/.." && pwd)"
COMPOSE_PROJECT="${COMPOSE_PROJECT:-dify}"
DIFY_DEPLOY_ROOT_RAW="${DIFY_DEPLOY_ROOT:-~/documents/container/server/dify}"

expand_home() {
  local raw="$1"
  local prefix='~/'
  case "$raw" in
    "~") printf '%s\n' "$HOME" ;;
    "~/"*) printf '%s/%s\n' "$HOME" "${raw#"$prefix"}" ;;
    *) printf '%s\n' "$raw" ;;
  esac
}

collapse_home() {
  local raw="$1"
  case "$raw" in
    "$HOME") printf '%s\n' "~" ;;
    "$HOME"/*) printf '~/%s\n' "${raw#"$HOME"/}" ;;
    *) printf '%s\n' "$raw" ;;
  esac
}

# Bind mounts need an expanded path; files and logs keep the ~/ form.
DIFY_DEPLOY_ROOT="$(expand_home "$DIFY_DEPLOY_ROOT_RAW")"
DIFY_DEPLOY_ROOT_RAW="$(collapse_home "$DIFY_DEPLOY_ROOT")"

compose() {
  # Override the ~/ value stored in .env; Compose bind mounts need an expanded path.
  export DIFY_DEPLOY_ROOT
  docker compose \
    --project-directory "$DOCKER_DIR" \
    -p "$COMPOSE_PROJECT" \
    --env-file "$DOCKER_DIR/.env" \
    -f "$DOCKER_DIR/docker-compose.yaml" \
    -f "$LOCAL_DIR/docker-compose.build.yaml" \
    -f "$LOCAL_DIR/docker-compose.mount.yaml" \
    "$@"
}
