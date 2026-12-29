#!/bin/bash
# Prepare ~/documents/container/server/dify and docker/.env.
# Does not build images or start containers.

set -euo pipefail

# shellcheck source=common.sh
source "$(cd "$(dirname "$0")" && pwd)/common.sh"

mkdir -p \
  "$DIFY_DEPLOY_ROOT/volumes/app/storage" \
  "$DIFY_DEPLOY_ROOT/volumes/plugin_daemon" \
  "$DIFY_DEPLOY_ROOT/volumes/db/data" \
  "$DIFY_DEPLOY_ROOT/volumes/redis/data" \
  "$DIFY_DEPLOY_ROOT/volumes/sandbox/dependencies" \
  "$DIFY_DEPLOY_ROOT/volumes/sandbox/conf" \
  "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/home" \
  "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/workspace" \
  "$DIFY_DEPLOY_ROOT/volumes/weaviate" \
  "$DIFY_DEPLOY_ROOT/volumes/certbot/conf/live" \
  "$DIFY_DEPLOY_ROOT/volumes/certbot/www" \
  "$DIFY_DEPLOY_ROOT/volumes/certbot/logs" \
  "$DIFY_DEPLOY_ROOT/nginx" \
  "$DIFY_DEPLOY_ROOT/ssrf_proxy"

# local_sandbox runs as dify (1000:1000); bind mounts created by the host user must match.
if [ "$(id -u)" -eq 0 ]; then
  chown -R 1000:1000 \
    "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/home" \
    "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/workspace"
else
  sudo chown -R 1000:1000 \
    "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/home" \
    "$DIFY_DEPLOY_ROOT/volumes/local_sandbox/workspace"
fi

cp -a "$DOCKER_DIR/nginx/." "$DIFY_DEPLOY_ROOT/nginx/"
cp -a "$DOCKER_DIR/ssrf_proxy/squid-agent.conf.template" \
  "$DOCKER_DIR/ssrf_proxy/squid-common.conf.template" \
  "$DOCKER_DIR/ssrf_proxy/squid.conf.template" \
  "$DOCKER_DIR/ssrf_proxy/docker-agent-entrypoint.sh" \
  "$DOCKER_DIR/ssrf_proxy/docker-entrypoint.sh" \
  "$DIFY_DEPLOY_ROOT/ssrf_proxy/"
cp -a "$DOCKER_DIR/volumes/sandbox/conf/." "$DIFY_DEPLOY_ROOT/volumes/sandbox/conf/"

ENV_FILE="$DIFY_DEPLOY_ROOT/.env"
if [ ! -f "$ENV_FILE" ]; then
  cp "$DOCKER_DIR/.env.example" "$ENV_FILE"
fi

python3 - "$ENV_FILE" "$DIFY_DEPLOY_ROOT_RAW" <<'PY'
import os
import secrets
import sys
from pathlib import Path

env_path = Path(sys.argv[1])
deploy_root = sys.argv[2]
text = env_path.read_text()
lines = text.splitlines()
values = {}
order = []
for raw in lines:
    if not raw.strip() or raw.lstrip().startswith("#") or "=" not in raw:
        order.append(("raw", raw))
        continue
    key, value = raw.split("=", 1)
    values[key] = value
    order.append(("key", key))

token = values.get("DIFY_AGENT_LOCAL_SANDBOX_AUTH_TOKEN", "").strip()
if not token:
    values["DIFY_AGENT_LOCAL_SANDBOX_AUTH_TOKEN"] = secrets.token_hex(32)
    if "DIFY_AGENT_LOCAL_SANDBOX_AUTH_TOKEN" not in {item[1] for item in order if item[0] == "key"}:
        order.append(("key", "DIFY_AGENT_LOCAL_SANDBOX_AUTH_TOKEN"))

values["DIFY_DEPLOY_ROOT"] = deploy_root
if "DIFY_DEPLOY_ROOT" not in {item[1] for item in order if item[0] == "key"}:
    order.append(("key", "DIFY_DEPLOY_ROOT"))

if not values.get("COMPOSE_PROFILES", "").strip():
    values["COMPOSE_PROFILES"] = "weaviate,postgresql,collaboration"
    if "COMPOSE_PROFILES" not in {item[1] for item in order if item[0] == "key"}:
        order.append(("key", "COMPOSE_PROFILES"))

out = []
seen = set()
for kind, item in order:
    if kind == "raw":
        out.append(item)
        continue
    if item in seen:
        continue
    seen.add(item)
    out.append(f"{item}={values[item]}")

env_path.write_text("\n".join(out) + "\n")
os.chmod(env_path, 0o600)
PY

cp "$ENV_FILE" "$DOCKER_DIR/.env"
chmod 600 "$DOCKER_DIR/.env"

echo "synced deploy root: $DIFY_DEPLOY_ROOT_RAW"
