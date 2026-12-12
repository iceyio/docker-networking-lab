# Lab 03: Multi-AS BGP Topology

## Purpose

Build a four-AS eBGP diamond topology (`AS 65001`–`AS 65004`) using explicit `ip prefix-list` and `route-map` policies on every peer (matching FRR's default `bgp ebgp-requires-policy` behavior). AS `65004` prepends its own ASN twice outbound so AS `65002` is the active transit path while AS `65004` stays in the BGP RIB as a backup.

## Topology

```text
                             10.3.12.0/30    +----------+    10.3.23.0/30
                         +-------------------| r2       |-------------------+
                         |                   | AS 65002 |                   |
+----+            +----------+               +----------+               +----------+            +----+
| h1 |----eth1----| r1       |                                          | r3       |----eth3----| h2 |
+----+            | AS 65001 |                                          | AS 65003 |            +----+
10.3.10.10/24     +----------+               +----------+               +----------+            10.3.30.10/24
                         |                   | r4       |                   |
                         +-------------------| AS 65004 |-------------------+
                             10.3.14.0/30    +----------+    10.3.43.0/30
                                         (AS-PATH prepend x2)
```

## Addressing & ASN Table

| Node | ASN | Interface | IP Address | Role |
|---|---|---|---|---|
| `h1` | — | `eth1` | `10.3.10.10/24` | End host (gw `10.3.10.1`) |
| `r1` | `65001` | `lo` | `10.3.255.1/32` | BGP Router-ID |
| `r1` | `65001` | `eth1` | `10.3.10.1/24` | Originates `10.3.10.0/24` |
| `r1` | `65001` | `eth2` | `10.3.12.1/30` | eBGP peer `r2` (`10.3.12.2`) |
| `r1` | `65001` | `eth3` | `10.3.14.1/30` | eBGP peer `r4` (`10.3.14.2`) |
| `r2` | `65002` | `lo` | `10.3.255.2/32` | BGP Router-ID |
| `r2` | `65002` | `eth1` | `10.3.12.2/30` | eBGP peer `r1` (`10.3.12.1`) |
| `r2` | `65002` | `eth2` | `10.3.23.1/30` | eBGP peer `r3` (`10.3.23.2`) |
| `r3` | `65003` | `lo` | `10.3.255.3/32` | BGP Router-ID |
| `r3` | `65003` | `eth1` | `10.3.23.2/30` | eBGP peer `r2` (`10.3.23.1`) |
| `r3` | `65003` | `eth2` | `10.3.43.2/30` | eBGP peer `r4` (`10.3.43.1`) |
| `r3` | `65003` | `eth3` | `10.3.30.1/24` | Originates `10.3.30.0/24` |
| `r4` | `65004` | `lo` | `10.3.255.4/32` | BGP Router-ID |
| `r4` | `65004` | `eth1` | `10.3.14.2/30` | eBGP peer `r1` (`10.3.14.1`) |
| `r4` | `65004` | `eth2` | `10.3.43.1/30` | eBGP peer `r3` (`10.3.43.2`) |
| `h2` | — | `eth1` | `10.3.30.10/24` | End host (gw `10.3.30.1`) |

## Deploy & Verify

```bash
make deploy LAB=03-bgp-multi-as
make verify LAB=03-bgp-multi-as
make destroy LAB=03-bgp-multi-as
```

Raw commands:

```bash
sudo containerlab deploy -t labs/03-bgp-multi-as/topology.clab.yml
docker exec clab-lab03-r1 vtysh -c "show ip bgp summary"
docker exec clab-lab03-r1 vtysh -c "show ip bgp 10.3.30.0/24"
docker exec clab-lab03-h1 traceroute -n 10.3.30.10
sudo containerlab destroy -t labs/03-bgp-multi-as/topology.clab.yml --cleanup
```

## Expected Results

- All four routers show 2 `Established` eBGP sessions.
- `show ip bgp 10.3.30.0/24` on `r1` displays two paths: best path `65002 65003` via `10.3.12.2`, and backup path `65004 65004 65004 65003` via `10.3.14.2`.
- `traceroute -n 10.3.30.10` from `h1` traverses `10.3.10.1` -> `10.3.12.2` -> `10.3.23.2` -> `10.3.30.10`.

## Experiments & Break-Fix Exercises

### 1. Shift Transit Path with AS-PATH Prepending

Make `r2` (AS `65002`) prepend its ASN three times outbound so `r4` (AS `65004`, total length 4) beats `r2` (total length 5):

```bash
docker exec clab-lab03-r2 vtysh \
  -c "conf t" \
  -c "route-map TRANSIT-POLICY permit 10" \
  -c "set as-path prepend 65002 65002 65002"
docker exec clab-lab03-r2 vtysh -c "clear ip bgp * soft out"
docker exec clab-lab03-r1 vtysh -c "show ip bgp 10.3.30.0/24"
docker exec clab-lab03-h1 traceroute -n 10.3.30.10
```

Traffic now shifts to `10.3.14.2` (`r4`). Remove the `set as-path prepend` line on `r2` and `clear ip bgp * soft out` to restore.

### 2. Prefix-List Filtering

Block `10.3.30.0/24` inbound from `r2` on `r1` and observe BGP automatically fall back to the prepended path via `r4`:

```bash
docker exec clab-lab03-r1 vtysh \
  -c "conf t" \
  -c "ip prefix-list REMOTE-LAN seq 5 deny 10.3.30.0/24" \
  -c "exit" \
  -c "clear ip bgp 10.3.12.2 soft in"
docker exec clab-lab03-r1 vtysh -c "show ip bgp 10.3.30.0/24"
```

Remove `seq 5` from `REMOTE-LAN` and `clear ip bgp 10.3.12.2 soft in` to restore.
