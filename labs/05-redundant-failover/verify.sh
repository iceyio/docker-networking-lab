#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

restore_link() {
  docker exec clab-lab05-edge1 ip link set eth2 up >/dev/null 2>&1 || true
}
trap restore_link EXIT

info "Verifying Lab 05: Redundant Routing and Failover (OSPF + BFD)"

# 1. Steady-state convergence: OSPF Full and BFD Up
wait_for 30 "edge1 has 2 Full OSPF neighbors" \
  bash -c "[[ \$(docker exec clab-lab05-edge1 vtysh -c 'show ip ospf neighbor' | grep -c 'Full/') -eq 2 ]]"
wait_for 30 "core1 has 3 Full OSPF neighbors" \
  bash -c "[[ \$(docker exec clab-lab05-core1 vtysh -c 'show ip ospf neighbor' | grep -c 'Full/') -eq 3 ]]"
wait_for 30 "edge2 has 2 Full OSPF neighbors" \
  bash -c "[[ \$(docker exec clab-lab05-edge2 vtysh -c 'show ip ospf neighbor' | grep -c 'Full/') -eq 2 ]]"
wait_for 30 "edge1 BFD peers are Up" \
  bash -c "[[ \$(docker exec clab-lab05-edge1 vtysh -c 'show bfd peers json' | jq '[.[] | select(.status == \"up\")] | length') -eq 2 ]]"
wait_for 30 "edge1 installs primary route to 10.5.40.0/24 via core1 (10.5.12.2)" \
  bash -c "docker exec clab-lab05-edge1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.5\.40\.0/24 .* via 10\.5\.12\.2'"
wait_for 30 "core1 installs primary routes via edge1 (10.5.12.1) and edge2 (10.5.24.2)" \
  bash -c "out=\$(docker exec clab-lab05-core1 vtysh -c 'show ip route ospf'); grep -qE 'O>\* 10\.5\.10\.0/24 .* via 10\.5\.12\.1' <<<\"\$out\" && grep -qE 'O>\* 10\.5\.40\.0/24 .* via 10\.5\.24\.2' <<<\"\$out\""
wait_for 30 "edge2 installs primary route to 10.5.10.0/24 via core1 (10.5.24.1)" \
  bash -c "docker exec clab-lab05-edge2 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.5\.10\.0/24 .* via 10\.5\.24\.1'"

assert_ping clab-lab05-h1 10.5.40.10 "steady-state h1 -> h2 ping"
assert_traceroute_hop clab-lab05-h1 10.5.40.10 10.5.12.2 "steady-state path uses primary core1 (10.5.12.2)"

# 2. Simulate upstream failure on edge1:eth2 while core1:eth1 keeps carrier via sw-transit
info "Simulating primary link failure (edge1:eth2 down)..."
docker exec clab-lab05-edge1 ip link set eth2 down

core1_eth1=$(docker exec clab-lab05-core1 ip link show dev eth1)
if grep -q 'LOWER_UP' <<<"$core1_eth1"; then
  pass "core1:eth1 retains carrier (LOWER_UP) via sw-transit during edge1 link down"
else
  fail "core1:eth1 lost carrier unexpectedly"
fi

wait_for 10 "edge1 reroutes 10.5.40.0/24 via backup core2 (10.5.13.2)" \
  bash -c "docker exec clab-lab05-edge1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.5\.40\.0/24 .* via 10\.5\.13\.2'"

assert_ping clab-lab05-h1 10.5.40.10 "failover h1 -> h2 ping via backup path"
assert_traceroute_hop clab-lab05-h1 10.5.40.10 10.5.13.2 "failover path traverses backup core2 (10.5.13.2)"

# 3. Restore primary link and verify failback
info "Restoring primary link (edge1:eth2 up)..."
docker exec clab-lab05-edge1 ip link set eth2 up

wait_for 30 "edge1 BFD peers return to Up (2 peers)" \
  bash -c "[[ \$(docker exec clab-lab05-edge1 vtysh -c 'show bfd peers json' | jq '[.[] | select(.status == \"up\")] | length') -eq 2 ]]"
wait_for 30 "edge1 fails back 10.5.40.0/24 to primary core1 (10.5.12.2)" \
  bash -c "docker exec clab-lab05-edge1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.5\.40\.0/24 .* via 10\.5\.12\.2'"
wait_for 30 "core1 restores return route to 10.5.10.0/24 via edge1 (10.5.12.1)" \
  bash -c "docker exec clab-lab05-core1 vtysh -c 'show ip route ospf' | grep -qE 'O>\* 10\.5\.10\.0/24 .* via 10\.5\.12\.1'"

assert_ping clab-lab05-h1 10.5.40.10 "failback h1 -> h2 ping"
assert_traceroute_hop clab-lab05-h1 10.5.40.10 10.5.12.2 "failback path restored to primary core1 (10.5.12.2)"

print_summary
