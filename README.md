# Lazy VPN

> One-script VPN server setup — deploy, manage, and optimize your server with ease.

[![License: GPL-3.0](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)
[![Last commit](https://img.shields.io/github/last-commit/samsesh/lazy-vpn)](https://github.com/samsesh/lazy-vpn/commits)
[![Stars](https://img.shields.io/github/stars/samsesh/lazy-vpn?style=social)](https://github.com/samsesh/lazy-vpn/stargazers)
[![CI](https://github.com/samsesh/lazy-vpn/actions/workflows/ci.yml/badge.svg)](https://github.com/samsesh/lazy-vpn/actions/workflows/ci.yml)
[![Shell: Bash](https://img.shields.io/badge/Shell-Bash-brightgreen.svg)](https://www.gnu.org/software/bash/)
[![Platform: Ubuntu](https://img.shields.io/badge/Platform-Ubuntu%2022.04%20%7C%2024.04-orange.svg)](https://ubuntu.com/)

## What is Lazy VPN and what gap does it fill?

Setting up a VPN or proxy server usually means collecting a dozen installer URLs, remembering which ports to open, and repeating the same post-install tuning by hand. Lazy VPN puts those installers, a service detector, and common server tools behind one interactive Bash menu. Nothing is installed until you pick an option and confirm.

- **30+ VPN & proxy tools** in one menu
- **Auto-detection** of existing VPN services before install
- **Service manager** - start, stop, restart and read logs of installed services and Docker containers
- **Firewall helper** - `ufw` rules, open ports, enable/disable with an SSH guard
- **Backup & restore** - snapshot VPN configuration to `/root/lazy-vpn-backups`
- **System extras** - swap file and DNS presets (Cloudflare, Google, Quad9, Shecan, Radar)
- **Multi-distro** support (Ubuntu, Debian, Arch, Fedora, and more; Ubuntu is the primary target)
- **Uninstaller** — remove any service cleanly
- **Docker & non-Docker** options for most services
- **Censorship resistance** tools (AmneziaWG 2.0, PasarGuard)
- **System info** dashboard with IP, memory, and disk stats
- **Color-coded** output with clean UI

## Quick start

Requirements: root access, internet connection, and a supported Ubuntu LTS server. The `HEAD` URL below always points at the repository's default branch, so it keeps working if the branch is renamed.

```bash
curl -fsSL https://raw.githubusercontent.com/samsesh/lazy-vpn/HEAD/lazy.sh -o lazy.sh
sudo bash lazy.sh
```

### Recommended: run with tmux

tmux keeps the session alive even if your SSH connection drops.

```bash
tmux new -s lazy
curl -fsSL https://raw.githubusercontent.com/samsesh/lazy-vpn/HEAD/lazy.sh -o lazy.sh
sudo bash lazy.sh
```

If the connection is interrupted, reconnect with:

```bash
tmux attach -d -t lazy
```

## Supported systems

| System | Status | Notes |
|--------|--------|-------|
| Ubuntu 24.04 LTS (noble) | Supported | Primary target; all options available |
| Ubuntu 22.04 LTS (jammy) | Supported | XanMod kernel option is **not** available — upstream publishes no `jammy` packages |
| Debian / Linux Mint / Pop!_OS | Best effort | Uses `apt-get`; installers from third parties may differ |
| Arch / Fedora / openSUSE / Alpine | Best effort | Package detection only; most bundled installers target Debian/Ubuntu |

Root privileges are required. A minimum of 1 GB RAM is recommended when using Docker-based panels.

## Menu structure

```
Main Menu
├── 1) Server Info & Tools
│   ├── System info (OS, kernel, memory, disk)
│   ├── IP diagnostics (IPv4, IPv6)
│   ├── Ubuntu Optimizer
│   ├── Docker
│   ├── XanMod Kernel (with Secure Boot check)
│   ├── BBR3 TCP Congestion Control
│   ├── GOST / CFWarp / WARP
│   ├── Proxy & Tools (MTProxy, MTProxyMax, SOCKS5/HTTP)
│   ├── System Extras (swap file, DNS presets)
│   └── Uninstaller
├── 2) Install VPN Server
│   ├── WireGuard (standard / Docker)
│   ├── OpenVPN (standard / Docker / Pritunl)
│   ├── OpenConnect (standard / Docker)
│   ├── SoftEther
│   ├── Xray & Proxies (X-UI, 3X-UI, Hiddify, Reality, Marzban, etc.)
│   ├── Juicity
│   ├── X-Panel SSH
│   └── Censorship Resistance
│       ├── PasarGuard Panel (one-click Docker install)
│       ├── PasarGuard Node (one-click install)
│       ├── AmneziaWG 2.0 (kernel module + setup guide)
│       └── AmneziaVPN Client info
├── 3) Censorship Resistance (shortcut to the same menu)
├── 4) Manage Services
│   ├── List VPN services & Docker containers
│   ├── Start / stop / restart
│   └── Status & logs (last 40 lines)
├── 5) Firewall (ufw)
│   ├── Show numbered rules
│   ├── Allow a port / delete a rule
│   └── Enable / disable (allows SSH first)
├── 6) Backup & Restore
│   ├── Create / list / restore snapshots
│   └── Stored in /root/lazy-vpn-backups
└── 7) Quit
```

## Supported protocols & tools

### VPN servers

| Protocol | Options | Docker |
|----------|---------|--------|
| [WireGuard](https://www.wireguard.com/) | Standard, Docker | Yes |
| [AmneziaWG 2.0](https://amnezia.org/blog/amneziawg-2-0-available-for-self-hosted) | Kernel module, app-based setup | Via [AmneziaVPN](https://amnezia.org/downloads) |
| [OpenVPN](https://openvpn.net/) | Standard, Pritunl, Docker | Yes |
| [OpenConnect](https://ocserv.dwww.org/) | Standard, Docker | Yes |
| [SoftEther](https://www.softether.org/) | Standard | No |

### Xray & proxy solutions

| Protocol | Variants | Docker |
|----------|----------|--------|
| [X-UI](https://github.com/alireza0/x-ui) | alireza0, Sanaei, Kafka, Chinese | Yes |
| [3X-UI](https://github.com/MHSanaei/3x-ui) | Sanaei | Yes |
| [Hiddify](https://github.com/hiddify/hiddify-config/) | Full stack | No |
| [Xray Reality](https://github.com/sajjaddg/xray-reality) | TLS + Reality | No |
| [Marzban](https://github.com/Gozargah/Marzban) | Multi-protocol panel | Yes |
| [Juicity](https://github.com/samsesh/Juicity-Installer) | QUIC-based | No |
| [ShadowSocksR](https://github.com/ShadowsocksR-Live/shadowsocksr-native) | SSR Native | No |
| [NaiveProxy](https://github.com/yonggekkk/NaiveProxy-yg) | Chromium-based | No |
| [Hi Hysteria](https://github.com/kaecho/Hi_Hysteria) | UDP-based | No |

### Server utilities & proxies

| Tool | Description | Docker |
|------|-------------|--------|
| [Ubuntu Optimizer](https://github.com/samsesh/Ubuntu-Optimizer) | Kernel & system tuning | No |
| [XanMod Kernel](https://xanmod.org/) | High-performance kernel for servers | No |
| [BBR3](https://onidel.com/blog/enable-bbr3-linux-vps) | TCP congestion control (BBR v3) | No |
| [Docker](https://docs.docker.com/engine/install/) | Container runtime | — |
| [GOST](https://github.com/samsesh/gost) | Go Simple Tunnel | No |
| [CFWarp](https://gitlab.com/rwkgyg/CFwarp/) | Cloudflare WARP | No |
| WARP Proxy | Cloudflare WARP on port 4000 | No |
| [X-Panel SSH](https://github.com/xpanel-cp/XPanel-SSH-User-Management) | SSH user management | No |
| Telegram MTProxy | Telegram proxy | Yes |
| [MTProxyMax](https://github.com/SamNet-dev/MTProxyMax) | Telegram MTProto proxy manager (telemt engine) | Yes |
| SOCKS5/HTTP Proxy | 3proxy-based proxy server | Yes |

## Censorship resistance

For environments with heavy DPI (Deep Packet Inspection) filtering:

### [AmneziaWG 2.0](https://amnezia.org/blog/amneziawg-2-0-available-for-self-hosted)

Advanced WireGuard fork that mimics legitimate UDP traffic (DNS, QUIC, SIP).

- **Custom Protocol Signatures (CPS)** — dress up VPN traffic to look like real protocols
- **Per-packet padding** — defeats statistical analysis of packet sizes
- **Dynamic headers** — random header values prevent pattern recognition
- **One-click install** via the AmneziaVPN desktop app (>= v4.8.12.9)

### [PasarGuard](https://github.com/PasarGuard)

Unified GUI censorship-resistant solution with decentralized architecture.

- **[Panel](https://github.com/PasarGuard/panel)** — TypeScript-based GUI management panel (one-click Docker install)
- **[Node](https://github.com/PasarGuard/node)** — Go-based decentralized access node (one-click install script)
- **[Subscription Template](https://github.com/PasarGuard/subscription-template)** — responsive multi-language subscription page

Other tools: [Hiddify](https://github.com/hiddify/hiddify-config/) (multi-protocol) and [Xray Reality](https://github.com/sajjaddg/xray-reality) (TLS transport that mimics real websites).

## Uninstaller

Remove any installed VPN service cleanly: WireGuard, OpenVPN, OpenConnect, X-UI / 3X-UI, Marzban, SoftEther, Hiddify, GOST, Docker, or **Remove ALL** for complete cleanup.

## Maintenance & operations

- **Manage Services** (main menu 4) - lists known VPN units and every Docker container, then starts, stops or restarts one by name and shows its status or the last 40 log lines. Handy when a panel stopped or an installer half-succeeded (for example a missing `pritunl.service`).
- **Firewall** (main menu 5) - wraps `ufw`: show numbered rules, allow a port (any/tcp/udp), delete a rule, enable or disable. Enabling allows OpenSSH first so you do not lock yourself out.
- **Backup & Restore** (main menu 6) - archives the VPN config directories that exist (`/etc/wireguard`, `/etc/openvpn`, `/etc/ocserv`, `/etc/x-ui`, `/opt/marzban`, `/docker`, ...) into `/root/lazy-vpn-backups`, and restores one after you type `RESTORE`. Docker volumes under `/var/lib/docker` are not included.
- **System Extras** (Server Info & Tools) - create or remove a swap file, and switch DNS resolvers (Cloudflare, Google, Quad9, Shecan, Radar or custom) via `systemd-resolved` when it is active.

Default configuration paths are overridable with environment variables when launching the script (`sudo bash lazy.sh --help` prints them all):

| Variable | Default | Used for |
|----------|---------|----------|
| `DOCKER_ROOT` | `/docker` | Docker-based install directories |
| `TMP_ROOT` | `/tmp/lazy` | Temporary clone/download directory |
| `PROXY_USER` / `PROXY_PASS` | `lazyvpn` / `lazyvpn` | SOCKS5/HTTP proxy defaults — change these before exposing the proxy |
| `BACKUP_DIR` | `/root/lazy-vpn-backups` | Backup & Restore snapshot directory |

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `This script must be run as root` | Re-run with `sudo bash lazy.sh` |
| `Command not found` right after start | Install `curl`, `wget`, `git`; the script installs them automatically on `apt`-based systems |
| `Invalid option` | Menu choices are numbers from the displayed list; press Enter after a selection |
| Port conflict / service will not start | The menu lists ports in use before install; stop the conflicting service or choose another port |
| Installer download fails | Upstream installer URLs change; check the project's issues and update the URL in `lazy.sh` |
| XanMod install fails on Ubuntu 22.04 | Upstream has no `jammy` packages; use 24.04 or the stock/HWE kernel |
| XanMod will not boot | Secure Boot must be disabled in BIOS/UEFI; the menu includes a status check |
| BBR settings not active | Reboot after enabling, then check `sysctl -n net.ipv4.tcp_congestion_control` |
| SSH dropped mid-install | Re-attach the tmux session with `tmux attach -d -t lazy` |
| Panel installed but its service is not running | Main menu → Manage Services → Show logs, then restart it there |
| Locked out of SSH after enabling ufw | Use the provider's console/VNC and run `ufw allow 22/tcp` (or your SSH port) |
| DNS changes have no effect | Check `resolvectl status`; when systemd-resolved is not running the script edits `/etc/resolv.conf` directly |
| Need to undo an install | Server Info & Tools → Uninstall VPN Services |

## Breaking changes

- **2026-12-21**: XanMod now uses the official `archive.key` and per-codename APT repository; Ubuntu 22.04 (`jammy`) is no longer supported by that option upstream.
- **2026-12-21**: Marzban uses the official installer (`/opt/marzban`) instead of the removed `multi-port` example tarball; the old domain/TLS prompts were dropped in favour of upstream's flow.
- **2026-12-21**: Hi Hysteria, Hiddify, and X-Panel SSH installer URLs were updated to their current upstream locations (`git.io` is retired).

## Contributing

Pull requests are welcome. For major changes, please open an issue first.

1. Fork the repo and create a branch: `git checkout -b fix/my-change`.
2. Edit only what your change needs; keep the script Bash + standard tools.
3. Verify locally: `shellcheck lazy.sh` and `bash -n lazy.sh`.
4. Commit with a conventional message (`fix:`, `docs:`, `ci:`, `chore:`).
5. Open a PR using the template and describe how you tested it. The CI workflow runs shellcheck and syntax checks on every push and PR.

Automated CI checks syntax and style; a full install matrix on clean 22.04/24.04 servers is not yet automated and is a good contribution area.

## License

[GPL-3.0](LICENSE) — an OSI-approved copyleft license.

## Related projects

- [Ubuntu Optimizer](https://github.com/samsesh/Ubuntu-Optimizer)
- [Best VPN list](https://github.com/stars/samsesh/lists/vpn)
- [PasarGuard](https://github.com/PasarGuard) — Panel | Node | Docs
- [AmneziaWG](https://docs.amnezia.org/documentation/amnezia-wg/) — Documentation
- [AmneziaVPN](https://amnezia.org/downloads) — Client downloads
