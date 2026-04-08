# Commands cheat sheet — localhost

Repo root. API id/hash: [my.telegram.org](https://my.telegram.org).

The **Docker** image serves the SPA and the **MTProto reverse proxy on the same port**: **80** in the container → **8080** on the host (`-p 8080:80`).

| Mode | URL |
|------|-----|
| Webpack dev (no in-image proxy) | http://localhost:1234/ |
| Docker (static + `/tg/` MTProto proxy) | http://localhost:8080/ (or http://127.0.0.1:8080/) |

### Why WebSocket to “your” nginx failed before

If the bundle used **`TELEGRAM_WS_PROXY_HOST=127.0.0.1`** but you opened **`http://localhost:8080/`**, the page origin is **`localhost`** while the socket targeted **`127.0.0.1`**. Browsers treat that as a **different host** for WebSockets / CSP.

**Fix:** set **`TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN=1`**. GramJS then takes **host, port, and http/https** from the **worker script URL** (same as the page you loaded). CSP can rely on **`'self'`**; you do not need `HOST`/`PORT`/`TLS` for the typical Docker case.

---

## 1. Dev server only (no proxy)

```bash
TELEGRAM_API_ID=...
TELEGRAM_API_HASH=...
BASE_URL=http://localhost:1234/
```

```bash
npm ci && npm run dev
```

Open **http://localhost:1234/**

---

## 2. Docker: app + MTProto proxy (recommended)

`deploy/nginx.fargate.conf` serves static files and proxies **`/tg/…`** to Telegram on the **same** `listen 80`.

**Build** (page-origin proxy — works for both `localhost` and `127.0.0.1`)

```bash
docker build \
  --build-arg TELEGRAM_API_ID="$TELEGRAM_API_ID" \
  --build-arg TELEGRAM_API_HASH="$TELEGRAM_API_HASH" \
  --build-arg BASE_URL="http://localhost:8080/" \
  --build-arg TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN=1 \
  --build-arg TELEGRAM_WS_PROXY_PATH_PREFIX=/tg \
  --build-arg TELEGRAM_WS_PROXY_USE_DC_PATH=1 \
  -t telegram-tt:local .

docker run --rm -p 8080:80 telegram-tt:local
```

Open **http://localhost:8080/** or **http://127.0.0.1:8080/** — MTProto should use the same host and port.

**Legacy build** (fixed `127.0.0.1` in the bundle — only if you always open **http://127.0.0.1:8080/**, not `localhost`)

```bash
docker build \
  --build-arg TELEGRAM_API_ID="$TELEGRAM_API_ID" \
  --build-arg TELEGRAM_API_HASH="$TELEGRAM_API_HASH" \
  --build-arg BASE_URL="http://localhost:8080/" \
  --build-arg TELEGRAM_WS_PROXY_HOST=127.0.0.1 \
  --build-arg TELEGRAM_WS_PROXY_PORT=8080 \
  --build-arg TELEGRAM_WS_PROXY_TLS=0 \
  --build-arg TELEGRAM_WS_PROXY_PATH_PREFIX=/tg \
  --build-arg TELEGRAM_WS_PROXY_USE_DC_PATH=1 \
  -t telegram-tt:local .
```

CSP now also whitelists **`localhost`** when **`HOST=127.0.0.1`** (and the reverse), but **page origin** mode is still safer.

**Minimal Docker** (no proxy — client uses `zws*.web.telegram.org` directly)

```bash
docker build \
  --build-arg TELEGRAM_API_ID="$TELEGRAM_API_ID" \
  --build-arg TELEGRAM_API_HASH="$TELEGRAM_API_HASH" \
  --build-arg BASE_URL="http://localhost:8080/" \
  -t telegram-tt:local .

docker run --rm -p 8080:80 telegram-tt:local
```

- Health: `curl -sSf http://localhost:8080/health`

---

## MTProto proxy env (build-time)

| Variable | Role |
|----------|------|
| **`TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN=1`** | **Recommended:** proxy host/port/TLS = worker URL (matches `localhost` vs `127.0.0.1`). |
| `TELEGRAM_WS_PROXY_HOST` | Fixed host when not using page origin (or fallback if the worker URL is `blob:`). |
| `TELEGRAM_WS_PROXY_PORT` | Fixed port when not using page origin. |
| `TELEGRAM_WS_PROXY_TLS` | `1`/`0` when not using page origin. |
| `TELEGRAM_WS_PROXY_PATH_PREFIX` | e.g. **`/tg`** (must match nginx). |
| `TELEGRAM_WS_PROXY_USE_DC_PATH` | **`1`** → `/tg/dc/<n>/apiws` paths. |

Logic: `src/util/telegramWsProxyEnv.ts`, `getDC` in `src/lib/gramjs/Utils.ts`.

Host port **8080** = `docker run -p 8080:80`. For port **80** on the machine: `-p 80:80` and open `http://localhost/` (page origin picks port 80).

More nginx examples: `deploy/nginx.telegram-ws-proxy.example.conf`.

---

## Cloudflare Zero Trust (tunnel sketch)

`deploy/docker-compose.cloudflare.yml` runs **`web`** and **`cloudflared`**. In the tunnel’s public hostname, point the service to **`http://web:80`**.

**Secrets (recommended split):** copy `deploy/secrets/*.example` → `deploy/secrets/*.env` — Telegram id/hash for the **build**, `TUNNEL_TOKEN` only in **`cloudflare.env`** (loaded by `env_file`, not baked into the image). Details: `deploy/secrets/README.md`.

```bash
./run-docker-compose.sh
```

(Same as `docker compose -f deploy/docker-compose.cloudflare.yml --env-file deploy/secrets/telegram.env --env-file deploy/secrets/app.env up --build`; the script also copies `deploy/secrets/*.example` → `*.env` when missing.)

**Image tag `telegram-tt:cloudflare`:** `deploy/docker-compose.cloudflare.yml` sets `image: telegram-tt:cloudflare` on the `web` service, so **`docker compose ... build`** (or **`up --build`**) tags the built image as **`telegram-tt:cloudflare`**.

**Standalone build** (same build-args as Compose; load secrets from `deploy/secrets` so `BASE_URL` is your public URL):

```bash
set -a && source deploy/secrets/telegram.env && source deploy/secrets/app.env && set +a

docker build \
  --build-arg TELEGRAM_API_ID="$TELEGRAM_API_ID" \
  --build-arg TELEGRAM_API_HASH="$TELEGRAM_API_HASH" \
  --build-arg BASE_URL="$BASE_URL" \
  --build-arg APP_ENV="${APP_ENV:-production}" \
  --build-arg TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN="${TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN:-1}" \
  --build-arg TELEGRAM_WS_PROXY_PATH_PREFIX="${TELEGRAM_WS_PROXY_PATH_PREFIX:-/tg}" \
  --build-arg TELEGRAM_WS_PROXY_USE_DC_PATH="${TELEGRAM_WS_PROXY_USE_DC_PATH:-1}" \
  --build-arg TELEGRAM_WS_PROXY_HOST="${TELEGRAM_WS_PROXY_HOST:-}" \
  --build-arg TELEGRAM_WS_PROXY_PORT="${TELEGRAM_WS_PROXY_PORT:-}" \
  --build-arg TELEGRAM_WS_PROXY_TLS="${TELEGRAM_WS_PROXY_TLS:-}" \
  -t telegram-tt:cloudflare .
```

**One file:** `deploy/.env.cloudflare.example` → `deploy/.env.cloudflare` and `docker compose ... --env-file deploy/.env.cloudflare up --build` — then add `env_file: ./.env.cloudflare` under `cloudflared` or duplicate `TUNNEL_TOKEN` into `secrets/cloudflare.env` (see README).
