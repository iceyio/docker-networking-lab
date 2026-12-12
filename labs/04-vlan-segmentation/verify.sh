#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/../../scripts/common.sh"

info "Verifying Lab 04: Enterprise VLAN Segmentation"

# Control plane: VLAN subinterfaces up on r1 and Linux bridges clean
wait_for 15 "r1 subinterfaces eth1.10, eth1.20, eth1.30 have gateway IPs" \
  bash -c "out=\$(docker exec clab-lab04-r1 vtysh -c 'show interface brief'); grep -q 'eth1.10' <<<\"\$out\" && grep -q 'eth1.20' <<<\"\$out\" && grep -q 'eth1.30' <<<\"\$out\""

for sw in clab-lab04-sw1 clab-lab04-sw2; do
  vlan_out=$(docker exec "$sw" bridge vlan show)
  if grep -qE '^eth[0-9]+[[:space:]]+1([[:space:]]|$)' <<<"$vlan_out"; then
    fail "$sw still has default VLAN 1 on switch ports"
  else
    pass "$sw removed default VLAN 1 from all switch ports"
  fi
done

if docker exec clab-lab04-sw1 bridge vlan show | grep -q '10 PVID Egress Untagged' && \
   docker exec clab-lab04-sw1 bridge vlan show | grep -q '20 PVID Egress Untagged'; then
  pass "sw1 access ports configured for VLANs 10 and 20"
else
  fail "sw1 access port VLAN configuration unexpected"
fi

if docker exec clab-lab04-sw2 bridge vlan show | grep -q '10 PVID Egress Untagged' && \
   docker exec clab-lab04-sw2 bridge vlan show | grep -q '30 PVID Egress Untagged'; then
  pass "sw2 access ports configured for VLANs 10 and 30"
else
  fail "sw2 access port VLAN configuration unexpected"
fi

# Same-VLAN L2 switching across sw1 <-> sw2 trunk (must NOT route via r1)
assert_ping clab-lab04-h-eng1 10.4.10.12 "L2 same-VLAN ping h-eng1 -> h-eng2 (10.4.10.12)"
tr_l2=$(docker exec clab-lab04-h-eng1 traceroute -n -w 2 -q 1 10.4.10.12 2>&1 || true)
if grep -qE '(^|[[:space:]])10\.4\.10\.12([[:space:]]|$)' <<<"$tr_l2" && ! grep -qE '(^|[[:space:]])10\.4\.10\.1([[:space:]]|$)' <<<"$tr_l2"; then
  pass "L2 traffic h-eng1 -> h-eng2 switches directly without router hop"
else
  fail "L2 traffic h-eng1 -> h-eng2 unexpected traceroute: $(tr '\n' ' ' <<<"$tr_l2")"
fi

# Inter-VLAN L3 routing via router-on-a-stick (r1)
assert_ping clab-lab04-h-eng1 10.4.20.11 "L3 inter-VLAN ping h-eng1 -> h-fin1 (10.4.20.11)"
assert_ping clab-lab04-h-eng1 10.4.30.11 "L3 inter-VLAN ping h-eng1 -> h-guest1 (10.4.30.11)"
assert_ping clab-lab04-h-fin1 10.4.30.11 "L3 inter-VLAN ping h-fin1 -> h-guest1 (10.4.30.11)"

assert_traceroute_hop clab-lab04-h-eng1 10.4.20.11 10.4.10.1 "inter-VLAN h-eng1 -> h-fin1 routes via r1 (10.4.10.1)"
assert_traceroute_hop clab-lab04-h-eng1 10.4.30.11 10.4.10.1 "inter-VLAN h-eng1 -> h-guest1 routes via r1 (10.4.10.1)"

print_summary
