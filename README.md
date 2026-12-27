# LocalSend CLI Container

<a name="project-top"></a>

<p align="center"><img src=".github/readme-banner.svg" width="100%" alt="Containers / LocalSend — Receive files on your LAN"></p>

<p align="center"><strong>English</strong> · <a href="README.zh.md">简体中文</a></p>

<p align="center"><a href="#guide-4">Quick Start</a> &nbsp; · &nbsp; <a href="#guide-5">Usage</a> &nbsp; · &nbsp; <a href="#guide-6">Configuration</a></p>

Run the official [LocalSend](https://github.com/localsend/localsend) CLI as a LAN file receiver in a podman container. Images are pre-built in the cloud (GitHub Actions) and pulled from Docker Hub — the container itself is never built locally.



## Features

- **Host networking** — multicast discovery and port 53317 work directly on the LAN
- **Multi-arch images** — pre-built for `linux/amd64` and `linux/arm64`
- **Persistent config** — settings live in `config/localsend-cli/config.toml` (mirrors the container's `~/.config/localsend-cli`), survive rebuilds and recreates
- **Pairing** — press `P` once per device; paired devices are auto-accepted forever after
- **Auto-update** — resolves the latest GitHub release, pulls the pre-built image from Docker Hub and recreates the container (manual or via systemd timer)

## Requirements

- podman with podman-compose
- curl on the host
- (optional) an HTTP proxy reachable via `HTTP_PROXY`/`HTTPS_PROXY` if GitHub is not directly accessible

> **Podman, not Docker.** This project is written for podman. To run it with Docker instead, see [Podman vs Docker](#podman-vs-docker).

## Podman vs Docker

[Compose](docker-compose.yml) uses Podman's `userns_mode: keep-id`. For Docker, remove that line and make both host directories writable by the image user (UID 1000). After preparing the directories and `.env` below, run these commands in place of `bash build.sh`.

```bash
docker pull docker.io/ywpc05/localsend-cli:latest
docker tag docker.io/ywpc05/localsend-cli:latest localsend-cli:latest
docker compose up -d --force-recreate
```

Compose expects the local tag `localsend-cli:latest`. Pair devices with `docker attach localsend`. The bundled timer calls the Podman script. Repeat the commands above for Docker updates.

<a name="guide-4"></a>

## Quick Start

```bash
mkdir -p downloads config
# First run only. Keep any existing destination.
if [ ! -e .env ]; then
  printf 'LOCALSEND_DESTINATION=./downloads\n' > .env
fi
bash build.sh              # pulls the latest pre-built image and starts the container

# Weekly auto-update (optional)
mkdir -p ~/.config/systemd/user
cp systemd/localsend-update.{service,timer} ~/.config/systemd/user/
# edit WorkingDirectory in the service if the repo is cloned elsewhere
systemctl --user daemon-reload
systemctl --user enable --now localsend-update.timer
loginctl enable-linger "$USER"   # keep the timer running while logged out
```

<a name="guide-5"></a>

## Usage

1. Look for the receiver on the sending device. The CLI configuration determines its alias. The repository does not set one.
2. The first request from a new device needs a decision. Attach to the TUI:
   ```bash
   podman attach localsend
   ```
   Press `Y` (accept), `N` (decline) or `P` (accept and pair). Paired devices are auto-accepted afterwards.
3. Detach with `Ctrl+P`, `Ctrl+Q`.

Set the CLI destination to `/downloads` to use the host directory selected by `LOCALSEND_DESTINATION`. Compose falls back to `./downloads` for an unset or empty value. If you copy `.env.example`, replace `/path/to/your/downloads` first.

<a name="guide-6"></a>

## Configuration

| File | Purpose |
|---|---|
| `config/localsend-cli/config.toml` | Settings: `alias`, `port`, `destination` (container path `/downloads`). Edit and run `podman compose restart localsend` |
| `.env` | `LOCALSEND_DESTINATION`: host directory mounted at `/downloads` |
| `config/localsend-cli/identity.pem`, `paired-v2.json` | Device identity and paired devices, kept across rebuilds |

## Auto-update

The user timer runs on Mondays at 04:00 and catches up on missed runs (`Persistent=true`). `build.sh` writes `VERSION` after pulling and tagging the image, before recreating the container. If recreation fails, fix the mount or permission issue and run `podman compose up -d --force-recreate` directly. Use the same command after editing `.env`. The script exits early when the version already matches.

`build.sh` resolves the latest release tag through GitHub's latest-release redirect (with retries) and compares it with the `VERSION` file (machine state, gitignored). On a new version it **pulls the pre-built image from Docker Hub** (`ywpc05/localsend-cli`, built by GitHub Actions) and recreates the container — the image is never built locally. If the CI build is not ready yet it exits with a warning and retries on the next run. Run manually with `bash build.sh`, or install the systemd user units from `systemd/` (see [Quick Start](#quick-start)) and let the timer run it weekly.

## GitHub Actions build

The repository ships a [GitHub Actions workflow](.github/workflows/build-image.yml) that runs daily (Monday–Sunday 09:00 UTC), on every relevant push and on manual dispatch. It resolves the latest LocalSend release, checks Docker Hub for an existing image of that version and — only when a **new version** is found — builds and pushes multi-arch images (`linux/amd64`, `linux/arm64`) to `ywpc05/localsend-cli`, tagging both `latest` and the release version. On a push event it always rebuilds.

You can use the pre-built image directly on any machine with Docker:

```bash
docker pull ywpc05/localsend-cli:latest
mkdir -p downloads config
docker run -dit --name localsend --network host \
  -v "$PWD/downloads:/downloads" \
  -v "$PWD/config:/home/localsend/.config" \
  ywpc05/localsend-cli:latest
```

Note the compose file (`userns_mode: keep-id`) is podman-specific; for Docker omit that key (see [Podman vs Docker](#podman-vs-docker)).

## Notes

- The container occupies port 53317 on the host.
- Images are built for `linux/amd64` and `linux/arm64` — the only Linux CLI builds LocalSend publishes.
- Sending files *from* this host through the container is not possible while the receiver is running (port conflict). Run the CLI binary directly on the host instead.
- `VERSION`, `.env` and `config/` are machine-specific and gitignored; commit the rest.

## Layout

```
├── Dockerfile          # multi-stage; version and arch selected at build time (no hardcoding)
├── docker-compose.yml # host network, keep-id userns, persistent config mount
├── build.sh           # check latest release → pull pre-built image → recreate
├── .env.example        # template for .env (LOCALSEND_DESTINATION)
├── systemd/            # optional weekly auto-update units
│   ├── localsend-update.service
│   └── localsend-update.timer
├── .github/workflows/  # CI image build and syntax checks
└── config/             # persistent config & pairing data (gitignored)
    └── localsend-cli/
        ├── config.toml
        ├── identity.pem
        └── paired-v2.json
```

---

<p align="center"><a href="https://github.com/100pangci">100pangci</a> &nbsp; · &nbsp; <a href="#project-top">↑ Localsend-Cli-Container</a></p>
