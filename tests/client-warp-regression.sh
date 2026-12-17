#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh NO_COLOR=1 TERM=dumb
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
WORK_DIR="$TEST_DIR/work"
CONFIG_DIR="$WORK_DIR/config" DATA_DIR="$WORK_DIR/data" SUBSCRIPTION_DIR="$WORK_DIR/subscriptions"
ENV_FILE="$CONFIG_DIR/argo-singbox.env" NODES_CONFIG="$CONFIG_DIR/nodes.conf"
PEER_ENV_FILE="$TEST_DIR/peer.env"
NODES_FILE="$DATA_DIR/nodes.txt" SING_BOX_CONFIG="$CONFIG_DIR/sing-box.json"
SUB_FILE="$SUBSCRIPTION_DIR/subscription.txt" SUB_BASE64_FILE="$SUBSCRIPTION_DIR/subscription.base64"
SUB_CLASH_FILE="$SUBSCRIPTION_DIR/subscription.clash.yaml" SUB_SING_BOX_FILE="$SUBSCRIPTION_DIR/subscription.sing-box.json"
SUB_AUTO_QR_FILE="$SUBSCRIPTION_DIR/subscription.auto.svg" RULE_SET_DIR="$DATA_DIR/rule-set"
mkdir -p "$CONFIG_DIR" "$DATA_DIR" "$SUBSCRIPTION_DIR" "$RULE_SET_DIR"
ensure_project_layout() { :; }
core_check() { jq empty "$2"; }
detect_tcp_brutal() { IS_BRUTAL=false; }
qrencode() { while (($#)); do if [[ "$1" == -o ]]; then printf '<svg/>\n' >"$2"; return; fi; shift; done; }
UUID=11111111-1111-4111-8111-111111111111 ARGO_DOMAIN=tunnel.example.com SERVER=polestar.com SERVER_PORT=0443
ARGO_TOKEN=test-token ORIGIN_PORT=03010 STATS_API_PORT=018085
WARP_ENABLED=1 WARP_PROXY_PORT=040000 WARP_DOMAINS=example.com WARP_GEOSITES=''
OUTBOUND_IP_FAMILY=ipv4 MULTIPLEX_ENABLED=1 TCP_BRUTAL_ENABLED=0 BRUTAL_UP_MBPS=1000 BRUTAL_DOWN_MBPS=1000
cat >"$NODES_CONFIG" <<'EOF'
US "Premium" (02)|vless|/quoted|03011|http://user:pass@proxy.example.com:8080
Back\slash|vmess|/slash|03012|socks5://user:pass@proxy.example.com:1080
Third|trojan|/third|03013|
EOF
validate_environment
[[ "$SERVER_PORT:$ORIGIN_PORT:$STATS_API_PORT:$WARP_PROXY_PORT" == 443:3010:18085:40000 ]]
printf "WARP_ENABLED='1'\nWARP_PROXY_PORT='40001'\n" >"$PEER_ENV_FILE"
[[ "$(peer_warp_port)" == 40001 ]]
if (validate_shared_warp_port >/dev/null 2>&1); then exit 1; fi
WARP_PROXY_PORT=40001 validate_shared_warp_port
rm -f "$PEER_ENV_FILE"
validate_nodes_config
grep -Fq '|3011|' "$NODES_CONFIG"
cp "$NODES_CONFIG" "$TEST_DIR/valid.nodes"
printf 'Duplicate|trojan|/duplicate|03011|\n' >>"$NODES_CONFIG"
if (validate_nodes_config >/dev/null 2>&1); then printf 'duplicate numeric port accepted\n' >&2; exit 1; fi
cp "$TEST_DIR/valid.nodes" "$NODES_CONFIG"
for invalid in 0 0000 65536 99999999999999999999999999 1e3 -1; do
  if valid_port "$invalid"; then printf 'invalid port accepted: %s\n' "$invalid" >&2; exit 1; fi
done
for fingerprint in chrome firefox; do
  CLIENT_FINGERPRINT="$fingerprint"
  for family in ipv4 ipv6; do
    WARP_IP_FAMILY="$family"
    write_sing_box_config
    generate_nodes
    jq -e --arg family "${family}_only" '
      [.inbounds[].tag] == ["US \"Premium\" (02)", "Back\\slash", "Third"] and
      any(.route.rules[]; .action == "resolve" and .strategy == $family and .domain_suffix == ["example.com"]) and
      any(.route.rules[]; .inbound == ["US \"Premium\" (02)"] and .network == "udp" and .action == "reject") and
      (.route.rules | map(.action) | index("resolve")) < (.route.rules | map(.outbound) | index("warp"))
    ' "$SING_BOX_CONFIG" >/dev/null
    jq -e --arg fp "$fingerprint" '
      .ntp.enabled and .ntp.domain_resolver == "local" and (.ntp | has("detour") | not) and .inbounds[0].type == "tun" and
      .inbounds[0].auto_route and .route.auto_detect_interface and .route.final == "PROXY" and
      .route.default_domain_resolver == "local" and .dns.final == "remote" and
      any(.outbounds[]; .type == "selector" and .tag == "PROXY") and
      any(.outbounds[]; .type == "urltest" and .tag == "AUTO") and
      all(.outbounds[] | select(.tls); .tls.utls.enabled and .tls.utls.fingerprint == $fp and (.tls.insecure | not)) and
      any(.outbounds[]; .tag == "US \"Premium\" (02)" and .network == "tcp")
    ' "$SUB_SING_BOX_FILE" >/dev/null
    grep -Fq "client-fingerprint: $fingerprint" "$SUB_CLASH_FILE"
    grep -F 'name: "US' "$SUB_CLASH_FILE" | grep -Fq 'udp: false'
    grep -Fq "fp=$fingerprint" "$NODES_FILE"
    vmess="$(sed -n 's|^vmess://||p' "$NODES_FILE" | base64 -d)"
    jq -e --arg fp "$fingerprint" '.fp == $fp and .ps == "Back\\slash"' <<<"$vmess" >/dev/null
    if [[ -n "${SING_BOX_TEST_BINARY:-}" ]]; then
      "$SING_BOX_TEST_BINARY" check -c "$SING_BOX_CONFIG"
      "$SING_BOX_TEST_BINARY" check -c "$SUB_SING_BOX_FILE"
    fi
  done
done
if [[ -n "${AGS_TEST_OUTPUT_DIR:-}" ]]; then
  mkdir -p "$AGS_TEST_OUTPUT_DIR"
  cp "$SING_BOX_CONFIG" "$AGS_TEST_OUTPUT_DIR/server.json"
  cp "$SUB_SING_BOX_FILE" "$AGS_TEST_OUTPUT_DIR/client.json"
fi
# Independent policies exclude that inbound from global rules, including global hits.
set_node_warp_rule 'US "Premium" (02)' "$(normalize_node_warp_rule ipv4 all '')"
set_node_warp_rule 'Back\slash' "$(normalize_node_warp_rule ipv6 private.test openai)"
printf 'test ruleset\n' >"$RULE_SET_DIR/geosite-openai.srs"
write_sing_box_config
jq -e '
  [.route.rules[] | select(.outbound == "warp" and .domain_suffix == ["example.com"]) | .inbound] == [["Third"]] and
  any(.route.rules[]; .inbound == ["US \"Premium\" (02)"] and .action == "resolve" and .strategy == "ipv4_only" and (has("domain_suffix") | not)) and
  any(.route.rules[]; .inbound == ["US \"Premium\" (02)"] and .action == "route" and .outbound == "warp" and (has("domain_suffix") | not)) and
  any(.route.rules[]; .inbound == ["Back\\slash"] and .action == "resolve" and .strategy == "ipv6_only" and .domain_suffix == ["private.test"]) and
  any(.route.rules[]; .inbound == ["Back\\slash"] and .outbound == "warp" and .rule_set == ["geosite-openai"]) and
  any(.route.rules[]; .inbound == ["Back\\slash"] and .outbound == "socks-Back\\slash" and (has("domain_suffix") | not)) and
  any(.route.rule_set[]; .tag == "geosite-openai")
' "$SING_BOX_CONFIG" >/dev/null
if [[ -n "${AGS_TEST_OUTPUT_DIR:-}" ]]; then
  cp "$SING_BOX_CONFIG" "$AGS_TEST_OUTPUT_DIR/node-warp.json"
fi
save_env
WARP_NODE_RULES=""
load_env
[[ "$(node_warp_rule 'Back\slash')" == ipv6:private.test:openai ]]
set_node_warp_rule 'Back\slash' ''
write_sing_box_config
jq -e '
  any(.route.rules[]; .inbound == ["Back\\slash"] and .outbound == "warp" and .domain_suffix == ["example.com"]) and
  ((.route.rule_set // []) | length == 0)
' "$SING_BOX_CONFIG" >/dev/null
if [[ -n "${AGS_TEST_OUTPUT_DIR:-}" ]]; then
  cp "$SING_BOX_CONFIG" "$AGS_TEST_OUTPUT_DIR/node-warp-restored.json"
fi
set_node_warp_rule 'US "Premium" (02)' ''
if (normalize_node_warp_rule ipv4 'all,example.com' '' >/dev/null 2>&1); then exit 1; fi

begin_config_change() { :; }
apply_runtime_config() { :; }
# Disabled global and node menus reject changes before prompting.
for menu_option in {2..6}; do
  if (WARP_ENABLED=0; configure_warp <<<"$menu_option") >"$TEST_DIR/warp-disabled" 2>&1; then exit 1; fi
  grep -Fq '请先启用 WARP 分流.' "$TEST_DIR/warp-disabled"
done

# A retained WARP listener is reusable, but mixed or foreign ownership is a conflict.
systemctl() {
  case "$*" in
    'is-active --quiet warp-svc') return 0 ;;
    'show warp-svc -p MainPID --value') printf '42\n' ;;
    *) return 1 ;;
  esac
}
ss() { if [[ "$*" == '-lntpH sport = :40001' ]]; then printf '%s' "$test_listeners"; fi; }
test_listeners=""
WARP_PROXY_PORT=40001 check_warp_proxy_port
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
test_listeners='LISTEN 0 128 127.0.0.1:40001 0.0.0.0:* users:(("warp-svc",pid=42,fd=9))'
WARP_PROXY_PORT=40001 check_warp_proxy_port
WARP_PROXY_PORT=40001 warp_proxy_listening
loopback_listeners="$test_listeners"
test_listeners="${test_listeners/127.0.0.1/0.0.0.0}"
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
test_listeners="$loopback_listeners"
mkdir "$TEST_DIR/warp-disabled-snapshot"
printf "WARP_ENABLED='0'\nWARP_PROXY_PORT='40001'\n" >"$TEST_DIR/warp-disabled-snapshot/${ENV_FILE##*/}"
WARP_PROXY_PORT=40001 check_changed_listeners "$TEST_DIR/warp-disabled-snapshot"
test_listeners+=$'\nLISTEN 0 128 [::]:40001 [::]:* users:(("other",pid=420,fd=9))'
if WARP_PROXY_PORT=40001 warp_proxy_listening; then exit 1; fi
if WARP_PROXY_PORT=40001 check_warp_proxy_port >"$TEST_DIR/warp-port" 2>&1; then exit 1; fi
grep -Fq '配置所需的本地端口已被占用: 40001' "$TEST_DIR/warp-port"
unset -f systemctl ss

# New node policies start empty, even when both types of global rule are configured.
WARP_IP_FAMILY=ipv6 WARP_GEOSITES=google
detect_public_ips() { PUBLIC_IPV4=203.0.113.1 PUBLIC_IPV6=""; }
configure_node_warp >"$TEST_DIR/warp-menu" <<'EOF'
Third



EOF
grep -Eq '^Third.*全局$' "$TEST_DIR/warp-menu"
awk '
  /^▸ 选择节点/ {selection = previous == ""}
  /^◆ .*Third WARP 配置 +Enter · 默认 \| 0 · 退出$/ {title = selection && previous == ""}
  /^▸ 设置独立规则/ {configuration = title}
  {previous = $0}
  END {exit !configuration}
' "$TEST_DIR/warp-menu"
if grep -Eq '请选择:|^ *1 +设置独立规则' "$TEST_DIR/warp-menu"; then exit 1; fi
grep -Fq 'All 匹配全部目标网站，None 取消.' "$TEST_DIR/warp-menu"
grep -Fq 'WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv4]:' "$TEST_DIR/warp-menu"
[[ "$(node_warp_rule 'Third')" == ipv4:: ]]
[[ "$WARP_DOMAINS" == example.com && "$WARP_GEOSITES" == google && "$WARP_IP_FAMILY" == ipv6 ]]
WARP_IP_FAMILY=ipv4 WARP_GEOSITES=""
configure_node_warp >"$TEST_DIR/warp-domains" <<'EOF'
Third
1
1
extra.test
EOF
grep -Eq '^◆ .*Third WARP 域名 +Enter · 默认 \| 0 · 退出$' "$TEST_DIR/warp-domains"
grep -Eq '^节点标签 +Third$' "$TEST_DIR/warp-domains"
grep -Eq '^WARP 状态 +独立$' "$TEST_DIR/warp-domains"
configure_node_warp >"$TEST_DIR/warp-geosite" <<'EOF'
Third
2
1
openai
EOF
grep -Eq '^◆ .*Third WARP geosite +Enter · 默认 \| 0 · 退出$' "$TEST_DIR/warp-geosite"
configure_node_warp >"$TEST_DIR/warp-egress" <<'EOF'
Third
3
2
EOF
grep -Eq '^◆ .*Third WARP 出口 +Enter · 默认 \| 0 · 退出$' "$TEST_DIR/warp-egress"
[[ "$(node_warp_rule 'Third')" == ipv6:extra.test:openai ]]
configure_node_warp >/dev/null <<'EOF'
Third
2
2
openai
EOF
[[ "$(node_warp_rule 'Third')" == ipv6:extra.test: ]]
configure_node_warp >"$TEST_DIR/warp-menu" <<'EOF'
Third
1
1
aLl
EOF
grep -Eq '^Third.*独立$' "$TEST_DIR/warp-menu"
[[ "$(node_warp_rule 'Third')" == ipv6:all: && "$WARP_DOMAINS" == example.com ]]
configure_node_warp >/dev/null <<'EOF'
Third
1
1
 NoNe
EOF
[[ "$(node_warp_rule 'Third')" == ipv6:: ]]
configure_node_warp >/dev/null <<'EOF'
Third
4
EOF
[[ -z "$(node_warp_rule 'Third')" ]]
configure_node_warp >/dev/null <<'EOF'
Third
All


EOF
[[ "$(node_warp_rule 'Third')" == ipv4:all: ]]
configure_node_warp >/dev/null <<'EOF'
Third
1
2
None
EOF
[[ "$(node_warp_rule 'Third')" == ipv4:: ]]
configure_node_warp >/dev/null <<'EOF'
Third
4
EOF
[[ -z "$(node_warp_rule 'Third')" ]]
brand 'WARP geosite' default 'Long-node-label-1234567890' >"$TEST_DIR/long-title"
grep -Eq '^◆ .*Long-node-label-1234567890 WARP geosite +Enter · 默认 \| 0 · 退出$' "$TEST_DIR/long-title"
(
  WARP_ENABLED=0 WARP_IP_FAMILY=ipv6
  apply_runtime_config() { printf 'APPLIED:%s:%s:%s\n' "$WARP_ENABLED" "$WARP_IP_FAMILY" "$2"; }
  configure_warp >"$TEST_DIR/warp-enable" <<'EOF'
1




EOF
  grep -Fq 'APPLIED:1:ipv4:prompt' "$TEST_DIR/warp-enable"
  WARP_ENABLED=0
  configure_warp >"$TEST_DIR/warp-enable" <<'EOF'
1



warp-IPv6
EOF
  grep -Fq 'APPLIED:1:ipv6:prompt' "$TEST_DIR/warp-enable"
)

WARP_IP_FAMILY=ipv6
# Save/load round trip is literal, and shell expressions are never executed.
save_env
CLIENT_FINGERPRINT=chrome WARP_IP_FAMILY=ipv4
load_env
[[ "$CLIENT_FINGERPRINT:$WARP_IP_FAMILY" == firefox:ipv6 ]]
printf 'ARGO_TOKEN=$(touch %s)\n' "$TEST_DIR/injected" >"$ENV_FILE"
(load_env >/dev/null 2>&1) || true
[[ ! -e "$TEST_DIR/injected" ]]
# A multi-host tunnel log must not rewrite the configured domain or generate files.
systemctl() { printf '2026-10-30 10:00:00 UTC\n'; }
journalctl() { printf '%s\n' '{"hostname":"tunnel.example.com"}' '{"hostname":"other.example.com"}'; }
save_env() { printf 'unexpected save\n' >&2; exit 1; }
sync_argo_domain >"$TEST_DIR/domain-warning"
[[ "$ARGO_DOMAIN" == tunnel.example.com ]]
grep -Fq other.example.com "$TEST_DIR/domain-warning"
# Interactive selections persist through the same configuration transaction.
begin_config_change() { :; }
apply_runtime_config() { printf 'RESULT:%s:%s\n' "$CLIENT_FINGERPRINT" "$WARP_IP_FAMILY"; }
[[ "$(configure_client_fingerprint <<<1)" == *RESULT:chrome:ipv6* ]]
[[ "$(configure_client_fingerprint <<<2)" == *RESULT:firefox:ipv6* ]]
[[ "$(configure_warp_egress <<<1)" == *RESULT:firefox:ipv4* ]]
[[ "$(configure_warp_egress <<<2)" == *RESULT:firefox:ipv6* ]]
for fn in configure_client_fingerprint configure_warp_egress; do
  [[ "$("$fn" <<<'' )" != *RESULT:* ]]
  [[ "$("$fn" <<<0; printf SHOULD_NOT_CONTINUE)" != *SHOULD_NOT_CONTINUE* ]]
done
# CRUD must preserve literal backslashes as well as JSON serialization.
list_node_profiles() { :; }
set_node_warp_rule 'Back\slash' ipv6:private.test:
edit_node_profile >/dev/null <<'EOF'
Back\slash
Back\slash "Edited"


03012

EOF
grep -Fq 'Back\slash "Edited"|vmess|/slash|3012|' "$NODES_CONFIG"
[[ "$(node_warp_rule 'Back\slash "Edited"')" == ipv6:private.test: ]]
[[ -z "$(node_warp_rule 'Back\slash')" ]]
delete_node_profile >/dev/null <<'EOF'
Back\slash "Edited"
y
EOF
if grep -Fq 'Back\slash "Edited"' "$NODES_CONFIG"; then exit 1; fi
[[ -z "$(node_warp_rule 'Back\slash "Edited"')" ]]

# An active warp-svc can precede availability of its control socket.
WARP_ENABLED=1
warp_status_calls=0
install_cloudflare_warp() { [[ "$1" == auto ]]; }
systemctl() { [[ "$*" == 'enable --now warp-svc' ]]; }
sleep() { :; }
ss() { :; }
warp_proxy_listening() { ((warp_status_calls >= 3)); }
warp-cli() {
  case "$*" in
    '--accept-tos status') ((++warp_status_calls >= 3)) ;;
    '--accept-tos registration show') ((warp_status_calls == 3)) ;;
    '--accept-tos mode proxy'|"--accept-tos proxy port $WARP_PROXY_PORT"|'--accept-tos connect') return 0 ;;
    *) return 1 ;;
  esac
}
configure_warp_proxy auto
[[ "$warp_status_calls" == 3 ]]
warp_status_calls=0
warp-cli() { [[ "$*" == '--accept-tos status' ]] || touch "$TEST_DIR/warp-configured-too-early"; return 1; }
if (configure_warp_proxy auto) >"$TEST_DIR/warp-not-ready" 2>&1; then exit 1; fi
grep -Fq 'warp-svc 尚未就绪' "$TEST_DIR/warp-not-ready"
[[ ! -e "$TEST_DIR/warp-configured-too-early" ]]
printf '%s\n' CLIENT_WARP_REGRESSION_OK
