# syntax=docker/dockerfile:1

# Builder: install deps (git required for github: dependencies), run webpack + copy_to_dist.sh
FROM node:22-bookworm-slim AS builder

WORKDIR /app

RUN apt-get update \
  && apt-get install -y --no-install-recommends git ca-certificates bash \
  && rm -rf /var/lib/apt/lists/*

COPY package.json package-lock.json ./
RUN npm ci

COPY . .

# Baked into the client bundle (see webpack EnvironmentPlugin). Pass at build time, e.g.:
#   docker build --build-arg TELEGRAM_API_ID=... --build-arg TELEGRAM_API_HASH=... \
#     --build-arg BASE_URL=https://your-domain.example/ .
ARG TELEGRAM_API_ID
ARG TELEGRAM_API_HASH
ARG BASE_URL
ARG APP_ENV=production
ARG TELEGRAM_WS_PROXY_HOST
ARG TELEGRAM_WS_PROXY_PORT
ARG TELEGRAM_WS_PROXY_PATH_PREFIX
ARG TELEGRAM_WS_PROXY_USE_DC_PATH
ARG TELEGRAM_WS_PROXY_TLS
ARG TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN

ENV TELEGRAM_API_ID=$TELEGRAM_API_ID \
    TELEGRAM_API_HASH=$TELEGRAM_API_HASH \
    BASE_URL=$BASE_URL \
    APP_ENV=$APP_ENV \
    NODE_ENV=production \
    TELEGRAM_WS_PROXY_HOST=$TELEGRAM_WS_PROXY_HOST \
    TELEGRAM_WS_PROXY_PORT=$TELEGRAM_WS_PROXY_PORT \
    TELEGRAM_WS_PROXY_PATH_PREFIX=$TELEGRAM_WS_PROXY_PATH_PREFIX \
    TELEGRAM_WS_PROXY_USE_DC_PATH=$TELEGRAM_WS_PROXY_USE_DC_PATH \
    TELEGRAM_WS_PROXY_TLS=$TELEGRAM_WS_PROXY_TLS \
    TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN=$TELEGRAM_WS_PROXY_USE_PAGE_ORIGIN

RUN npm run build:production

# Runtime: static files only
FROM nginx:stable-alpine AS runtime

COPY deploy/nginx.fargate.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /app/dist/ /usr/share/nginx/html/

EXPOSE 80
