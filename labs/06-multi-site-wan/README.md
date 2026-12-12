# Lab 06: Multi-Site Network Connected Through Routed Links

## Purpose

Connect two enterprise sites (**Site A** and **Site B**) across a routed WAN provider (`wan-r1`, `AS 65100`). Each site runs OSPF Area 0 internally, peers with the WAN over eBGP (`AS 65010` and `AS 65020`), and performs controlled, prefix-list-filtered bidirectional redistribution between OSPF and BGP so only intended site LANs propagate end-to-end without leaking internal point-to-point subnets.

## Topology

```text
+-----+        +------------+  10.6.11.0/30  +-----------+  10.6.100.0/30  +--------+  10.6.200.0/30  +-----------+  10.6.21.0/30  +------------+        +-----+
| h-a |--eth1--| site-a-lan |------OSPF------| site-a-ce |------eBGP-------| wan-r1 |------eBGP-------| site-b-ce |------OSPF------| site-b-lan |--eth1--| h-b |
+-----+        +------------+                +-----------+                 +--------+                 +-----------+                +------------+        +-----+
10.6.10.10     lo .11                        lo .10                        lo .100                    lo .20                       lo .21                10.6.20.10
                                             AS 65010                      AS 65100                   AS 65020
```

## Addressing, ASN & Redistribution Table

| Node | Routing / ASN | Interface | IP Address | Role |
|---|---|---|---|---|
| `h-a` | — | `eth1` | `10.6.10.10/24` | Site A host (gw `10.6.10.1`) |
| `site-a-lan` | OSPF Area 0 | `eth1` | `10.6.10.1/24` | Site A LAN (`passive`) |
| `site-a-lan` | OSPF Area 0 | `eth2` | `10.6.11.1/30` | Site A core link |
| `site-a-ce` | OSPF + `AS 65010` | `eth1` | `10.6.11.2/30` | Site A CE OSPF side |
| `site-a-ce` | OSPF + `AS 65010` | `eth2` | `10.6.100.1/30` | WAN eBGP peering |
| `wan-r1` | `AS 65100` | `eth1` | `10.6.100.2/30` | WAN peer to Site A |
| `wan-r1` | `AS 65100` | `eth2` | `10.6.200.2/30` | WAN peer to Site B |
| `site-b-ce` | OSPF + `AS 65020` | `eth2` | `10.6.200.1/30` | WAN eBGP peering |
| `site-b-ce` | OSPF + `AS 65020` | `eth1` | `10.6.21.2/30` | Site B CE OSPF side |
| `site-b-lan` | OSPF Area 0 | `eth2` | `10.6.21.1/30` | Site B core link |
| `site-b-lan` | OSPF Area 0 | `eth1` | `10.6.20.1/24` | Site B LAN (`passive`) |
| `h-b` | — | `eth1` | `10.6.20.10/24` | Site B host (gw `10.6.20.1`) |

## Deploy & Verify

```bash
make deploy LAB=06-multi-site-wan
make verify LAB=06-multi-site-wan
make destroy LAB=06-multi-site-wan
```

Raw commands:

```bash
sudo containerlab deploy -t labs/06-multi-site-wan/topology.clab.yml
docker exec clab-lab06-site-a-lan vtysh -c "show ip route ospf"
docker exec clab-lab06-wan-r1 vtysh -c "show ip bgp"
docker exec clab-lab06-h-a traceroute -n 10.6.20.10
sudo containerlab destroy -t labs/06-multi-site-wan/topology.clab.yml --cleanup
```

## Expected Results

- `site-a-lan` sees `10.6.20.0/24` as an OSPF Type-2 external route (`N E2` in `show ip ospf route`, `O>*` in `show ip route ospf`) via `10.6.11.2`.
- `site-b-lan` sees `10.6.10.0/24` as an OSPF Type-2 external route via `10.6.21.2`.
- `wan-r1` only carries `10.6.10.0/24` and `10.6.20.0/24` in BGP (no internal `/30` transit leaks).
- `traceroute -n 10.6.20.10` from `h-a` traverses all 5 routers (`10.6.10.1` -> `10.6.11.2` -> `10.6.100.2` -> `10.6.200.1` -> `10.6.21.1` -> `10.6.20.10`).

## Experiments & Break-Fix Exercises

### 1. Simulate an ISP Prefix-List Mismatch

Deny Site B's prefix on `wan-r1` inbound from `site-b-ce`:

```bash
docker exec clab-lab06-wan-r1 vtysh \
  -c "conf t" \
  -c "ip prefix-list SITE-B-CUSTOMER seq 5 deny 10.6.20.0/24" \
  -c "exit" \
  -c "clear ip bgp 10.6.200.1 soft in"
docker exec clab-lab06-wan-r1 vtysh -c "show ip bgp"
docker exec clab-lab06-h-a ping -c 2 -W 1 10.6.20.10   # Fails!
```

Notice `site-b-ce` still advertises `10.6.20.0/24`, while `wan-r1` drops it at the PE edge. Remove `seq 5` and `clear ip bgp 10.6.200.1 soft in` to restore.

### 2. Advertise a New Branch Subnet End-to-End

Add a loopback subnet `10.6.15.1/24` to `site-a-lan` in OSPF, verify it appears in `site-a-ce` OSPF (`show ip route ospf`) but is blocked from WAN BGP until `SITE-A-PREFIXES` on `site-a-ce`, `SITE-A-CUSTOMER` on `wan-r1`, and `SITE-A-PREFIXES` on `site-b-ce` are updated to permit `10.6.15.0/24`.
