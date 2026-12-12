#!/usr/bin/env bash
set -euo pipefail

ip link set eth1 up
ip addr replace 10.2.10.10/24 dev eth1
ip route replace default via 10.2.10.1 dev eth1
