# Lab 05: Redundant Routing and Failover Simulation (OSPF + BFD)

## Purpose

Simulate active/backup dual-homed routing using OSPF and Bidirectional Forwarding Detection (BFD). Under normal conditions traffic flows over `edge1` -> `sw-transit` -> `core1` -> `edge2` (OSPF cost `10` per hop). An intermediate bridge (`sw-transit`) on the primary link decouples carrier state between `edge1` and `core1` so shutting down `edge1:eth2` models a silent upstream failure where BFD detects the outage in under a second instead of waiting for OSPF's 40-second dead timer.

## Topology

```text
                       10.5.12.0/30 (cost 10)                10.5.24.0/30 (cost 10)
                     +------[sw-transit]-----(core1)---------------------------------+
                     |                       lo .2                                   |
+----+           +-------+                      | 10.5.23.0/30                   +-------+           +----+
| h1 |---eth1----| edge1 |                      | (cost 50)                      | edge2 |---eth3----| h2 |
+----+           +-------+                      |                                +-------+           +----+
10.5.10.10/24    lo .1                          |                                lo .4               10.5.40.10/24
                     |                       (core2)                                 |
                     +-----------------------lo .3-----------------------------------+
                       10.5.13.0/30 (cost 100)               10.5.34.0/30 (cost 100)
```

## Addressing, OSPF Cost & BFD Table

| Node | Interface | IP Address | OSPF Cost | BFD Profile |
|---|---|---|---|---|
| `h1` | `eth1` | `10.5.10.10/24` | — | — |
| `edge1` | `eth1` | `10.5.10.1/24` | 10 (`passive`) | — |
| `edge1` | `eth2` | `10.5.12.1/30` | 10 | `FAST-FAILOVER` (300ms x 3) |
| `edge1` | `eth3` | `10.5.13.1/30` | 100 | `FAST-FAILOVER` (300ms x 3) |
| `sw-transit` | `eth1`, `eth2` | L2 bridge `br0` | — | — |
| `core1` | `eth1` | `10.5.12.2/30` | 10 | `FAST-FAILOVER` (300ms x 3) |
| `core1` | `eth2` | `10.5.23.1/30` | 50 | `FAST-FAILOVER` (300ms x 3) |
| `core1` | `eth3` | `10.5.24.1/30` | 10 | `FAST-FAILOVER` (300ms x 3) |
| `core2` | `eth1` | `10.5.13.2/30` | 100 | `FAST-FAILOVER` (300ms x 3) |
| `core2` | `eth2` | `10.5.23.2/30` | 50 | `FAST-FAILOVER` (300ms x 3) |
| `core2` | `eth3` | `10.5.34.1/30` | 100 | `FAST-FAILOVER` (300ms x 3) |
| `edge2` | `eth1` | `10.5.24.2/30` | 10 | `FAST-FAILOVER` (300ms x 3) |
| `edge2` | `eth2` | `10.5.34.2/30` | 100 | `FAST-FAILOVER` (300ms x 3) |
| `edge2` | `eth3` | `10.5.40.1/24` | 10 (`passive`) | — |
| `h2` | `eth1` | `10.5.40.10/24` | — | — |

## Deploy & Verify

```bash
make deploy LAB=05-redundant-failover
make verify LAB=05-redundant-failover
make destroy LAB=05-redundant-failover
```

Raw commands:

```bash
sudo containerlab deploy -t labs/05-redundant-failover/topology.clab.yml
docker exec clab-lab05-edge1 vtysh -c "show bfd peers"
docker exec clab-lab05-edge1 vtysh -c "show ip ospf neighbor"
docker exec clab-lab05-h1 traceroute -n 10.5.40.10
sudo containerlab destroy -t labs/05-redundant-failover/topology.clab.yml --cleanup
```

## Expected Results

- `show bfd peers` shows all transit BFD sessions `up` (`300ms` tx/rx, multiplier `3` -> ~`900ms` detection).
- `verify.sh` checks primary reachability (`10.5.12.2`), brings down `edge1:eth2` while `core1:eth1` retains carrier through `sw-transit`, confirms failover to `core2` (`10.5.13.2`), then restores `edge1:eth2` and confirms failback to `core1`.

## Experiments & Break-Fix Exercises

### 1. Compare BFD Failover vs. OSPF Dead Timer

Start a continuous ping from `h1` to `h2` (`docker exec clab-lab05-h1 ping 10.5.40.10`), then shut down `edge1:eth2`:

```bash
docker exec clab-lab05-edge1 ip link set eth2 down
```

Count the missed ICMP sequence numbers (typically 1–2 packets with BFD enabled). Restore `eth2`, then disable BFD on the `edge1`–`core1` link and repeat:

```bash
docker exec clab-lab05-edge1 vtysh -c "conf t" -c "interface eth2" -c "no ip ospf bfd"
docker exec clab-lab05-core1 vtysh -c "conf t" -c "interface eth1" -c "no ip ospf bfd"
docker exec clab-lab05-edge1 ip link set eth2 down
```

Notice `core1` continues trying to return packets over `core1:eth1` until OSPF's 40-second dead timer expires because `sw-transit` keeps `core1:eth1` carrier up. Restore `eth2` and re-enable `ip ospf bfd`.

### 2. Full Core Router Outage

Pause or stop `core1` (`docker pause clab-lab05-core1`) while pinging from `h1` to `h2`, verify traffic shifts cleanly to `core2`, then `docker unpause clab-lab05-core1` to watch failback.
