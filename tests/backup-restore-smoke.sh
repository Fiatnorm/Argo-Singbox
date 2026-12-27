#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh NO_COLOR=1 TERM=dumb

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TEST_DIR"' EXIT

WORK_DIR="$TEST_DIR/work"
CONFIG_DIR="$WORK_DIR/config"
DATA_DIR="$WORK_DIR/data"
RULE_SET_DIR="$DATA_DIR/rule-set"
SUBSCRIPTION_DIR="$WORK_DIR/subscriptions"
ENV_FILE="$CONFIG_DIR/env"
NODES_CONFIG="$CONFIG_DIR/nodes.conf"
SING_BOX_CONFIG="$CONFIG_DIR/sing-box.json"
NGINX_CONFIG="$CONFIG_DIR/nginx.conf"
SUB_FILE="$SUBSCRIPTION_DIR/subscription.txt"
BACKUP_DIR="$WORK_DIR/backup"
MANAGED_FILE="$WORK_DIR/managed"
ensure_project_layout() { mkdir -p "$CONFIG_DIR" "$RULE_SET_DIR" "$SUBSCRIPTION_DIR"; }
ensure_project_layout
touch "$MANAGED_FILE"
cat >"$ENV_FILE" <<'EOF'
UUID=11111111-1111-4111-8111-111111111111
ARGO_DOMAIN=tunnel.example.com
ARGO_TOKEN=test-token
ORIGIN_PORT=3010
STATS_API_PORT=18085
EOF

require_root() { :; }
runtime_config_files() { printf '%s|600\n' "$SING_BOX_CONFIG"; }
config_transaction_files() { printf '%s|600\n' "$ENV_FILE" "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE"; }
write_sing_box_config() { cp "$NODES_CONFIG" "$SING_BOX_CONFIG"; }
generate_nodes() { cp "$NODES_CONFIG" "$SUB_FILE"; }
write_nginx_config() { :; }
write_services() { :; }
systemctl() { :; }
ss() { :; }
report_runtime_config_failure() { :; }
wait_for_services() { [[ "${RESTART_FAIL:-0}" != 1 ]]; }

printf 'Backup|vless|/backup|3011||custom|all||warp:ipv6\n' >"$NODES_CONFIG"
archive="$TEST_DIR/nodes.tar.gz"
(unset ORIGIN_PORT STATS_API_PORT WARP_ENABLED WARP_PROXY_PORT; backup_restore_menu) \
  <<<"$(printf '1\n%s' "$archive")" >"$TEST_DIR/backup.log"
[[ -s "$archive" ]]

printf 'Current|vmess|/current|3012||global|||\n' >"$NODES_CONFIG"
write_sing_box_config
generate_nodes
cp "$NODES_CONFIG" "$TEST_DIR/original"

mkdir "$TEST_DIR/argo-singbox-nodes-backup"
printf 'Conflict|trojan|/conflict|18085||global|||\n' >"$TEST_DIR/argo-singbox-nodes-backup/nodes.conf"
invalid_archive="$TEST_DIR/conflict.tar.gz"
tar -C "$TEST_DIR" -czf "$invalid_archive" argo-singbox-nodes-backup
if (backup_restore_menu) <<<"$(printf '2\n%s' "$invalid_archive")" >"$TEST_DIR/conflict.log" 2>&1; then
  printf 'conflicting archive unexpectedly restored\n' >&2
  exit 1
fi
grep -Fq '节点端口与流量统计 API 端口冲突' "$TEST_DIR/conflict.log"
for file in "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE"; do cmp "$TEST_DIR/original" "$file"; done

if (RESTART_FAIL=1; backup_restore_menu) <<<"$(printf '2\n%s' "$archive")" >"$TEST_DIR/restart.log" 2>&1; then
  printf 'archive restore with failed service restart unexpectedly succeeded\n' >&2
  exit 1
fi
grep -Fq '已恢复原配置, 服务未能恢复运行.' "$TEST_DIR/restart.log"
for file in "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE"; do cmp "$TEST_DIR/original" "$file"; done

(unset ORIGIN_PORT STATS_API_PORT WARP_ENABLED WARP_PROXY_PORT; backup_restore_menu) \
  <<<"$(printf '2\n%s' "$archive")" >"$TEST_DIR/restore.log"
tar -xOzf "$archive" argo-singbox-nodes-backup/nodes.conf >"$TEST_DIR/expected"
for file in "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE"; do cmp "$TEST_DIR/expected" "$file"; done
printf '%s\n' BACKUP_RESTORE_SMOKE_OK
