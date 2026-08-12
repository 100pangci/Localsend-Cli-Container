#!/bin/bash
# LocalSend CLI 自动更新:从 GitHub 最新 release 动态解析版本,有新版则重建镜像并重启容器
# 定时:systemd user timer(localsend-update.timer,每周一 04:00);手动:bash update.sh
# 首次使用:podman attach localsend 看到新设备请求时按 P(配对),该设备以后自动接受
# 需要代理访问 GitHub 时,请设置 HTTP_PROXY/HTTPS_PROXY 环境变量(或在 systemd service 中配置)

set -euo pipefail

cd "$(dirname "$0")"

LATEST=$(curl -sf https://api.github.com/repos/localsend/localsend/releases/latest \
    | python3 -c "import json,sys; print(json.load(sys.stdin)['tag_name'])") \
    || { echo "[失败] 获取最新版本失败(代理/网络?)"; exit 1; }
CURRENT=$(cat VERSION 2>/dev/null || echo none)

if [ "$LATEST" = "$CURRENT" ]; then
    echo "[最新] LocalSend CLI $CURRENT"
    exit 0
fi

echo "[更新] $CURRENT -> $LATEST,开始构建镜像..."
podman build --network=host --build-arg VERSION="$LATEST" -t localsend-cli:latest . || exit 1
echo "$LATEST" > VERSION

# 关键:重建容器前必须清掉代理 env,否则死地址(如 127.0.0.1:1145)会被烘焙进新容器
unset HTTP_PROXY HTTPS_PROXY http_proxy https_proxy NO_PROXY no_proxy
podman compose up -d --force-recreate || exit 1

echo "[完成] LocalSend CLI 已更新至 $LATEST;旧镜像可手动清理:"
echo "  podman image prune -f"
