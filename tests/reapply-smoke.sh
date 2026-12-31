#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh TERM=dumb NO_COLOR=1
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
sandbox="$(mktemp -d)"
trap 'rm -rf -- "$sandbox"' EXIT
# Keep systemd units, the peer configuration and all generated assets isolated.
sed 's|/etc/|${sandbox}/etc/|g' "$root/argo-singbox.sh" >"$sandbox/fixture.sh"
source "$sandbox/fixture.sh"
trap 'rm -rf -- "$sandbox"' EXIT
mkdir -p "$sandbox/etc/systemd/system" "$sandbox/etc/nginx/conf.d" "$BIN_DIR"
require_root() { :; }
ensure_project_layout() { mkdir -p "$CONFIG_DIR" "$DATA_DIR" "$SUBSCRIPTION_DIR"; }
qrencode() { printf '<svg/>\n' >"$4"; }
nginx() { [[ "$1" == -t && ${fail_nginx:-0} == 0 ]]; }
systemctl() { printf '%s\n' "$*" >>"$sandbox/actions"; }
wait_for_services() { :; }
reload_origin() { systemctl reload nginx; }
ss() { if [[ "$*" == *:19003 && ${busy:-0} == 1 ]]; then echo occupied; fi; }
warp_proxy_listening() { return 0; }
check_warp_proxy_port() { :; }
detect_tcp_brutal() { IS_BRUTAL=false; }
core_check() { jq empty "$2"; }
ensure_project_layout
cat >"$ENV_FILE" <<'EOF'
UUID=11111111-1111-4111-8111-111111111111
ARGO_DOMAIN=tunnel.example.com
ARGO_TOKEN=test-token
OUTBOUND_IP_FAMILY=ipv4
WARP_ENABLED=1
WARP_DOMAINS=example.com
EOF
printf 'SERVER_PORT=44\0003\n' >"$sandbox/nul.env"
if (load_config_file "$sandbox/nul.env") >"$sandbox/error" 2>&1; then exit 1; fi
grep -q 'NUL' "$sandbox/error"
load_env
ORIGIN_PORT=08080 ensure_nodes_config
[[ "$(cut -d'|' -f4 <"$NODES_CONFIG" | head -1)" == 8081 ]]
awk -F'|' 'NF != 9 || $6 != "global" || $7 $8 $9 != "" {exit 1}' "$NODES_CONFIG"
cat >"$NODES_CONFIG" <<'EOF'
Last|vless|/last|19002|direct|off|||
First|trojan|/first|19001|direct:ipv4|custom|||warp:ipv6
EOF
write_sing_box_config
write_nginx_config
write_services
unit="$sandbox/etc/systemd/system/$ARGO_SERVICE.service"
touch -t 200001010000 "$unit"
unit_time="$(stat -c %Y "$unit")"
generate_nodes
: >"$sandbox/actions"
(
  flock() { return 1; }
  if (begin_config_change) >"$sandbox/busy-lock" 2>&1; then exit 1; fi
  grep -Fq '另一个配置操作正在运行.' "$sandbox/busy-lock"
)
reapply_config
[[ -z "${CONFIG_LOCK_FD:-}" ]]
check_last_good
(
  mkdir "$sandbox/edited"
  cp "$ENV_FILE" "$sandbox/edited/${ENV_FILE##*/}"
  printf '# fixture-secret\n' >>"$sandbox/edited/${ENV_FILE##*/}"
  if ENV_FILE="$sandbox/edited/${ENV_FILE##*/}" check_last_good >"$sandbox/drift"; then exit 1; fi
  grep -Fq "${ENV_FILE##*/}" "$sandbox/drift"
  ! grep -Fq 'fixture-secret' "$sandbox/drift"
)
[[ "$(stat -c %Y "$unit")" == "$unit_time" ]]
[[ ! -s "$sandbox/actions" ]]
jq -e '[.inbounds[].tag] == ["Last","First"] and all(.route.rules[]; .outbound != "warp")' "$SING_BOX_CONFIG" >/dev/null
jq -e '[.outbounds[:2][].tag] == ["Last","First"]' "$SUB_SING_BOX_FILE" >/dev/null
base64 -d "$SUB_BASE64_FILE" | cmp - "$NODES_FILE"
[[ "$(head -n1 "$SUB_FILE")" == vless://* ]]
[[ "$(grep -m1 'name:' "$SUB_CLASH_FILE")" == *Last* ]]
cp "$SING_BOX_CONFIG" "$sandbox/original"
cp "$NGINX_CONFIG" "$sandbox/nginx"
sed -i 's/19002/19003/;s/off|||/global|||/' "$NODES_CONFIG"
for failure in busy fail_nginx; do
  if (export "$failure=1"; reapply_config) >/dev/null 2>&1; then exit 1; fi
  cmp "$sandbox/original" "$SING_BOX_CONFIG"
  cmp "$sandbox/nginx" "$NGINX_CONFIG"
  cmp "$SUB_FILE" "$NODES_FILE"
  grep -q 19003 "$NODES_CONFIG"
  [[ ! -s "$sandbox/actions" ]]
done
# A failed restart must check the restored listeners, not the edited port.
if (
  report_runtime_config_failure() { :; }
  wait_for_services() {
    [[ "${rollback_ports:-}" == *19002* && "$rollback_ports" != *19003* ]] || return 1
    touch "$sandbox/old-ports"
  }
  reapply_config
) >"$sandbox/restart" 2>&1; then exit 1; fi
[[ -f "$sandbox/old-ports" ]]
grep -q '已恢复运行文件' "$sandbox/restart"
cmp "$sandbox/original" "$SING_BOX_CONFIG"
grep -q 19003 "$NODES_CONFIG"
: >"$sandbox/actions"
reapply_config
grep -q 19003 "$SING_BOX_CONFIG"
grep -q 19003 "$NGINX_CONFIG"
grep -q "restart $CORE_SERVICE" "$sandbox/actions"
grep -q 'reload nginx' "$sandbox/actions"
if grep -q "$ARGO_SERVICE" "$sandbox/actions"; then exit 1; fi
jq -e 'any(.route.rules[]; .outbound == "warp" and .inbound == ["Last"])' "$SING_BOX_CONFIG" >/dev/null
sed -i 's/^WARP_ENABLED=.*/WARP_ENABLED=0/' "$ENV_FILE"
reapply_config
jq -e 'all(.outbounds[]; .tag != "warp")' "$SING_BOX_CONFIG" >/dev/null
grep -Fq 'custom|||warp:ipv6' "$NODES_CONFIG"
# Enable WARP before editing node policies and round-trip the complete row.
touch "$MANAGED_FILE"
(
  detect_public_ips() { PUBLIC_IPV4=192.0.2.2; PUBLIC_IPV6=""; }
  begin_config_change() { :; }
  apply_runtime_config() { :; }
  traffic_rename_tag() { :; }
  add_node_profile <<<$'Extra\nvless\n/extra\n19004\nhttp://user:pass@proxy.example.com:8080\n'
  grep -Fxq 'Extra|vless|/extra|19004|http://user:pass@proxy.example.com:8080|global|||' "$NODES_CONFIG"
  edit_node_profile >"$sandbox/proxy" <<<$'Extra\nRenamed\n\n\n\n'
  grep -Fq '节点代理 [已配置 HTTP]' "$sandbox/proxy"
  if (WARP_ENABLED=0 edit_node_warp <<<Renamed) >/dev/null 2>&1; then exit 1; fi
  WARP_ENABLED=1 edit_node_warp <<<$'Renamed\nCustom\nAll\nwarp-IPv6'
  grep -Fxq 'Renamed|vless|/extra|19004|http://user:pass@proxy.example.com:8080|custom|all||warp:ipv6' "$NODES_CONFIG"
  WARP_ENABLED=1 edit_node_warp >"$sandbox/policy" <<<$'Renamed\n\n\n'
  grep -Eq '^WARP 分流 +Custom$' "$sandbox/policy"
  grep -Eq '^WARP 出口 +warp-IPv6$' "$sandbox/policy"
  grep -Fq '分流模式 [Custom]' "$sandbox/policy"
  list_node_profiles >"$sandbox/list"
  grep -Eq '^Renamed.*Custom$' "$sandbox/list"
  if grep -Fq 'user:pass' "$sandbox/list"; then exit 1; fi
  (
    printf '%s\n' first second third >"$sandbox/links"
    NODES_FILE="$sandbox/links"
    qrencode() { :; }
    show_subscription_nodes >"$sandbox/raw"
    grep -Fxq third "$sandbox/raw"
    if grep -Fq WARP "$sandbox/raw"; then exit 1; fi
    edit_node_profile <<<$'Renamed\n\n\n\n\ndIrEcT'
    grep -Fxq 'Renamed|vless|/extra|19004|direct:ipv4|custom|all||warp:ipv6' "$NODES_CONFIG"
  )
  cp "$NODES_CONFIG" "$sandbox/saved"
  backup_project "$sandbox/export.tar.gz"
  delete_node_profile <<<$'Renamed\ny'
  if grep -q 'Renamed' "$NODES_CONFIG"; then exit 1; fi
  restore_project "$sandbox/export.tar.gz"
  cmp "$sandbox/saved" "$NODES_CONFIG"
  mkdir "$sandbox/argo-singbox-nodes-backup"
  printf 'Old|vless|/old|19008|direct\n' >"$sandbox/argo-singbox-nodes-backup/nodes.conf"
  tar -C "$sandbox" -czf "$sandbox/old.tar.gz" argo-singbox-nodes-backup
  if restore_project "$sandbox/old.tar.gz" >"$sandbox/error" 2>&1; then exit 1; fi
  grep -q '节点配置需要九个字段' "$sandbox/error"
  cmp "$sandbox/saved" "$NODES_CONFIG"
) >/dev/null
sed -i 's/^WARP_ENABLED=.*/WARP_ENABLED=1/' "$ENV_FILE"
reapply_config
jq -e 'any(.route.rules[]; .outbound == "warp" and .inbound == ["Renamed"])' "$SING_BOX_CONFIG" >/dev/null
: >"$sandbox/actions"
cp "$SING_BOX_CONFIG" "$sandbox/original"
printf 'WARP_NODE_RULES=""\n' >>"$ENV_FILE"
if (reapply_config) >"$sandbox/error" 2>&1; then exit 1; fi
grep -q 'WARP_NODE_RULES' "$sandbox/error"
cmp "$sandbox/original" "$SING_BOX_CONFIG"
[[ ! -s "$sandbox/actions" ]]
echo REAPPLY_SMOKE_OK
