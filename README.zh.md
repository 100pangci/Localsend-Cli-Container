# LocalSend CLI 容器

<a name="project-top"></a>

<p align="center"><img src=".github/readme-banner.svg" width="100%" alt="Containers / LocalSend — Receive files on your LAN"></p>

<p align="center"><a href="README.md">English</a> · <strong>简体中文</strong></p>

<p align="center"><a href="#guide-4">快速开始</a> &nbsp; · &nbsp; <a href="#guide-5">使用方法</a> &nbsp; · &nbsp; <a href="#guide-6">配置</a></p>

在 podman 容器中运行官方 [LocalSend](https://github.com/localsend/localsend) CLI,作为局域网文件接收端。镜像在云端(GitHub Actions)预构建并推送至 Docker Hub,容器本身不在本地构建。



## 特性

- **host 网络** — 组播发现与 53317 端口直接在局域网内生效
- **多架构镜像** — 预构建 `linux/amd64` 与 `linux/arm64` 两个架构
- **配置持久化** — 设置存放在 `config/localsend-cli/config.toml`(对应容器内 `~/.config/localsend-cli`),重建/重启容器均保留
- **配对** — 每台设备按一次 `P` 配对,配对后永久自动接受
- **自动更新** — 自动解析 GitHub 最新 release,从 Docker Hub 拉取预构建镜像并重启容器(手动或 systemd 定时器)

## 依赖

- podman + podman-compose
- 宿主机 curl
- (可选)GitHub 无法直连时,通过 `HTTP_PROXY`/`HTTPS_PROXY` 指定代理

> **本项目是 podman,不是 docker。** 想用 Docker 运行,见下方 [Podman 与 Docker 的区别](#podman-与-docker-的区别)。

## Podman 与 Docker 的区别

本项目面向 **podman**(命令为 `podman compose`、`podman build`、`podman attach`)。如果使用 **Docker**,需要做以下改动:

1. **所有 `podman` 命令换成 `docker`**:
   - `podman compose up -d --force-recreate` → `docker compose up -d --force-recreate`
   - `podman attach localsend` → `docker attach localsend`
   - `podman image prune -f` → `docker image prune -f`
2. **删除 `docker-compose.yml` 中的 `userns_mode: keep-id`** — 这是 podman 专有配置。Docker 默认将容器内 UID 直接对应宿主 UID,宿主上属主为 UID 1000 的挂载目录,容器内 UID 1000 本就可写。其余配置原样保留。
3. **`build.sh` 只拉取,不构建。** 它解析最新 release 并从 Docker Hub 拉取预构建镜像(见 [自动更新](#自动更新))。用 Docker 时,执行等价的 `docker pull ywpc05/localsend-cli:<版本>` + `docker tag` + `docker compose up -d --force-recreate`,或直接 `sed -i 's/\bpodman\b/docker/g' build.sh` 转换脚本。
4. **`:z` 挂载选项**在非 SELinux 系统上无害,支持 SELinux 的 Docker 守护进程也可用,保留即可。
5. `Dockerfile`、`docker-compose.yml`、`.env.example` 和 systemd 单元完全兼容,无需改动。

<a name="guide-4"></a>

## 快速开始

```bash
cp .env.example .env        # 按需修改
bash build.sh              # 拉取最新预构建镜像并启动容器

# 每周自动更新(可选)
mkdir -p ~/.config/systemd/user
cp systemd/localsend-update.{service,timer} ~/.config/systemd/user/
# 若仓库不在 ~/localsend-cli-container,修改 service 中的 WorkingDirectory
systemctl --user daemon-reload
systemctl --user enable --now localsend-update.timer
loginctl enable-linger "$USER"   # 未登录时仍保持定时器运行
```

<a name="guide-5"></a>

## 使用方法

1. 局域网内的设备按别名(默认 `localsend-nas`)发现接收端,即可向其发送文件。
2. 新设备的首次请求需要人工确认,挂上 TUI:
   ```bash
   podman attach localsend
   ```
   按 `Y` 接受、`N` 拒绝或 `P` 接受并配对。配对后的设备以后自动接受。
3. 按 `Ctrl+P`、`Ctrl+Q` 脱离。

收到的文件存放在 `.env` 中 `LOCALSEND_DESTINATION` 指定的目录。

<a name="guide-6"></a>

## 配置

| 文件 | 作用 |
|---|---|
| `config/localsend-cli/config.toml` | 设置:`alias`、`port`、`destination`(容器内路径 `/downloads`)。修改后执行 `podman compose restart localsend` |
| `.env` | `LOCALSEND_DESTINATION`:宿主目录,挂载为容器内 `/downloads` |
| `config/localsend-cli/identity.pem`、`paired-v2.json` | 设备身份与配对列表,跨重建保留 |

## 自动更新

`build.sh` 通过 GitHub 的 latest-release 重定向(带重试和响应校验)获取最新 release 标签,与 `VERSION` 文件(本机状态,已 gitignore)比对。有新版本时**从 Docker Hub 拉取预构建镜像**(`ywpc05/localsend-cli`,由 GitHub Actions 构建)并重建容器,镜像从不本地构建。若 CI 还没构建好,则给出警告退出,下次运行自动重试。手动执行 `bash build.sh`,或安装 `systemd/` 下的用户单元(见 [快速开始](#快速开始)),由定时器每周自动执行。

## GitHub Actions 构建

仓库附带一个 [GitHub Actions workflow](.github/workflows/build-image.yml):每天 09:00 UTC 定时、相关文件 push 及手动触发时运行。它会解析 LocalSend 最新 release,先检查 Docker Hub 上该版本镜像是否已存在,只有发现**新版本**才构建并推送多架构镜像(`linux/amd64`、`linux/arm64`)到 `ywpc05/localsend-cli`,同时打 `latest` 和具体版本两个 tag。push 事件下始终重建。

任何装有 Docker 的机器都可以直接使用预构建镜像:

```bash
docker pull ywpc05/localsend-cli:latest
docker run -d --name localsend --network host \
  -v "$PWD/downloads:/downloads" \
  -v "$PWD/config:/home/localsend/.config" \
  ywpc05/localsend-cli:latest
```

注意 compose 文件里的 `userns_mode: keep-id` 是 podman 专有配置,用 Docker 时需去掉该键(见 [Podman 与 Docker 的区别](#podman-与-docker-的区别))。

## 注意事项

- 容器占用宿主 53317 端口。
- 镜像构建 `linux/amd64` 与 `linux/arm64` 两个架构(LocalSend 仅发布这两种 Linux CLI)。
- 接收端运行时,无法通过本容器向外部发送文件(端口冲突)。需要发送时,直接在宿主上运行 CLI 二进制。
- `VERSION`、`.env`、`config/` 为本机特有内容,已 gitignore;其余文件可提交。

## 目录结构

```
├── Dockerfile          # 多阶段构建;版本与架构在构建时选择(零硬编码)
├── docker-compose.yml # host 网络、keep-id 用户命名空间、持久化配置挂载
├── build.sh           # 检查最新 release → 拉取预构建镜像 → 重建容器
├── .env.example        # .env 模板(LOCALSEND_DESTINATION)
├── systemd/            # 可选的每周自动更新单元
│   ├── localsend-update.service
│   └── localsend-update.timer
├── .github/workflows/  # CI 镜像构建与语法检查
└── config/             # 持久化配置与配对数据(已 gitignore)
    └── localsend-cli/
        ├── config.toml
        ├── identity.pem
        └── paired-v2.json
```

---

<p align="center"><a href="https://github.com/100pangci">100pangci</a> &nbsp; · &nbsp; <a href="#project-top">↑ Localsend-Cli-Container</a></p>
