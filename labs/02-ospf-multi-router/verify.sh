#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

info "Verifying Lab 02: Multi-Router OSPF Network"

# Control plane: wait for all OSPF neighbors to reach Full state
for r in clab-lab02-r1 clab-lab02-r2 clab-lab02-r3 clab-lab02-r4; do
  wait_for 30 "$r has 2 Full OSPF neighbors" \
    bash -c "[[ \$(docker exec $r vtysh -c 'show ip ospf neighbor' | grep -c 'Full/') -eq 2 ]]"
done

# Verify OSPF-learned remote loopbacks and LANs (poll briefly for SPF + zebra RIB install)
wait_for 20 "r1 learns r4 loopback via r2 (cost 20)" \
  bash -c "docker exec clab-lab02-r1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.2\.255\.4/32 .* via 10\.2\.12\.2'"
wait_for 20 "r1 learns LAN-2 via r2" \
  bash -c "docker exec clab-lab02-r1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.2\.40\.0/24 .* via 10\.2\.12\.2'"
wait_for 20 "r4 learns LAN-1 via r2" \
  bash -c "docker exec clab-lab02-r4 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.2\.10\.0/24 .* via 10\.2\.24\.1'"

# Data plane: ping and path preference check
assert_ping clab-lab02-h1 10.2.40.10 "h1 -> h2 (10.2.40.10) ping"
assert_ping clab-lab02-h2 10.2.10.10 "h2 -> h1 (10.2.10.10) ping"

assert_traceroute_hop clab-lab02-h1 10.2.40.10 10.2.12.2 "traceroute h1 -> h2 takes primary r2 path (10.2.12.2)"
assert_traceroute_hop clab-lab02-h1 10.2.40.10 10.2.24.2 "traceroute h1 -> h2 reaches r4 via r2 (10.2.24.2)"

print_summary
