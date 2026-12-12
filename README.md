<div align="center">

# Docker Network Lab

Hands-on, reproducible network infrastructure laboratories running real FRRouting daemons, Linux VLAN-aware bridges, and Containerlab topologies in Docker.

[![CI](https://github.com/isaiah76/docker-networking-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/isaiah76/docker-networking-lab/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/isaiah76/docker-networking-lab)](https://github.com/isaiah76/docker-networking-lab/releases)
[![GHCR net-host](https://img.shields.io/badge/ghcr.io-net--host-2496ed?logo=docker&logoColor=white)](https://github.com/isaiah76/docker-networking-lab/pkgs/container/docker-networking-lab%2Fnet-host)
[![License: MIT / Apache-2.0](https://img.shields.io/badge/license-MIT%20%2F%20Apache--2.0-blue)](LICENSE-MIT)
[![Containerlab](https://img.shields.io/badge/Containerlab-ready-0ea5e9)](https://containerlab.dev)
[![FRRouting](https://img.shields.io/badge/FRRouting-10.3.1-0f766e)](https://frrouting.org)
[![Open in GitHub Codespaces](https://img.shields.io/badge/Codespaces-open-181717?logo=github)](https://codespaces.new/isaiah76/docker-networking-lab)

</div>

## Prerequisites

- **Linux / WSL2:** Docker, Bash, GNU Make, `jq`. Native `containerlab` is used if installed; otherwise `scripts/lab.sh` automatically runs `ghcr.io/srl-labs/clab:latest`.
- **macOS / Windows / Codespaces:** Open in the included [DevContainer](.devcontainer/devcontainer.json).

## Quickstart

```bash
make build-image
make list
make deploy LAB=01-static-routing
make verify LAB=01-static-routing
make destroy LAB=01-static-routing
```

| Command | Description |
|---|---|
| `make build-image` | Build `docker-networking-lab/net-host:latest` |
| `make list` | List available labs |
| `make deploy LAB=<lab>` | Deploy `labs/<lab>/topology.clab.yml` |
| `make verify LAB=<lab>` | Run `labs/<lab>/verify.sh` |
| `make status LAB=<lab>` | Show container status and management IPs |
| `make shell LAB=<lab> NODE=<node>` | Open `vtysh` (routers) or `bash` (hosts/switches) |
| `make capture LAB=<lab> NODE=<node> IFACE=<iface>` | Capture packets on `<node>:<iface>` |
| `make destroy LAB=<lab>` | Destroy the lab and clean up state |

## Labs

| Lab | Nodes | Focus |
|---|---|---|
| [01-static-routing](labs/01-static-routing/README.md) | 5 | Point-to-point `/30` links, static routing, `traceroute` |
| [02-ospf-multi-router](labs/02-ospf-multi-router/README.md) | 6 | OSPF Area 0, `/32` router-IDs, link costs, ECMP |
| [03-bgp-multi-as](labs/03-bgp-multi-as/README.md) | 6 | Four-AS eBGP, `prefix-list` / `route-map` policy, AS-PATH prepending |
| [04-vlan-segmentation](labs/04-vlan-segmentation/README.md) | 7 | Linux VLAN-aware bridges, 802.1Q trunks, router-on-a-stick |
| [05-redundant-failover](labs/05-redundant-failover/README.md) | 7 | Dual-homed OSPF + BFD failover and failback |
| [06-multi-site-wan](labs/06-multi-site-wan/README.md) | 7 | Multi-site OSPF + WAN eBGP with controlled redistribution |
