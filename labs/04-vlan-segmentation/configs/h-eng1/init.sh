#!/usr/bin/env bash
set -euo pipefail

ip link set eth1 up
ip addr replace 10.4.10.11/24 dev eth1
ip route replace default via 10.4.10.1 dev eth1
