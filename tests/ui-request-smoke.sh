#!/usr/bin/env bash
set -Eeuo pipefail
python_bin=python3
command -v python3 >/dev/null || python_bin=python
export UI_LANGUAGE=zh NO_COLOR=1 TERM=dumb
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
NODES_CONFIG="$TEST_DIR/nodes.conf"
cat >"$NODES_CONFIG" <<'EOF'
Default|vless|/one|3011||global|||
IPv4|vmess|/two|3012|direct:ipv4|global|||
IPv6|trojan|/three|3013|direct:ipv6|global|||
Socks|vmess|/four|3014|socks5://user:pass@192.0.2.123:1080|global|||
Long-node-label-123456789|vless|/long-path-1234567890|3015|http://user:pass@proxy.example.com:8080|global|||
香港节点🚀|trojan|/hong-kong|3016|http://user:pass@192.0.2.125:8080/|global|||
EOF
detect_public_ips() { PUBLIC_IPV4=107.173.211.29; PUBLIC_IPV6=2001:db8::1234; }
public_node_egress_ip() { printf 107.173.211.29; }
list_node_profiles >"$TEST_DIR/list"
[[ "$(head -n 1 "$TEST_DIR/list")" == '▸ 节点列表' ]]
output="$({ read_choice '请选择: '; list_node_profiles; } <<<5)"
[[ "$output" == '› 请选择: '$'\n\n''▸ 节点列表'$'\n'* ]]
[[ "$(grep -c 'Direct · 107.173.211.29' "$TEST_DIR/list")" == 2 ]]
grep -Fq 'Direct · 2001:db8::1234' "$TEST_DIR/list"
grep -Fq 'SOCKS5 · 192.0.2.123' "$TEST_DIR/list"
grep -Eq 'HTTP +· proxy.example.com' "$TEST_DIR/list"
grep -Fq 'Long-node-label-123456789' "$TEST_DIR/list"
grep -Fq '/long-path-1234567890' "$TEST_DIR/list"
! grep -Eq '~|user|pass|IPv4 · direct' "$TEST_DIR/list"
! grep -q $'\033' "$TEST_DIR/list"
"$python_bin" - "$TEST_DIR/list" <<'PY'
import pathlib, sys, unicodedata
lines = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8').splitlines()
rows = [line for line in lines if ' · ' in line]
def width(text):
    return sum(0 if unicodedata.combining(c) else 2 if unicodedata.east_asian_width(c) in ('W', 'F') else 1 for c in text)
assert len({width(row[:row.index(' · ')]) for row in rows}) == 1, rows
assert len({width(row[:row.index('301')]) for row in rows}) == 1, rows
assert len({width(row[:row.index(' /')]) for row in rows}) == 1, rows
PY
UI_LANGUAGE=en list_node_profiles >"$TEST_DIR/list-en"
"$python_bin" - "$TEST_DIR/list-en" <<'PY'
import pathlib, sys, unicodedata
rows = pathlib.Path(sys.argv[1]).read_text(encoding='utf-8').splitlines()
def width(text):
    return sum(0 if unicodedata.combining(c) else 2 if unicodedata.east_asian_width(c) in ('W', 'F') else 1 for c in text)
header = next(row for row in rows if row.startswith('Label '))
offset = width(header[:header.index('Transport path')])
assert all(width(row[:row.index('/')]) == offset for row in rows if ' · ' in row)
PY
C_BRIGHT_MAGENTA=PURPLE C_RESET=RESET
read_input '优选入口 [example.com:443]: ' endpoint <<< '1.1.1.1:443' >"$TEST_DIR/prompt"
[[ "$endpoint" == 1.1.1.1:443 ]]
[[ "$(cat "$TEST_DIR/prompt")" == *RESETPURPLERESET ]]
C_BRIGHT_MAGENTA='' C_RESET=''
require_root() { :; }
C_UNDERLINE=UNDER
manage_bbr <<< n >"$TEST_DIR/tools"
grep -Fq 'UNDERhttps://github.com/ylx2016/Linux-NetSpeed' "$TEST_DIR/tools"
WARP_ENABLED=1
(configure_warp_rules geosites WARP_GEOSITES <<< 0) >"$TEST_DIR/geosite-child"
! grep -Fq "https://github.com/SagerNet/sing-geosite/tree/rule-set" "$TEST_DIR/geosite-child"
WARP_PROXY_PORT=40000
warp_status() { printf Disabled; }
(configure_warp <<< 0) >"$TEST_DIR/geosite"
! grep -Fq 'https://github.com/SagerNet/sing-geosite/tree/rule-set' "$TEST_DIR/geosite"
WARP_ENABLED=1
(configure_warp_rules geosites WARP_GEOSITES <<<'1
0') >"$TEST_DIR/geosite-input"
grep -Eq '^  • geosite url UNDERhttps://github.com/SagerNet/sing-geosite/tree/rule-set$' "$TEST_DIR/geosite-input"
! grep -Fq '可添加的 geosite' "$TEST_DIR/geosite"
C_UNDERLINE=''
ensure_nodes_config() { :; }
systemctl() {
  if [[ "$1" == show && "$2" == "${TRAFFIC_TIMER}.timer" ]]; then printf 'waiting\n'; fi
  return 0
}
traffic_collect() { return 0; }
ss() { printf LISTEN; }
curl() { printf 'HTTP/1.1 101 Switching Protocols\r\n'; }
ORIGIN_PORT=3010 STATS_API_PORT=18085 ARGO_DOMAIN=example.com SERVER=example.com SERVER_PORT=443
for mode in full diagnostic; do
  health_check "$mode" >"$TEST_DIR/health"
  grep -Fq '✓ 端口检测: 本地端口监听正常.' "$TEST_DIR/health"
  awk '/Clash API/ {api=NR} /端口检测/ {port=NR} /\/one WS/ {ws=NR} END {exit !(api < port && port < ws)}' "$TEST_DIR/health"
  [[ "$HEALTH_CHECK_ERRORS" == 0 ]]
done
# Page headings start immediately, and Chinese input hints stay localized.
[[ "$(ui_page 'Argo-Singbox · 配置中心' default)" == ◆* ]]
[[ "$(UI_LANGUAGE=zh ui_text 'Argo Token [已配置]: ')" == 'Argo Token [已配置]: ' ]]
[[ "$(UI_LANGUAGE=en ui_text 'Argo Token [已配置]: ')" == 'Argo Token [Configured]: ' ]]
C_BRIGHT_GREEN=GREEN C_BRIGHT_YELLOW=YELLOW C_RESET=RESET
[[ "$(state_value 'WARP 规则' '已配置 · warp-IPv6 · geosite catchplay')" == *GREEN* ]]
[[ "$(state_value WARP '未启用 · 可选功能')" == *YELLOW* ]]
C_BRIGHT_GREEN='' C_BRIGHT_YELLOW='' C_RESET=''
public_ipv4_details() { printf '192.0.2.138|US|AS18450|WebNX, Inc.'; }
public_ipv6_details() { printf '2001:db8:401b:1177::a|US|AS18450|WebNX, Inc.'; }
read_traffic_totals() { printf '0|0'; }
runtime_memory_usage() { printf '1 MiB'; }
component_version_value() { :; }
runtime_overview diagnostic >"$TEST_DIR/overview"
grep -Fq '2001:db8:401b:1177::a · US · AS18450 · WebNX, Inc.' "$TEST_DIR/overview"
# Node labels and protocols keep separate colors; the middle dot is blue.
C_BRIGHT_BLUE=BLUE C_BRIGHT_GREEN=GREEN
UUID=11111111-1111-4111-8111-111111111111
NODES_FILE="$TEST_DIR/nodes.txt"
printf 'vless://test\n' >"$NODES_FILE"
qrencode() { :; }
show_subscription_nodes >"$TEST_DIR/node-colors"
grep -Fq 'BLUE· GREENVLESS+WS+TLS' "$TEST_DIR/node-colors"
printf 'requested UI smoke: ok\n'
