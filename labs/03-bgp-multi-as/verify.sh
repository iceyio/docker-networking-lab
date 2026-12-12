#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

info "Verifying Lab 03: Multi-AS BGP Topology"

# Control plane: wait for both eBGP neighbors on every router to reach Established
for r in clab-lab03-r1 clab-lab03-r2 clab-lab03-r3 clab-lab03-r4; do
  wait_for 35 "$r has 2 Established eBGP peers" \
    bash -c "[[ \$(docker exec $r vtysh -c 'show ip bgp summary json' | jq '[.ipv4Unicast.peers[] | select(.state == \"Established\")] | length') -eq 2 ]]"
done

# Verify AS-PATH selection and backup prepended path on r1
wait_for 15 "r1 learns 10.3.30.0/24 with best path 65002 65003 and backup prepended 65004" \
  bash -c "out=\$(docker exec clab-lab03-r1 vtysh -c 'show ip bgp 10.3.30.0/24'); grep -q '65002 65003' <<<\"\$out\" && grep -q '65004 65004 65004 65003' <<<\"\$out\""

assert_vtysh_contains clab-lab03-r1 "show ip route bgp" "B>\* 10\.3\.30\.0/24 .* via 10\.3\.12\.2" \
  "r1 installs AS65002 (10.3.12.2) as best BGP route to 10.3.30.0/24"
assert_vtysh_contains clab-lab03-r3 "show ip route bgp" "B>\* 10\.3\.10\.0/24 .* via 10\.3\.23\.1" \
  "r3 installs AS65002 (10.3.23.1) as best BGP route to 10.3.10.0/24"

# Data plane: end-to-end ping and transit path
assert_ping clab-lab03-h1 10.3.30.10 "h1 -> h2 (10.3.30.10) ping"
assert_ping clab-lab03-h2 10.3.10.10 "h2 -> h1 (10.3.10.10) ping"

assert_traceroute_hop clab-lab03-h1 10.3.30.10 10.3.12.2 "traceroute h1 -> h2 transits AS65002 (10.3.12.2)"
assert_traceroute_hop clab-lab03-h1 10.3.30.10 10.3.23.2 "traceroute h1 -> h2 enters AS65003 via r2 (10.3.23.2)"

print_summary
