#!/usr/bin/env bash
# Shared test helpers for lab verify.sh scripts.

PASS_COUNT=0
FAIL_COUNT=0

if [[ -t 1 ]]; then
  _GREEN='\033[0;32m'
  _RED='\033[0;31m'
  _YELLOW='\033[0;33m'
  _CYAN='\033[0;36m'
  _RESET='\033[0m'
else
  _GREEN=''
  _RED=''
  _YELLOW=''
  _CYAN=''
  _RESET=''
fi

info() {
  printf "${_CYAN}[INFO]${_RESET} %s\n" "$*"
}

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  printf "${_GREEN}[PASS]${_RESET} %s\n" "$*"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  printf "${_RED}[FAIL]${_RESET} %s\n" "$*"
}

wait_for() {
  local timeout_s="$1"
  local desc="$2"
  shift 2

  local start_ts
  start_ts=$(date +%s)
  while true; do
    if "$@" >/dev/null 2>&1; then
      pass "$desc"
      return 0
    fi
    local now_ts
    now_ts=$(date +%s)
    if (( now_ts - start_ts >= timeout_s )); then
      fail "$desc (timed out after ${timeout_s}s)"
      return 1
    fi
    sleep 1
  done
}

assert_ping() {
  local container="$1"
  local target_ip="$2"
  local label="${3:-$container -> $target_ip ping}"
  if docker exec "$container" ping -c 3 -W 2 "$target_ip" >/dev/null 2>&1; then
    pass "$label"
    return 0
  else
    fail "$label"
    return 1
  fi
}

assert_traceroute_hop() {
  local container="$1"
  local target_ip="$2"
  local expected_hop="$3"
  local label="${4:-traceroute $container -> $target_ip includes $expected_hop}"
  local out
  out=$(docker exec "$container" traceroute -n -w 2 -q 1 "$target_ip" 2>&1 || true)
  if grep -qE "(^|[[:space:]])${expected_hop//./\\.}([[:space:]]|$)" <<<"$out"; then
    pass "$label"
    return 0
  else
    fail "$label (got: $(tr '\n' ' ' <<<"$out"))"
    return 1
  fi
}

assert_vtysh_contains() {
  local container="$1"
  local vtysh_cmd="$2"
  local regex="$3"
  local label="${4:-$container: $vtysh_cmd matches /$regex/}"
  local out
  out=$(docker exec "$container" vtysh -c "$vtysh_cmd" 2>&1 || true)
  if grep -qE "$regex" <<<"$out"; then
    pass "$label"
    return 0
  else
    fail "$label"
    return 1
  fi
}

print_summary() {
  echo ""
  printf "Summary: ${_GREEN}%d passed${_RESET}, ${_RED}%d failed${_RESET}\n" "$PASS_COUNT" "$FAIL_COUNT"
  if (( FAIL_COUNT > 0 )); then
    return 1
  fi
  return 0
}
