#!/usr/bin/env bash
set -euo pipefail

# Plain L2 transit bridge without STP or IGMP snooping so OSPF multicast floods immediately
# and an edge1 link failure does not propagate NO-CARRIER to core1:eth1.
ip link add br0 type bridge stp_state 0 mcast_snooping 0
ip link set br0 up

for iface in eth1 eth2; do
  ip link set "$iface" up
  ip link set "$iface" master br0
done
