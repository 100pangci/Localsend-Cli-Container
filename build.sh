#!/bin/bash
# LocalSend CLI auto-update: resolve the latest GitHub release, pull the
# pre-built image from Docker Hub (built by GitHub Actions) and recreate the
# container when a new version is available. Images are never built locally.
# Scheduled via the systemd user timer (localsend-update.timer, Monday 04:00);
# run manually with: bash build.sh
# First use: podman attach localsend, press P on an incoming request to pair a
# device (paired devices are auto-accepted afterwards).
# If a proxy is required to reach GitHub, set HTTP_PROXY/HTTPS_PROXY (e.g. in
# the systemd service unit).

set -euo pipefail

cd "$(dirname "$0")"

if ! RELEASE_URL=$(curl \
    --fail \
    --location \
    --silent \
    --show-error \
    --retry 5 \
    --retry-all-errors \
    --retry-delay 2 \
    --retry-max-time 60 \
    --connect-timeout 10 \
    --max-time 30 \
    --output /dev/null \
    --write-out '%{url_effective}' \
    https://github.com/localsend/localsend/releases/latest); then
    echo "[FAIL] Could not resolve the latest release; check the GitHub/network/proxy error above." >&2
    exit 1
fi

case "$RELEASE_URL" in
    https://github.com/localsend/localsend/releases/tag/*) ;;
    *)
        echo "[FAIL] Unexpected latest-release URL: $RELEASE_URL" >&2
        exit 1
        ;;
esac

LATEST="${RELEASE_URL##*/}"
if [[ ! "$LATEST" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$ ]]; then
    echo "[FAIL] Invalid Docker image tag from latest-release URL: $LATEST" >&2
    exit 1
fi
CURRENT=$(cat VERSION 2>/dev/null || echo none)

if [ "$LATEST" = "$CURRENT" ]; then
    echo "[OK] LocalSend CLI $CURRENT is up to date"
    exit 0
fi

echo "[UPDATE] $CURRENT -> $LATEST"

# Pull the pre-built image from Docker Hub (built by GitHub Actions)
podman pull docker.io/ywpc05/localsend-cli:"$LATEST" || {
    echo "[WARN] Version $LATEST not built by CI yet, will retry on next run"
    exit 1
}
podman tag docker.io/ywpc05/localsend-cli:"$LATEST" localsend-cli:latest

echo "$LATEST" > VERSION

# Important: unset proxy env before recreating the container, otherwise a dead
# address (e.g. 127.0.0.1:1145) is baked into the new container's environment.
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy
podman compose up -d --force-recreate || exit 1

echo "[DONE] LocalSend CLI updated to $LATEST. Clean up old images with:"
echo "  podman image prune -f"
