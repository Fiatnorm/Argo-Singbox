#!/usr/bin/env bash
set -Eeuo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
NODES_CONFIG="$TEST_DIR/nodes.conf"
STATS_API_PORT=018085
printf 'Check|vless|/check|03011||global|||\n' >"$NODES_CONFIG"
printf '0\n' >"$TEST_DIR/count"
MODE=delayed
systemctl() {
  if [[ "$1" == show && "$*" == *MainPID* ]]; then printf '42\n'; return; fi
  if [[ "$1" == show ]]; then printf '2026-10-30 12:00:00 UTC\n'; return; fi
  [[ "$MODE" != inactive ]]
}
ss() {
  printf 'LISTEN 0 4096 127.0.0.1:18085 0.0.0.0:* users:(("sing-box",pid=42,fd=3))\n'
  case "$MODE" in
    missing-listener) ;;
    wrong-owner) printf 'LISTEN 0 4096 127.0.0.1:3011 0.0.0.0:* users:(("other",pid=421,fd=4))\n' ;;
    *) printf 'LISTEN 0 4096 127.0.0.1:3011 0.0.0.0:* users:(("sing-box",pid=42,fd=4))\n' ;;
  esac
}
sleep() { :; }
journalctl() {
  [[ "$*" == *'--since 2026-10-30 12:00:00 UTC'* ]] || return 1
  local count
  count="$(cat "$TEST_DIR/count")"
  count=$((count + 1)); printf '%s\n' "$count" >"$TEST_DIR/count"
  [[ "$MODE" == delayed && "$count" -ge 2 ]] || return 0
  printf 'INF Registered tunnel connection connIndex=0\n'
}
wait_for_services
[[ "$(cat "$TEST_DIR/count")" == 2 ]]
MODE=never
if wait_for_services; then printf 'unregistered tunnel accepted\n' >&2; exit 1; fi
MODE=inactive
if wait_for_services; then printf 'inactive service accepted\n' >&2; exit 1; fi
for MODE in missing-listener wrong-owner; do
  if wait_for_services "$CORE_SERVICE"; then printf 'unready core accepted: %s\n' "$MODE" >&2; exit 1; fi
done
MODE=missing-listener
report_runtime_config_failure "$CORE_SERVICE" >"$TEST_DIR/failure.log" 2>&1
grep -Fq "$CORE_SERVICE:" "$TEST_DIR/failure.log"
MODE=never
report_runtime_config_failure "$ARGO_SERVICE" >"$TEST_DIR/failure.log" 2>&1
grep -Fq "$ARGO_SERVICE:" "$TEST_DIR/failure.log"
wait_for_services nginx "$CORE_SERVICE"
printf '%s\n' SERVICE_READINESS_SMOKE_OK
