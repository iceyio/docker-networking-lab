#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LABS_DIR="$REPO_ROOT/labs"
NET_HOST_IMAGE="docker-networking-lab/net-host:latest"
NET_HOST_GHCR_IMAGE="${NET_HOST_GHCR_IMAGE:-ghcr.io/isaiah76/docker-networking-lab/net-host:latest}"
CLAB_IMAGE="${CLAB_IMAGE:-ghcr.io/srl-labs/clab:latest}"

if [[ -z "${SUDO+x}" ]]; then
  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    SUDO=""
  else
    SUDO="sudo"
  fi
fi

usage() {
  cat <<'EOF'
Usage: scripts/lab.sh <command> [args...]

Commands:
  build-image                  Build the shared net-host Docker image
  list                         List available labs
  deploy <lab>                 Deploy a lab topology
  destroy <lab>                Destroy a lab topology and clean up state
  verify <lab>                 Run the lab's verification script
  status <lab>                 Show Containerlab status for a lab
  shell <lab> <node> [--bash]  Open vtysh (FRR) or bash in a lab container
  capture <lab> <node> <iface> Capture packets on <node>:<iface> via net-host
EOF
}

run_clab() {
  if command -v containerlab >/dev/null 2>&1; then
    ${SUDO:+$SUDO }containerlab "$@"
  elif command -v clab >/dev/null 2>&1; then
    ${SUDO:+$SUDO }clab "$@"
  else
    local docker_sock="${DOCKER_SOCK:-/var/run/docker.sock}"
    local mounts=(
      -v "${docker_sock}:/var/run/docker.sock"
      -v /var/run/netns:/var/run/netns
      -v /etc/hosts:/etc/hosts
      -v /var/lib/docker/containers:/var/lib/docker/containers
      -v "${REPO_ROOT}:${REPO_ROOT}"
    )
    docker run --rm --privileged --network host --pid host \
      "${mounts[@]}" \
      -w "$REPO_ROOT" \
      "$CLAB_IMAGE" \
      /usr/bin/containerlab "$@"
  fi
}

resolve_lab_dir() {
  local lab="$1"
  local dir="$LABS_DIR/$lab"
  if [[ ! -f "$dir/topology.clab.yml" ]]; then
    echo "Error: lab '$lab' not found under $LABS_DIR" >&2
    exit 1
  fi
  echo "$dir"
}

topo_name() {
  local topo_file="$1"
  awk '/^name:[[:space:]]*/ { print $2; exit }' "$topo_file"
}

container_name() {
  local lab_dir="$1"
  local node="$2"
  local name
  name=$(topo_name "$lab_dir/topology.clab.yml")
  echo "clab-${name}-${node}"
}

cmd_build_image() {
  docker build -t "$NET_HOST_IMAGE" "$REPO_ROOT/images/net-host"
}

ensure_net_host_image() {
  if ! docker image inspect "$NET_HOST_IMAGE" >/dev/null 2>&1; then
    echo "Pulling $NET_HOST_GHCR_IMAGE..."
    if docker pull "$NET_HOST_GHCR_IMAGE" >/dev/null 2>&1; then
      docker tag "$NET_HOST_GHCR_IMAGE" "$NET_HOST_IMAGE"
    else
      echo "Pull unavailable; building $NET_HOST_IMAGE locally..."
      cmd_build_image
    fi
  fi
}

cmd_list() {
  local d name title
  for d in "$LABS_DIR"/*/; do
    [[ -f "${d}topology.clab.yml" ]] || continue
    name="$(basename "$d")"
    title=""
    if [[ -f "${d}README.md" ]]; then
      title="$(head -n 1 "${d}README.md" | sed 's/^# *//')"
    fi
    printf "%-25s %s\n" "$name" "$title"
  done
}

cmd_deploy() {
  local lab="${1:?Usage: lab.sh deploy <lab>}"
  local lab_dir
  lab_dir="$(resolve_lab_dir "$lab")"
  ensure_net_host_image
  run_clab deploy -t "$lab_dir/topology.clab.yml" --reconfigure
}

cmd_destroy() {
  local lab="${1:?Usage: lab.sh destroy <lab>}"
  local lab_dir
  lab_dir="$(resolve_lab_dir "$lab")"
  run_clab destroy -t "$lab_dir/topology.clab.yml" --cleanup
}

cmd_verify() {
  local lab="${1:?Usage: lab.sh verify <lab>}"
  local lab_dir
  lab_dir="$(resolve_lab_dir "$lab")"
  if [[ ! -x "$lab_dir/verify.sh" ]]; then
    echo "Error: $lab_dir/verify.sh is missing or not executable" >&2
    exit 1
  fi
  "$lab_dir/verify.sh"
}

cmd_status() {
  local lab="${1:?Usage: lab.sh status <lab>}"
  local lab_dir
  lab_dir="$(resolve_lab_dir "$lab")"
  run_clab inspect -t "$lab_dir/topology.clab.yml"
}

cmd_shell() {
  local lab="${1:?Usage: lab.sh shell <lab> <node> [--bash]}"
  local node="${2:?Usage: lab.sh shell <lab> <node> [--bash]}"
  local mode="${3:-}"
  local lab_dir cname
  lab_dir="$(resolve_lab_dir "$lab")"
  cname="$(container_name "$lab_dir" "$node")"

  if [[ "$mode" != "--bash" ]] && docker exec "$cname" sh -c 'command -v vtysh >/dev/null 2>&1'; then
    docker exec -it "$cname" vtysh
  else
    docker exec -it "$cname" bash
  fi
}

cmd_capture() {
  local lab="${1:?Usage: lab.sh capture <lab> <node> <iface>}"
  local node="${2:?Usage: lab.sh capture <lab> <node> <iface>}"
  local iface="${3:?Usage: lab.sh capture <lab> <node> <iface>}"
  local lab_dir cname
  lab_dir="$(resolve_lab_dir "$lab")"
  cname="$(container_name "$lab_dir" "$node")"
  ensure_net_host_image
  docker run --rm --net="container:${cname}" "$NET_HOST_IMAGE" tcpdump -l -e -nn -i "$iface"
}

main() {
  local cmd="${1:-}"
  if [[ -z "$cmd" || "$cmd" == "-h" || "$cmd" == "--help" ]]; then
    usage
    exit 0
  fi
  shift
  case "$cmd" in
    build-image) cmd_build_image "$@" ;;
    list)        cmd_list "$@" ;;
    deploy)      cmd_deploy "$@" ;;
    destroy)     cmd_destroy "$@" ;;
    verify)      cmd_verify "$@" ;;
    status)      cmd_status "$@" ;;
    shell)       cmd_shell "$@" ;;
    capture)     cmd_capture "$@" ;;
    *)
      echo "Unknown command: $cmd" >&2
      usage >&2
      exit 1
      ;;
  esac
}

main "$@"
