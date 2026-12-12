#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

info "Verifying Lab 06: Multi-Site Network Connected Through Routed WAN"

# Intra-site OSPF adjacency
wait_for 30 "Site A OSPF Full adjacency (site-a-lan <-> site-a-ce)" \
  bash -c "docker exec clab-lab06-site-a-lan vtysh -c 'show ip ospf neighbor' | grep -q 'Full/'"
wait_for 30 "Site B OSPF Full adjacency (site-b-lan <-> site-b-ce)" \
  bash -c "docker exec clab-lab06-site-b-lan vtysh -c 'show ip ospf neighbor' | grep -q 'Full/'"

# WAN eBGP sessions
wait_for 35 "wan-r1 has 2 Established eBGP sessions (Site A CE and Site B CE)" \
  bash -c "[[ \$(docker exec clab-lab06-wan-r1 vtysh -c 'show ip bgp summary json' | jq '[.ipv4Unicast.peers[] | select(.state == \"Established\")] | length') -eq 2 ]]"

# Controlled redistribution check (OSPF E2 routes on site LAN routers, BGP routes on WAN)
wait_for 20 "site-a-lan learns Site B (10.6.20.0/24) as OSPF external route" \
  bash -c "docker exec clab-lab06-site-a-lan vtysh -c 'show ip ospf route' | grep -qE 'N E2 10\.6\.20\.0/24' && docker exec clab-lab06-site-a-lan vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.6\.20\.0/24 .* via 10\.6\.11\.2'"
wait_for 20 "site-b-lan learns Site A (10.6.10.0/24) as OSPF external route" \
  bash -c "docker exec clab-lab06-site-b-lan vtysh -c 'show ip ospf route' | grep -qE 'N E2 10\.6\.10\.0/24' && docker exec clab-lab06-site-b-lan vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.6\.10\.0/24 .* via 10\.6\.21\.2'"

assert_vtysh_contains clab-lab06-wan-r1 "show ip route bgp" "B>\* 10\.6\.10\.0/24" \
  "wan-r1 learns Site A prefix via eBGP"
assert_vtysh_contains clab-lab06-wan-r1 "show ip route bgp" "B>\* 10\.6\.20\.0/24" \
  "wan-r1 learns Site B prefix via eBGP"

# Ensure transit /30s are not leaked across BGP
wan_bgp=$(docker exec clab-lab06-wan-r1 vtysh -c "show ip bgp")
if grep -qE '10\.6\.11\.0|10\.6\.21\.0' <<<"$wan_bgp"; then
  fail "wan-r1 received unintended internal /30 link prefixes"
else
  pass "prefix-list filtering prevents internal /30 route leaks into WAN BGP"
fi

# Data plane: end-to-end ping and full 5-router-hop traceroute
assert_ping clab-lab06-h-a 10.6.20.10 "h-a -> h-b (10.6.20.10) ping"
assert_ping clab-lab06-h-b 10.6.10.10 "h-b -> h-a (10.6.10.10) ping"

assert_traceroute_hop clab-lab06-h-a 10.6.20.10 10.6.10.1  "traceroute traverses site-a-lan (10.6.10.1)"
assert_traceroute_hop clab-lab06-h-a 10.6.20.10 10.6.11.2  "traceroute traverses site-a-ce (10.6.11.2)"
assert_traceroute_hop clab-lab06-h-a 10.6.20.10 10.6.100.2 "traceroute traverses wan-r1 (10.6.100.2)"
assert_traceroute_hop clab-lab06-h-a 10.6.20.10 10.6.200.1 "traceroute traverses site-b-ce (10.6.200.1)"
assert_traceroute_hop clab-lab06-h-a 10.6.20.10 10.6.21.1  "traceroute traverses site-b-lan (10.6.21.1)"

print_summary
