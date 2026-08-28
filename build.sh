#!/bin/bash
# LocalSend CLI auto-update: resolve the latest GitHub release, then pull the
# pre-built image from Docker Hub (built by GitHub Actions) and recreate the
# container when a new version is available. Falls back to a local build only
# if the pre-built image is not available yet.
# Scheduled via the systemd user timer (localsend-update.timer, Monday 04:00);
# run manually with: bash build.sh
# First use: podman attach localsend, press P on an incoming request to pair a
# device (paired devices are auto-accepted afterwards).
# If a proxy is required to reach GitHub, set HTTP_PROXY/HTTPS_PROXY (e.g. in
# the systemd service unit).

set -euo pipefail

cd "$(dirname "$0")"

LATEST=$(curl -sf https://api.github.com/repos/localsend/localsend/releases/latest \
    | python3 -c "import json,sys; print(json.load(sys.stdin)['tag_name'])") \
    || { echo "[FAIL] Could not resolve the latest release (proxy/network?)"; exit 1; }
CURRENT=$(cat VERSION 2>/dev/null || echo none)

if [ "$LATEST" = "$CURRENT" ]; then
    echo "[OK] LocalSend CLI $CURRENT is up to date"
    exit 0
fi

echo "[UPDATE] $CURRENT -> $LATEST"

# Prefer the image pre-built by GitHub Actions (ywpc05/localsend-cli)
if podman pull docker.io/ywpc05/localsend-cli:"$LATEST"; then
    podman tag docker.io/ywpc05/localsend-cli:"$LATEST" localsend-cli:latest
    echo "$LATEST" > VERSION
elif podman build --network=host --build-arg VERSION="$LATEST" -t localsend-cli:latest .; then
    echo "[WARN] Pre-built image not available yet, built locally"
    echo "$LATEST" > VERSION
else
    echo "[WARN] Pre-built image not available yet and local build failed, will retry on next run"
    exit 1
fi

# Important: unset proxy env before recreating the container, otherwise a dead
# address (e.g. 127.0.0.1:1145) is baked into the new container's environment.
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy
podman compose up -d --force-recreate || exit 1

echo "[DONE] LocalSend CLI updated to $LATEST. Clean up old images with:"
echo "  podman image prune -f"