# homelab-infrastructure

Infrastructure-as-code for a self-hosted homelab running on Proxmox VE with a full Docker-based media, automation, and AI stack.

---

## Hardware

| Component | Detail |
|-----------|--------|
| Host | Proxmox VE 9.1.5 (`Heckert1250`) |
| Network access | Tailscale (100.x.x.x) |
| Storage | 8.1 TB mergerfs pool at `/mnt/storage` |

---

## Architecture

All services run as Docker containers directly on the Proxmox host (no VMs for the production stack). Containers communicate over a shared `media-network` bridge. The VPN container (`gluetun`) provides a WireGuard tunnel that `qbittorrent` routes all traffic through.

```
Internet
   │
   ▼
[gluetun] ── WireGuard VPN
   │
[qbittorrent]  (network_mode: service:gluetun)
   │
   ▼
/mnt/storage/media/downloads/
   │
   ├── [radarr]    ──► /media/movies
   ├── [sonarr]    ──► /media/tv
   └── [readarr]   ──► /media/audiobooks ──► [audiobookshelf]
```

---

## Docker Stack

### Media & Automation (`docker/media-stack.compose.yaml`)

| Container | Image | Port | Purpose |
|-----------|-------|------|---------|
| gluetun | qmcgaw/gluetun | 8080 | WireGuard VPN gateway |
| qbittorrent | linuxserver/qbittorrent | — | Torrent client (routed through gluetun) |
| jellyfin | jellyfin/jellyfin | 8096 | Media server |
| audiobookshelf | advplyr/audiobookshelf | 13378 | Audiobook server |
| radarr | linuxserver/radarr | 7878 | Movie automation |
| sonarr | linuxserver/sonarr | 8989 | TV automation |
| readarr | linuxserver/readarr | 8787 | Audiobook automation |
| prowlarr | linuxserver/prowlarr | 9696 | Indexer manager |
| bazarr | linuxserver/bazarr | 6767 | Subtitle automation |
| jellyseerr | fallenbagel/jellyseerr | 5055 | Media request UI |
| flaresolverr | flaresolverr/flaresolverr | 8191 | Cloudflare bypass |
| homarr | ajnart/homarr | 7575 | Dashboard |
| tdarr | haveagitgat/tdarr | 8265 | Video transcoding |
| watchtower | containrrr/watchtower | — | Auto-updates (04:00 daily) |
| dockge | louislam/dockge | 5001 | Compose stack manager |

### AI (`docker/open-webui.compose.yaml`)

| Container | Image | Port | Purpose |
|-----------|-------|------|---------|
| ollama | ollama/ollama | 11434 | Local LLM inference |
| open-webui | open-webui/open-webui | 3000 | Chat UI for Ollama |

---

## Automation Scripts

### `scripts/move-audiobook.sh`

qBittorrent post-download hook. When a torrent finishes in the `audiobooks` category:

1. Moves the downloaded files to `/mnt/storage/media/audiobooks/`
2. Calls the Audiobookshelf API to trigger a library scan

**Environment variables required:**
```
ABS_TOKEN       – Audiobookshelf API token
ABS_LIBRARY_ID  – Target library ID
```

### `scripts/abs-scan.sh`

Readarr post-import hook. After Readarr imports an audiobook, this script triggers an Audiobookshelf library scan via the API. Called by Readarr's Custom Script notification connection.

**Environment variables required:**
```
ABS_TOKEN       – Audiobookshelf API token
ABS_LIBRARY_ID  – Target library ID
```

---

## Proxmox Lab Network

A dedicated isolated bridge (`vmbr1`, `192.168.100.0/24`) with no physical NIC provides an air-gapped network for security lab VMs. Lab traffic cannot reach the internet or the main LAN via enforced iptables rules.

### Lab VMs

| VM | ID | IP | Purpose |
|----|----|----|---------|
| Kali Linux 2025.4 | 100 | `192.168.100.10` (lab) + LAN | Attacker / red team |
| Metasploitable 2 | 101 | `192.168.100.20` | Intentionally vulnerable target |

### Network layout

```
vmbr0 (192.168.0.x) ── LAN / internet
   └── Kali eth0

vmbr1 (192.168.100.x) ── ISOLATED — no routing to internet
   ├── Kali eth1     (192.168.100.10)
   └── Metasploitable (192.168.100.20)

iptables FORWARD: vmbr1 ↔ !vmbr1 = DROP
```

DHCP for the lab network is served by `dnsmasq` on the Proxmox host with MAC-pinned static leases. Config: `proxmox/lab-network.conf`.

---

## Secrets Management

Secrets are **not** committed to this repository. The compose file references environment variables for all sensitive values. Copy `.env.example` to `.env` and populate before deploying.

| Variable | Used by | Description |
|----------|---------|-------------|
| `WIREGUARD_PRIVATE_KEY` | gluetun | WireGuard private key |
| `WIREGUARD_PUBLIC_KEY` | gluetun | WireGuard server public key |
| `WIREGUARD_PRESHARED_KEY` | gluetun | WireGuard preshared key |
| `WIREGUARD_ADDRESSES` | gluetun | Assigned VPN tunnel address |
| `VPN_ENDPOINT_IP` | gluetun | VPN server IP |
| `VPN_ENDPOINT_PORT` | gluetun | VPN server port |
| `ABS_TOKEN` | scripts | Audiobookshelf API JWT |
| `ABS_LIBRARY_ID` | scripts | Audiobookshelf library UUID |

---

## Deployment

```bash
# Clone
git clone git@github.com:robertheckert-infosec/homelab-infrastructure.git
cd homelab-infrastructure

# Configure secrets
cp .env.example .env
# Edit .env with your actual values

# Deploy media stack
docker compose -f docker/media-stack.compose.yaml --env-file .env up -d

# Deploy AI stack
docker compose -f docker/open-webui.compose.yaml up -d
```

---

## Repository Structure

```
homelab-infrastructure/
├── docker/
│   ├── media-stack.compose.yaml   # Full media automation stack
│   └── open-webui.compose.yaml    # Ollama + Open WebUI
├── scripts/
│   ├── move-audiobook.sh          # qBittorrent post-download hook
│   └── abs-scan.sh                # Readarr post-import hook
├── proxmox/
│   ├── lab-network.conf           # dnsmasq config for isolated lab network
│   └── iptables-rules.v4          # Airgap firewall rules
└── README.md
```
