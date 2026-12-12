#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
ENV_FILE="$TEST_DIR/env" NODES_CONFIG="$TEST_DIR/nodes.conf"
SING_BOX_CONFIG="$TEST_DIR/sing-box.json" SUB_FILE="$TEST_DIR/subscription.txt"
config_transaction_files() { printf '%s|600\n' "$ENV_FILE" "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE"; }
runtime_config_files() { printf '%s|600\n' "$SING_BOX_CONFIG"; }
load_env() { :; }
report_runtime_config_failure() { :; }
systemctl() { printf '%s\n' "$*" >>"$TEST_DIR/systemctl"; }
wait_for_services() { [[ "$FAIL_STAGE" != restart ]]; }
save_env() { printf 'new env\n' >"$ENV_FILE"; }
write_sing_box_config() {
  if [[ "$FAIL_STAGE" != subscription_only ]]; then
    printf 'new config\n' >"$SING_BOX_CONFIG"
  fi
  [[ "$FAIL_STAGE" != validation ]] || die "validation failure"
}
generate_nodes() { printf 'new subscription\n' >"$SUB_FILE"; [[ "$FAIL_STAGE" != generation ]]; }
write_nginx_config() { :; }
write_services() { :; }
for FAIL_STAGE in validation generation restart; do
  : >"$TEST_DIR/systemctl"
  printf 'original env\n' >"$ENV_FILE"
  printf 'original nodes\n' >"$NODES_CONFIG"
  printf 'original config\n' >"$SING_BOX_CONFIG"
  rm -f "$SUB_FILE"
  if (begin_config_change; apply_runtime_config) >"$TEST_DIR/result" 2>&1; then
    printf 'failed transaction unexpectedly accepted\n' >&2
    exit 1
  fi
  [[ "$(cat "$ENV_FILE")" == 'original env' ]]
  [[ "$(cat "$NODES_CONFIG")" == 'original nodes' ]]
  [[ "$(cat "$SING_BOX_CONFIG")" == 'original config' ]]
  [[ ! -e "$SUB_FILE" ]]
  grep -Fq '已恢复修改前配置' "$TEST_DIR/result"
  if [[ "$FAIL_STAGE" == restart ]]; then
    [[ "$(grep -c '^restart ' "$TEST_DIR/systemctl")" == 2 ]]
  else
    [[ ! -s "$TEST_DIR/systemctl" ]]
  fi
done
: >"$TEST_DIR/systemctl"
FAIL_STAGE=subscription_only
begin_config_change
apply_runtime_config >/dev/null
[[ ! -s "$TEST_DIR/systemctl" && -f "$SUB_FILE" ]]

FAIL_STAGE=success
begin_config_change
apply_runtime_config >/dev/null
[[ "$(cat "$ENV_FILE")" == 'new env' && -f "$SUB_FILE" && -z "${CONFIG_SNAPSHOT:-}" ]]
[[ "$(grep -c '^restart ' "$TEST_DIR/systemctl")" == 1 ]]
printf '%s\n' CONFIG_TRANSACTION_SMOKE_OK
