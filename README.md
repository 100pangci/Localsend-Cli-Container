# LocalSend CLI Container

Run the official [LocalSend](https://github.com/localsend/localsend) CLI as a LAN file receiver in a podman container with automatic updates.

[简体中文](README.zh.md)

## Features

- **Host networking** — multicast discovery and port 53317 work directly on the LAN
- **Persistent config** — settings live in `config/localsend-cli/config.toml` (mirrors the container's `~/.config/localsend-cli`), survive rebuilds and recreates
- **Pairing** — press `P` once per device; paired devices are auto-accepted forever after
- **Auto-update** — resolves the latest GitHub release, rebuilds the image and recreates the container (manual or via systemd timer)

## Requirements

- podman with podman-compose
- curl and python3 on the host
- (optional) an HTTP proxy reachable via `HTTP_PROXY`/`HTTPS_PROXY` if GitHub is not directly accessible

> **Podman, not Docker.** This project is written for podman. To run it with Docker instead, see [Podman vs Docker](#podman-vs-docker).

## Podman vs Docker

This project targets **podman** (`podman compose`, `podman build`, `podman attach`). If you use **Docker**, apply these changes:

1. **Replace `podman` with `docker`** in every command:
   - `podman compose up -d --force-recreate` → `docker compose up -d --force-recreate`
   - `podman attach localsend` → `docker attach localsend`
   - `podman image prune -f` → `docker image prune -f`
2. **Remove `userns_mode: keep-id` from `docker-compose.yml`** — it is a podman-only key. Docker maps container UIDs directly to host UIDs by default, so a bind mount owned by UID 1000 on the host is already writable by the container's UID 1000. Keep everything else in the file as-is.
3. **`update.sh` uses podman internally.** Either run the equivalent `docker build --network=host --build-arg VERSION=... -t localsend-cli:latest .` + `docker compose up -d --force-recreate` manually, or convert the script with `sed -i 's/\bpodman\b/docker/g' update.sh`.
4. **The `:z` mount option is harmless on non-SELinux systems** and works on SELinux-enabled Docker daemons as well; keep it.
5. `Dockerfile`, `docker-compose.yml`, `.env.example` and the systemd units are fully compatible as-is.

## Quick Start

```bash
cp .env.example .env        # then edit if needed
bash update.sh              # builds the latest release image and starts the container
systemctl --user enable --now localsend-update.timer   # weekly auto-update (optional)
```

## Usage

1. Devices on the LAN will discover the receiver by its alias (default `localsend-nas`) and can send files to it.
2. The first request from a new device needs a decision. Attach to the TUI:
   ```bash
   podman attach localsend
   ```
   Press `Y` (accept), `N` (decline) or `P` (accept and pair). Paired devices are auto-accepted afterwards.
3. Detach with `Ctrl+P`, `Ctrl+Q`.

Received files land in the directory set in `.env` (`LOCALSEND_DESTINATION`).

## Configuration

| File | Purpose |
|---|---|
| `config/localsend-cli/config.toml` | Settings: `alias`, `port`, `destination` (container path `/downloads`). Edit and run `podman compose restart localsend` |
| `.env` | `LOCALSEND_DESTINATION`: host directory mounted at `/downloads` |
| `config/localsend-cli/identity.pem`, `paired-v2.json` | Device identity and paired devices, kept across rebuilds |

## Auto-update

`update.sh` fetches the latest release tag from the GitHub API and compares it with the `VERSION` file (machine state, gitignored). On a new version it rebuilds the image and recreates the container. Run manually with `bash update.sh`, or let the included systemd user timer do it weekly:

```bash
systemctl --user enable --now localsend-update.timer
```

## Notes

- The container occupies port 53317 on the host.
- Sending files *from* this host through the container is not possible while the receiver is running (port conflict). Run the CLI binary directly on the host instead.
- `VERSION`, `.env` and `config/` are machine-specific and gitignored; commit the rest.

## Layout

```
├── Dockerfile          # multi-stage; version passed via --build-arg (no hardcoding)
├── docker-compose.yml # host network, keep-id userns, persistent config mount
├── update.sh           # check latest release → build → recreate
├── .env.example        # template for .env (LOCALSEND_DESTINATION)
└── config/             # persistent config & pairing data (gitignored)
    └── localsend-cli/
        ├── config.toml
        ├── identity.pem
        └── paired-v2.json
```
