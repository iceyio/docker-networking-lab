#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

info "Verifying Lab 01: Three-Router Static Routing"

# Preserve Containerlab management interface (eth0) on hosts
for h in clab-lab01-h1 clab-lab01-h2; do
  if docker exec "$h" ip link show eth0 >/dev/null 2>&1; then
    pass "$h management interface eth0 preserved"
  else
    fail "$h management interface eth0 missing"
  fi
done

# Control plane: static routes installed in FRR RIB
wait_for 15 "r1 static route to 10.1.30.0/24 installed" \
  bash -c "docker exec clab-lab01-r1 vtysh -c 'show ip route' | grep -qE 'S>\* 10\.1\.30\.0/24 .* via 10\.1\.12\.2'"
wait_for 15 "r2 static routes to both LANs installed" \
  bash -c "docker exec clab-lab01-r2 vtysh -c 'show ip route' | grep -q '10.1.10.0/24' && docker exec clab-lab01-r2 vtysh -c 'show ip route' | grep -q '10.1.30.0/24'"
wait_for 15 "r3 static route to 10.1.10.0/24 installed" \
  bash -c "docker exec clab-lab01-r3 vtysh -c 'show ip route' | grep -qE 'S>\* 10\.1\.10\.0/24 .* via 10\.1\.23\.1'"

# Data plane: end-to-end reachability and path verification
assert_ping clab-lab01-h1 10.1.30.10 "h1 -> h2 (10.1.30.10) ping"
assert_ping clab-lab01-h2 10.1.10.10 "h2 -> h1 (10.1.10.10) ping"

assert_traceroute_hop clab-lab01-h1 10.1.30.10 10.1.10.1 "traceroute h1 -> h2 traverses r1 (10.1.10.1)"
assert_traceroute_hop clab-lab01-h1 10.1.30.10 10.1.12.2 "traceroute h1 -> h2 traverses r2 (10.1.12.2)"
assert_traceroute_hop clab-lab01-h1 10.1.30.10 10.1.23.2 "traceroute h1 -> h2 traverses r3 (10.1.23.2)"

print_summary
