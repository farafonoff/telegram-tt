# Secrets for Docker Compose (Cloudflare tunnel stack)

Do **not** commit real `*.env` files here. Copy the `*.example` files and fill in values.

| File | Used by | Contents |
|------|---------|----------|
| `telegram.env` | **`web` image build** (webpack bakes API id/hash) | `TELEGRAM_API_ID`, `TELEGRAM_API_HASH` |
| `cloudflare.env` | **`cloudflared` container** at runtime | `TUNNEL_TOKEN` |
| `app.env` | **Compose variable substitution** (build args) | `BASE_URL`, optional `TELEGRAM_WS_PROXY_*` overrides |

## Run

From the **repository root**:

```bash
./run-docker-compose.sh
```

Detached: `./run-docker-compose.sh -d`. The script creates missing `deploy/secrets/*.env` files from `*.example` (it does not overwrite existing files).

Requires **Docker Compose**: the script uses `docker compose` when available, otherwise `docker-compose` (standalone). If you only have the legacy `docker` CLI without the Compose plugin, install [Compose](https://docs.docker.com/compose/install/) or you may see `unknown shorthand flag: 'f' in -f` when running `docker compose …` manually.

Manual equivalent:

```bash
docker compose \
  -f deploy/docker-compose.cloudflare.yml \
  --env-file deploy/secrets/telegram.env \
  --env-file deploy/secrets/app.env \
  up --build
```

`cloudflared` loads **`deploy/secrets/cloudflare.env`** automatically via `env_file` in the compose file (no need to pass it to `--env-file` unless you prefer one combined file).

## One file instead of three

You can keep a single gitignored file (e.g. `deploy/.env.cloudflare`) and pass it twice if you want everything in one place:

```bash
docker compose -f deploy/docker-compose.cloudflare.yml \
  --env-file deploy/.env.cloudflare \
  up --build
```

For that case, `cloudflared` still needs `TUNNEL_TOKEN` — either duplicate it in the same file (works) or add `env_file: ../.env.cloudflare` to `cloudflared` (adjust path).

## Optional: Cloudflare API token

Automating tunnels (Terraform, API) uses a **Cloudflare API token**, not `TUNNEL_TOKEN`. It is **not** needed for `cloudflared run`. Store it in your CI or IaC vault, not in this compose stack.
