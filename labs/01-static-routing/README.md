# Lab 01: Basic Three-Router Static Routing

## Purpose

Build and inspect a linear three-router routed path (`h1` — `r1` — `r2` — `r3` — `h2`) using explicit static routes, point-to-point `/30` transit links, and host default gateways. Every packet from `h1` to `h2` must have both a forward route and an explicit return route at every hop.

## Topology

```text
+----+          +----+   10.1.12.0/30   +----+   10.1.23.0/30   +----+          +----+
| h1 |---eth1---| r1 |-------eth2-------| r2 |-------eth2-------| r3 |---eth2---| h2 |
+----+          +----+                  +----+                  +----+          +----+
10.1.10.10/24   .1   .1                 .2   .1                 .2   .1         10.1.30.10/24
gw 10.1.10.1    eth1 eth2               eth1 eth2               eth1 eth2       gw 10.1.30.1
```

## Addressing Table

| Node | Interface | IP Address | Connected To | Role |
|---|---|---|---|---|
| `h1` | `eth1` | `10.1.10.10/24` | `r1:eth1` | End host (gw `10.1.10.1`) |
| `r1` | `eth1` | `10.1.10.1/24` | `h1:eth1` | LAN-1 gateway |
| `r1` | `eth2` | `10.1.12.1/30` | `r2:eth1` | Point-to-point transit |
| `r2` | `eth1` | `10.1.12.2/30` | `r1:eth2` | Point-to-point transit |
| `r2` | `eth2` | `10.1.23.1/30` | `r3:eth1` | Point-to-point transit |
| `r3` | `eth1` | `10.1.23.2/30` | `r2:eth2` | Point-to-point transit |
| `r3` | `eth2` | `10.1.30.1/24` | `h2:eth1` | LAN-2 gateway |
| `h2` | `eth1` | `10.1.30.10/24` | `r3:eth2` | End host (gw `10.1.30.1`) |

*(Containerlab reserves `eth0` on every container for the management network.)*

## Deploy & Verify

Using the helper targets:

```bash
make deploy LAB=01-static-routing
make verify LAB=01-static-routing
make destroy LAB=01-static-routing
```

Or using Containerlab and Docker directly:

```bash
sudo containerlab deploy -t labs/01-static-routing/topology.clab.yml
docker exec clab-lab01-h1 ping -c 3 10.1.30.10
docker exec clab-lab01-h1 traceroute -n 10.1.30.10
docker exec clab-lab01-r2 vtysh -c "show ip route"
sudo containerlab destroy -t labs/01-static-routing/topology.clab.yml --cleanup
```

## Expected Results

- `r1` has static routes (`S>*`) for `10.1.23.0/30` and `10.1.30.0/24` via `10.1.12.2`.
- `r2` has static routes for `10.1.10.0/24` via `10.1.12.1` and `10.1.30.0/24` via `10.1.23.2`.
- `r3` has static routes for `10.1.10.0/24` and `10.1.12.0/30` via `10.1.23.1`.
- `traceroute -n 10.1.30.10` from `h1` traverses `10.1.10.1` -> `10.1.12.2` -> `10.1.23.2` -> `10.1.30.10`.

## Experiments & Break-Fix Exercises

### 1. Asymmetric Blackholing (Missing Return Route)

Remove the return static route on `r3`, then watch packets arrive at `h2` with nowhere to go:

```bash
docker exec clab-lab01-r3 vtysh -c "conf t" -c "no ip route 10.1.10.0/24 10.1.23.1"
docker exec clab-lab01-h1 ping -c 2 -W 1 10.1.30.10   # Fails!
```

Capture on `r3:eth1` or `h2:eth1` to see ICMP Echo Requests arriving at `h2` and Echo Replies being dropped at `r3`:

```bash
./scripts/lab.sh capture 01-static-routing r3 eth1
```

Restore the route (`ip route 10.1.10.0/24 10.1.23.1`) and confirm ping recovers.

### 2. Longest-Prefix Match

Add a more specific static route (`10.1.30.10/32`) on `r1` pointing to a blackhole (`Null0`), leaving `10.1.30.0/24` intact:

```bash
docker exec clab-lab01-r1 vtysh -c "conf t" -c "ip route 10.1.30.10/32 Null0"
docker exec clab-lab01-r1 vtysh -c "show ip route 10.1.30.10"
```

Observe that `10.1.30.10/32` wins over `10.1.30.0/24` due to longest-prefix match, even though the `/24` route is still present. Remove the `/32` blackhole route when finished.
