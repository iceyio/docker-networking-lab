#!/usr/bin/env bash
set -euo pipefail

ip link set eth1 up
ip addr replace 10.3.30.10/24 dev eth1
ip route replace default via 10.3.30.1 dev eth1
