#!/usr/bin/env bash
set -euo pipefail

ip link add br0 type bridge vlan_filtering 1 stp_state 0 mcast_snooping 0
ip link set br0 up

for iface in eth1 eth2 eth3 eth4; do
  ip link set "$iface" up
  ip link set "$iface" master br0
  bridge vlan del dev "$iface" vid 1 || true
done

# eth1: 802.1Q trunk to r1 (VLANs 10, 20, 30)
for vid in 10 20 30; do
  bridge vlan add dev eth1 vid "$vid"
  bridge vlan add dev eth2 vid "$vid"
done

# eth3: access port VLAN 10 (h-eng1)
bridge vlan add dev eth3 vid 10 pvid untagged

# eth4: access port VLAN 20 (h-fin1)
bridge vlan add dev eth4 vid 20 pvid untagged
