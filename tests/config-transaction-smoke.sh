#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
CONFIG_DIR="$TEST_DIR" DATA_DIR="$TEST_DIR"
ENV_FILE="$TEST_DIR/env" NODES_CONFIG="$TEST_DIR/nodes.conf"
SING_BOX_CONFIG="$TEST_DIR/sing-box.json" SUB_FILE="$TEST_DIR/subscription.txt" NGINX_CONFIG="$TEST_DIR/nginx.conf"
config_transaction_files() { printf '%s|600\n' "$ENV_FILE" "$NODES_CONFIG" "$SING_BOX_CONFIG" "$SUB_FILE" "$NGINX_CONFIG"; }
ARGO_UNIT="$TEST_DIR/$ARGO_SERVICE.service"
runtime_config_files() { printf '%s|600\n' "$SING_BOX_CONFIG" "$NGINX_CONFIG" "$ARGO_UNIT"; }
load_env() { :; }
report_runtime_config_failure() { :; }
systemctl() { printf '%s\n' "$*" >>"$TEST_DIR/systemctl"; }
wait_for_services() {
  [[ "$FAIL_STAGE" != restart ]] || [[ "$(grep -c '^restart ' "$TEST_DIR/systemctl")" == 2 ]]
}
save_env() { printf 'new env\n' >"$ENV_FILE"; }
write_sing_box_config() {
  if [[ "$FAIL_STAGE" != subscription_only && "$FAIL_STAGE" != tunnel ]]; then
    printf 'new config\n' >"$SING_BOX_CONFIG"
  fi
  [[ "$FAIL_STAGE" != validation ]] || die "validation failure"
}
generate_nodes() { printf 'new subscription\n' >"$SUB_FILE"; [[ "$FAIL_STAGE" != generation ]]; }
write_nginx_config() {
  if [[ "$FAIL_STAGE" == nginx ]]; then printf 'new nginx\n' >"$NGINX_CONFIG"; fi
}
reload_origin() { systemctl reload nginx; }
check_changed_listeners() { [[ "$FAIL_STAGE" != occupied ]]; }
write_services() {
  if [[ "$FAIL_STAGE" == tunnel ]]; then printf 'new token\n' >"$ARGO_UNIT"; fi
}
for FAIL_STAGE in validation occupied generation restart; do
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
{
  read_input '最终输入: ' reply <<< yes
  apply_runtime_config
} >"$TEST_DIR/spacing-output"
awk '/最终输入/ {prompt = NR} /应用配置/ {matched = NR == prompt + 2 && previous == ""} {previous = $0} END {exit !matched}' \
  "$TEST_DIR/spacing-output"
[[ "$(cat "$ENV_FILE")" == 'new env' && -f "$SUB_FILE" && -z "${CONFIG_SNAPSHOT:-}" ]]
[[ "$(cat "$TEST_DIR/systemctl")" == "restart $CORE_SERVICE" ]]
if grep -q '^restart .*nginx' "$TEST_DIR/systemctl"; then exit 1; fi
: >"$TEST_DIR/systemctl"
FAIL_STAGE=nginx
begin_config_change
apply_runtime_config >/dev/null
[[ "$(cat "$TEST_DIR/systemctl")" == 'reload nginx' ]]
: >"$TEST_DIR/systemctl"
FAIL_STAGE=tunnel
begin_config_change
apply_runtime_config >/dev/null
[[ "$(cat "$TEST_DIR/systemctl")" == "$(printf 'daemon-reload\nrestart %s' "$ARGO_SERVICE")" ]]
tar -xOf "$DATA_DIR/last-good.tar" "${ENV_FILE##*/}" | cmp - "$ENV_FILE"
tar -xOf "$DATA_DIR/last-good.tar" nodes.conf | cmp - "$NODES_CONFIG"
cp "$DATA_DIR/last-good.tar" "$DATA_DIR/saved.tar"
if (ENV_FILE="$TEST_DIR/missing" save_last_good) 2>/dev/null; then exit 1; fi
cmp "$DATA_DIR/saved.tar" "$DATA_DIR/last-good.tar"
printf '%s\n' CONFIG_TRANSACTION_SMOKE_OK
