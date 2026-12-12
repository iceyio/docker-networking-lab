# Docker Network Lab

A reproducible, container-based network laboratory built with **Docker**, **Containerlab**, **FRRouting (FRR)**, and **Linux networking** (`iproute2`, VLAN-aware bridges, `tcpdump`, `bfd`).

Every lab boots fully configured and converged out of the box so you can inspect live routing tables, capture packets on virtual links, run automated control/data-plane verification, and work through hands-on break-fix exercises.

## Architecture

- **Routers:** Unmodified official `quay.io/frrouting/frr:10.3.1` containers running real FRR daemons (`zebra`, `staticd`, `ospfd`, `bgpd`, `bfdd`) with `vtysh`.
- **Switches & Hosts:** One lightweight Alpine 3.21 image (`docker-networking-lab/net-host:latest`) built from [images/net-host/Dockerfile](images/net-host/Dockerfile) containing `iproute2`, `iputils`, `traceroute`, `mtr`, `tcpdump`, `iperf3`, `iptables`, `ethtool`, `curl`, `bind-tools`, and `jq`.
- **L2 Switching:** Containerized Linux VLAN-aware bridges inside `net-host` nodes—zero host-side bridge setup or leftover interfaces after teardown.
- **No gated images:** Everything pulls freely from public registries (`quay.io`, `ghcr.io`, Docker Hub).

## Repository Layout

```text
docker-networking-lab/
├── .devcontainer/          # Containerlab DinD devcontainer (macOS / Windows / Codespaces)
├── images/net-host/        # Shared Linux host & switch diagnostic Dockerfile
├── labs/                   # Self-contained topologies, device configs, verify scripts, docs
├── scripts/                # Thin Containerlab/Docker helpers & verification library
├── Makefile                # Convenience targets forwarding to scripts/lab.sh
├── LICENSE-MIT             # MIT License
└── LICENSE-APACHE          # Apache License 2.0
```

## Prerequisites

- **Linux / WSL2 (recommended):** Docker Engine + Bash + GNU Make + `jq`. Native `containerlab` is used automatically when installed; if `containerlab` is not installed locally, `scripts/lab.sh` automatically falls back to official Dockerized Containerlab (`ghcr.io/srl-labs/clab:latest`).
- **macOS / Windows Docker Desktop / GitHub Codespaces:** Open the repository in the included [DevContainer](.devcontainer/devcontainer.json) (`ghcr.io/srl-labs/containerlab/devcontainer-dind-slim:latest`), which provides an isolated Docker-in-Docker daemon and `containerlab` CLI out of the box.

## Quickstart

```bash
# 1. Build the shared host/switch image
make build-image

# 2. List available labs
make list

# 3. Deploy, verify, inspect, and clean up a lab
make deploy LAB=01-static-routing
make verify LAB=01-static-routing
make status LAB=01-static-routing
make destroy LAB=01-static-routing
```

### Helper Commands

`Makefile` targets forward directly to `scripts/lab.sh`:

| Command | Description |
|---|---|
| `make build-image` | Build `docker-networking-lab/net-host:latest` |
| `make list` | List all available labs |
| `make deploy LAB=<lab>` | Deploy `labs/<lab>/topology.clab.yml` |
| `make verify LAB=<lab>` | Run `labs/<lab>/verify.sh` control/data-plane checks |
| `make status LAB=<lab>` | Inspect running lab containers and management IPs |
| `make shell LAB=<lab> NODE=<node>` | Open `vtysh` (routers) or `bash` (hosts/switches); pass `--bash` via `scripts/lab.sh` for router shell |
| `make capture LAB=<lab> NODE=<node> IFACE=<iface>` | Run ephemeral `tcpdump -e -nn` inside `<node>`'s network namespace |
| `make destroy LAB=<lab>` | Destroy the lab and clean up containers and state |

Every lab README also shows the underlying `containerlab` and `docker exec` commands directly.

## Lab Catalog

| Lab | Nodes | Key Concepts |
|---|---|---|
| [01-static-routing](labs/01-static-routing/README.md) | 5 | Point-to-point `/30` links, bidirectional static routing, `traceroute`, asymmetric blackholing |
| [02-ospf-multi-router](labs/02-ospf-multi-router/README.md) | 6 | OSPF Area 0, `/32` router-IDs, `point-to-point` links, asymmetric link costs, ECMP, LSDB |
| [03-bgp-multi-as](labs/03-bgp-multi-as/README.md) | 6 | Four-AS eBGP diamond, explicit `prefix-list` / `route-map` policies, AS-PATH prepending |
| [04-vlan-segmentation](labs/04-vlan-segmentation/README.md) | 7 | Linux VLAN-aware bridges, 802.1Q trunks, access ports, router-on-a-stick inter-VLAN routing |
| [05-redundant-failover](labs/05-redundant-failover/README.md) | 7 | Dual-homed OSPF + BFD fast failover, carrier-decoupled transit bridge, automatic failback |
| [06-multi-site-wan](labs/06-multi-site-wan/README.md) | 7 | Multi-site OSPF + WAN eBGP, controlled OSPF ↔ BGP redistribution, route-leak prevention |

## License

Dual-licensed under either of:

- [MIT License](LICENSE-MIT)
- [Apache License, Version 2.0](LICENSE-APACHE)

at your option.
