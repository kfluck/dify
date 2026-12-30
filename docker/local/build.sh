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

# tiktoken encodings are architecture independent and survive `docker builder prune` here.
TIKTOKEN_CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/dify-local/tiktoken"
TIKTOKEN_IMAGE_CACHE_DIR=/app/api/.tiktoken_cache
# "<sha1 of URL> <sha256 of content>" for the gpt2 files pinned in tiktoken_ext/openai_public.py.
TIKTOKEN_FILES=(
  "6d1cbeee0f20b3d9449abfede4726ed8212e3aee 1ce1664773c50f3e0cc8842619a93edc4624525b728b188a9e0be33b7726adc5"
  "6c7ea1a7e38e3a7f062df639a5b80947f075ffe6 196139668be63f3b5d6574427317ae82f612a97c5d1cdaf36ed2256dbf636783"
)
tiktoken_tmp_dir=""
tiktoken_container=""
tiktoken_cache_usable=0

cleanup_tiktoken_tmp() {
  if [[ -n "$tiktoken_container" ]]; then
    docker rm -f "$tiktoken_container" >/dev/null || echo "warning: could not remove container $tiktoken_container" >&2
    tiktoken_container=""
  fi
  if [[ -n "$tiktoken_tmp_dir" ]]; then
    rm -rf "$tiktoken_tmp_dir" || echo "warning: could not remove $tiktoken_tmp_dir" >&2
    tiktoken_tmp_dir=""
  fi
}
trap cleanup_tiktoken_tmp EXIT

tiktoken_file_valid() {
  local file="$1" expected="$2" actual
  [[ -f "$file" && ! -L "$file" ]] || return 1
  actual="$(sha256sum < "$file")" || return 1
  [[ "${actual%% *}" == "$expected" ]]
}

tiktoken_cache_complete() {
  local entry name hash
  for entry in "${TIKTOKEN_FILES[@]}"; do
    read -r name hash <<< "$entry"
    tiktoken_file_valid "$TIKTOKEN_CACHE_DIR/$name" "$hash" || return 1
  done
}

store_tiktoken_files() {
  local entry name hash
  for entry in "${TIKTOKEN_FILES[@]}"; do
    read -r name hash <<< "$entry"
    if ! tiktoken_file_valid "$tiktoken_tmp_dir/$name" "$hash"; then
      echo "warning: tiktoken file $name in dify-api:local is missing or invalid" >&2
      continue
    fi
    # Rename within the same filesystem so an interrupted copy never leaves a partial file.
    chmod 644 "$tiktoken_tmp_dir/$name" || return 1
    mv -f "$tiktoken_tmp_dir/$name" "$TIKTOKEN_CACHE_DIR/$name" || return 1
  done
}

export_tiktoken_cache() {
  tiktoken_tmp_dir="$(mktemp -d "$TIKTOKEN_CACHE_DIR.XXXXXX")" || return 1
  tiktoken_container="$(docker create --pull=never dify-api:local)" || return 1
  docker cp "$tiktoken_container:$TIKTOKEN_IMAGE_CACHE_DIR/." "$tiktoken_tmp_dir/" || return 1
  store_tiktoken_files
}

# The cache is an optimization: on any failure the image build downloads the files itself.
sync_tiktoken_cache() {
  [[ "$tiktoken_cache_usable" == 1 ]] || return 0
  tiktoken_cache_complete && return 0
  docker image inspect dify-api:local >/dev/null 2>&1 || return 0
  if ! export_tiktoken_cache; then
    echo "warning: could not copy the tiktoken cache from dify-api:local" >&2
  fi
  cleanup_tiktoken_tmp
}

prepare_tiktoken_cache() {
  local entry name hash
  if ! mkdir -p "$TIKTOKEN_CACHE_DIR" || [[ ! -w "$TIKTOKEN_CACHE_DIR" ]]; then
    echo "warning: $TIKTOKEN_CACHE_DIR is not writable, building without a local tiktoken cache" >&2
    return 0
  fi
  TIKTOKEN_CACHE_DIR="$(cd "$TIKTOKEN_CACHE_DIR" && pwd)"
  tiktoken_cache_usable=1
  for entry in "${TIKTOKEN_FILES[@]}"; do
    read -r name hash <<< "$entry"
    if ! tiktoken_file_valid "$TIKTOKEN_CACHE_DIR/$name" "$hash" && ! rm -f "$TIKTOKEN_CACHE_DIR/$name"; then
      echo "warning: could not clean $TIKTOKEN_CACHE_DIR, building without a local tiktoken cache" >&2
      tiktoken_cache_usable=0
      return 0
    fi
  done
  sync_tiktoken_cache
}

prepare_tiktoken_cache
tiktoken_build_args=()
if [[ "$tiktoken_cache_usable" == 1 ]]; then
  tiktoken_build_args+=(--build-context "tiktoken-cache=$TIKTOKEN_CACHE_DIR")
fi

echo "==> build dify-api:local"
docker_build "${tiktoken_build_args[@]}" -f "$API_DOCKERFILE" -t dify-api:local .
sync_tiktoken_cache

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
