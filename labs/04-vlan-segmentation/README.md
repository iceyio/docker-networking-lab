# Lab 04: Enterprise Network with VLAN Segmentation

## Purpose

Simulate a multi-switch enterprise L2/L3 campus using Linux VLAN-aware bridges (`sw1`, `sw2`) and an FRR router-on-a-stick (`r1`) with 802.1Q subinterfaces (`eth1.10`, `eth1.20`, `eth1.30`). Demonstrates 802.1Q trunking, access-port untagging, same-VLAN L2 switching across switches, and inter-VLAN L3 routing.

## Topology

```text
                       +--------+
                       |   r1   |  eth1.10: 10.4.10.1/24 (Eng)
                       +--------+  eth1.20: 10.4.20.1/24 (Fin)
                           |       eth1.30: 10.4.30.1/24 (Guest)
                     eth1  |  (802.1Q Trunk: 10,20,30)
                     eth1  |
                       +--------+  802.1Q Trunk (10,20,30)  +--------+
                       |  sw1   |------------eth2------eth1-|  sw2   |
                       +--------+                           +--------+
                       eth3 |  eth4                         eth2 |  eth3
                   (VLAN 10)|  |(VLAN 20)               (VLAN 10)|  |(VLAN 30)
                            |  |                                 |  |
                   +--------+  +--------+               +--------+  +----------+
                   | h-eng1 |  | h-fin1 |               | h-eng2 |  | h-guest1 |
                   +--------+  +--------+               +--------+  +----------+
                   10.4.10.11  10.4.20.11               10.4.10.12  10.4.30.11
```

## VLAN & Port Matrix

| Node | Interface | Mode / VLANs | IP Address | Role |
|---|---|---|---|---|
| `r1` | `eth1.10` | 802.1Q tag `10` | `10.4.10.1/24` | Engineering gateway |
| `r1` | `eth1.20` | 802.1Q tag `20` | `10.4.20.1/24` | Finance gateway |
| `r1` | `eth1.30` | 802.1Q tag `30` | `10.4.30.1/24` | Guest gateway |
| `sw1` | `eth1` | Trunk `10,20,30` | — | Uplink to `r1:eth1` |
| `sw1` | `eth2` | Trunk `10,20,30` | — | Inter-switch trunk to `sw2:eth1` |
| `sw1` | `eth3` | Access `10` (`pvid untagged`) | — | To `h-eng1` |
| `sw1` | `eth4` | Access `20` (`pvid untagged`) | — | To `h-fin1` |
| `sw2` | `eth1` | Trunk `10,20,30` | — | Inter-switch trunk to `sw1:eth2` |
| `sw2` | `eth2` | Access `10` (`pvid untagged`) | — | To `h-eng2` |
| `sw2` | `eth3` | Access `30` (`pvid untagged`) | — | To `h-guest1` |
| `h-eng1` | `eth1` | Untagged (VLAN 10) | `10.4.10.11/24` | Engineering host 1 |
| `h-eng2` | `eth1` | Untagged (VLAN 10) | `10.4.10.12/24` | Engineering host 2 |
| `h-fin1` | `eth1` | Untagged (VLAN 20) | `10.4.20.11/24` | Finance host |
| `h-guest1` | `eth1` | Untagged (VLAN 30) | `10.4.30.11/24` | Guest host |

## Deploy & Verify

```bash
make deploy LAB=04-vlan-segmentation
make verify LAB=04-vlan-segmentation
make destroy LAB=04-vlan-segmentation
```

Raw commands:

```bash
sudo containerlab deploy -t labs/04-vlan-segmentation/topology.clab.yml
docker exec clab-lab04-sw1 bridge vlan show
docker exec clab-lab04-sw1 bridge fdb show br br0
docker exec clab-lab04-h-eng1 traceroute -n 10.4.10.12   # 1 hop (L2)
docker exec clab-lab04-h-eng1 traceroute -n 10.4.20.11   # 2 hops via r1 (L3)
sudo containerlab destroy -t labs/04-vlan-segmentation/topology.clab.yml --cleanup
```

## Expected Results

- `h-eng1` reaches `h-eng2` directly in 1 hop across the `sw1`–`sw2` 802.1Q trunk without hitting `r1`.
- `h-eng1` reaches `h-fin1` and `h-guest1` via `r1` (`10.4.10.1`).
- Default VLAN 1 is absent from all switch ports.

## Experiments & Break-Fix Exercises

### 1. Capture 802.1Q VLAN Tags on the Trunk

Run an ephemeral packet capture on `sw1:eth2` while pinging across VLANs:

```bash
./scripts/lab.sh capture 04-vlan-segmentation sw1 eth2
# In another terminal:
docker exec clab-lab04-h-eng1 ping -c 2 10.4.10.12
docker exec clab-lab04-h-eng1 ping -c 2 10.4.30.11
```

Look for `802.1Q (0x8100), length ... vlan 10` and `vlan 30` headers on the trunk frames, then compare with untagged frames on `h-eng1:eth1`.

### 2. Prune VLAN 10 from the Inter-Switch Trunk

Remove VLAN 10 from `sw1:eth2`:

```bash
docker exec clab-lab04-sw1 bridge vlan del dev eth2 vid 10
docker exec clab-lab04-h-eng1 ping -c 2 -W 1 10.4.10.12   # Fails!
```

Notice `h-eng1` can still ping `r1` (`10.4.10.1`) and `h-fin1` (`10.4.20.11`), while `h-eng2` is isolated on `sw2`. Restore with `bridge vlan add dev eth2 vid 10`.

### 3. Enforce Inter-VLAN Policy (Block Guest -> Finance)

Attach an `iptables` rule inside `r1`'s network namespace using `net-host`:

```bash
docker run --rm --net=container:clab-lab04-r1 docker-networking-lab/net-host:latest \
  iptables -A FORWARD -i eth1.30 -o eth1.20 -j DROP
docker exec clab-lab04-h-guest1 ping -c 2 -W 1 10.4.20.11   # Blocked!
```

Clean up the rule with `-D FORWARD -i eth1.30 -o eth1.20 -j DROP`.
