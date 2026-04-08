#!/usr/bin/env bash
# Bootstrap deploy/secrets/*.env from examples (no overwrite), then run Cloudflare tunnel stack.
# Usage: ./run-docker-compose.sh [docker compose args, e.g. -d]
set -eo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT_DIR"

SECRETS_DIR="$ROOT_DIR/deploy/secrets"
mkdir -p "$SECRETS_DIR"

copy_example_if_missing() {
  local name="$1"
  local dest="$SECRETS_DIR/${name}.env"
  local src="$SECRETS_DIR/${name}.env.example"
  if [[ ! -f "$src" ]]; then
    echo "error: missing $src" >&2
    exit 1
  fi
  if [[ ! -f "$dest" ]]; then
    cp "$src" "$dest"
    echo "Created $dest (edit with real values before relying on production)."
  fi
}

copy_example_if_missing telegram
copy_example_if_missing cloudflare
copy_example_if_missing app

warn_if_empty_var() {
  local file="$1"
  local key="$2"
  if [[ ! -f "$file" ]]; then
    return
  fi
  if ! grep -qE "^${key}=[^[:space:]#]+" "$file" 2>/dev/null; then
    echo "warning: $key is missing or empty in $file" >&2
  fi
}

warn_if_empty_var "$SECRETS_DIR/telegram.env" TELEGRAM_API_ID
warn_if_empty_var "$SECRETS_DIR/telegram.env" TELEGRAM_API_HASH
warn_if_empty_var "$SECRETS_DIR/cloudflare.env" TUNNEL_TOKEN
warn_if_empty_var "$SECRETS_DIR/app.env" BASE_URL

# Prefer `docker compose` (Compose V2 plugin). Without it, `docker compose -f …` is parsed as
# invalid top-level `docker -f …` on some installs → "unknown shorthand flag: 'f' in -f".
compose_bin=()
if docker compose version >/dev/null 2>&1; then
  compose_bin=(docker compose)
elif command -v docker-compose >/dev/null 2>&1; then
  compose_bin=(docker-compose)
else
  echo "error: Docker Compose not found. Install the Compose V2 plugin (e.g. Docker Desktop," >&2
  echo "  or package docker-compose-plugin) or the standalone docker-compose binary." >&2
  exit 1
fi

exec "${compose_bin[@]}" \
  -f "$ROOT_DIR/deploy/docker-compose.cloudflare.yml" \
  --env-file "$SECRETS_DIR/telegram.env" \
  --env-file "$SECRETS_DIR/app.env" \
  up --build "$@"
