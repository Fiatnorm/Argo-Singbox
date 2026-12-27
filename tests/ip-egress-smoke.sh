#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${ROOT_DIR}/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
ip() {
  case "$1" in
    -4) [[ "${TEST_V4_ROUTE:-1}" == 1 ]] && printf '1.1.1.1 dev eth0 src 192.0.2.1\n' ;;
    -6)
      case "${TEST_V6_ROUTE:-global}" in
        global) printf '2606:4700:4700::1111 dev eth0 src 2001:db8::1\n' ;;
        link_local) printf '2606:4700:4700::1111 dev eth0 src fe80::1\n' ;;
        *) return 2 ;;
      esac
      ;;
  esac
}
curl() {
  printf '%s\n' "$*" >>"$TEST_DIR/curl.log"
  [[ "$*" == *"--noproxy *"* ]] || return 1
  case "$1:$*" in
    -4fsS:*https://4.ident.me/json)
      [[ "${TEST_IDENT:-0}" == 1 ]] || return 28
      printf '{"ip":"198.51.100.4","cc":"DE","asn":64500,"aso":"Backup IPv4"}'
      return ;;
    -6fsS:*https://6.ident.me/json)
      [[ "${TEST_IDENT:-0}" == 1 ]] || return 28
      printf '{"ip":"2001:db8::46","cc":"DE","asn":64501,"aso":"Backup IPv6"}'
      return ;;
    *https://get.geojs.io/v1/ip/geo.json) ;;
    *) return 1 ;;
  esac
  [[ "$*" == *"--connect-timeout 2 --max-time 3"* && "$*" != *--retry* ]]
  touch "$TEST_DIR/ready${1:1:1}"
  for attempt in {1..40}; do
    [[ "${TEST_V4_ROUTE:-1}" == 0 || "${TEST_V6_ROUTE:-global}" != global || ( -f "$TEST_DIR/ready4" && -f "$TEST_DIR/ready6" ) ]] && break
    sleep 0.05
  done
  [[ "${TEST_V4_ROUTE:-1}" == 0 || "${TEST_V6_ROUTE:-global}" != global || ( -f "$TEST_DIR/ready4" && -f "$TEST_DIR/ready6" ) ]] || return 1
  if [[ "$1" == -4fsS ]]; then
    [[ "${TEST_V4:-1}" == 1 ]] || return 1
    printf '{"ip":"107.173.211.29","country_code":"US","asn":36352,"organization_name":"HostPapa"}'
  else
    if [[ "${TEST_V6_WRONG_FAMILY:-0}" == 1 ]]; then
      printf '{"ip":"198.51.100.6"}'
      return
    fi
    [[ "${TEST_V6:-1}" == 1 ]] || return 1
    printf '{\n "ip": "2001:db8::29",\n "country_code": "US",\n "asn": 36352,\n "organization_name": "HostPapa"\n}\n'
  fi
}
detect_public_ips
[[ "$PUBLIC_IPV4" == 107.173.211.29 && "$PUBLIC_IPV6" == 2001:db8::29 ]]
[[ "$(public_ipv4_details)" == '107.173.211.29|US|AS36352|HostPapa' ]]
PUBLIC_IPV4_JSON='{"ip":"107.173.211.29","country_code":"US","asn":36352,"organization_name":"AS36352 HostPapa"}'
[[ "$(public_ipv4_details)" == '107.173.211.29|US|AS36352|HostPapa' ]]
[[ "$(direct_strategy)" == prefer_ipv4 ]]
detect_public_ips
[[ "$(wc -l <"$TEST_DIR/curl.log")" -eq 2 ]]
select_node_egress '' <<<'' >/dev/null
[[ "$NODE_EGRESS" == direct:ipv4 ]]
select_node_egress '' <<<IPv6 >"$TEST_DIR/egress-prompt"
grep -Fq '直连出口 [IPv4 / IPv6; 默认 IPv4]' "$TEST_DIR/egress-prompt"
grep -Eq '^  • IPv4 出口 +107\.173\.211\.29$' "$TEST_DIR/egress-prompt"
grep -Eq '^  • IPv6 出口 +2001:db8::29$' "$TEST_DIR/egress-prompt"
select_node_egress direct:ipv6 <<<'' >"$TEST_DIR/egress-prompt"
grep -Fq '直连出口 [IPv4 / IPv6; 默认 IPv6]' "$TEST_DIR/egress-prompt"
select_node_egress '' <<<6 >/dev/null
[[ "$NODE_EGRESS" == direct:ipv6 ]]
(select_node_egress '' <<<0; printf 'CANCEL_FAILED\n') >"$TEST_DIR/cancel-selection.log"
! grep -q CANCEL_FAILED "$TEST_DIR/cancel-selection.log"
if (select_node_egress '' <<<5 >/dev/null 2>&1); then exit 1; fi
NODES_CONFIG="$TEST_DIR/nodes.conf"
STATS_API_PORT=18085
CORE=sing-box
validate_environment() { :; }
ORIGIN_PORT=3010
WARP_ENABLED=0
printf 'Test|vless|/test|3011||global|||\n' >"$NODES_CONFIG"
begin_config_change() { touch "$TEST_DIR/changed"; }
apply_runtime_config() { touch "$TEST_DIR/applied"; }
edit_node_profile >"$TEST_DIR/edit.log" <<'EOF'
Test





6

EOF
[[ "$(cat "$NODES_CONFIG")" == 'Test|vless|/test|3011|direct:ipv6|global|||' ]]
[[ -f "$TEST_DIR/changed" && -f "$TEST_DIR/applied" ]]
rm -f "$TEST_DIR/changed" "$TEST_DIR/applied"
(edit_node_profile; printf 'CANCEL_FAILED\n') >"$TEST_DIR/cancel.log" <<'EOF'
Test





0
EOF
! grep -q CANCEL_FAILED "$TEST_DIR/cancel.log"
[[ "$(cat "$NODES_CONFIG")" == 'Test|vless|/test|3011|direct:ipv6|global|||' ]]
[[ ! -f "$TEST_DIR/changed" && ! -f "$TEST_DIR/applied" ]]
TEST_V4=0 PUBLIC_IPS_DETECTED=0
detect_public_ips
[[ -z "$PUBLIC_IPV4" && "$PUBLIC_IPV6" == 2001:db8::29 ]]
[[ "$(public_ip_missing 4)" == '公网 IP 查询失败 · 未确认出口' ]]
[[ "$(direct_strategy)" == ipv6_only ]]
select_node_egress '' </dev/null >/dev/null
[[ "$NODE_EGRESS" == direct:ipv6 ]]
TEST_V6=0 PUBLIC_IPS_DETECTED=0
detect_public_ips
[[ -z "$PUBLIC_IPV4" && -z "$PUBLIC_IPV6" ]]
if (select_node_egress '' >/dev/null 2>&1); then exit 1; fi
TEST_V4=1 PUBLIC_IPS_DETECTED=0
detect_public_ips
[[ "$(direct_strategy)" == ipv4_only ]]
[[ "$(public_ip_missing 6)" == '公网 IP 查询失败 · 未确认出口' ]]
for TEST_V6_ROUTE in absent link_local; do
  PUBLIC_IPS_DETECTED=0
  : >"$TEST_DIR/curl.log"
  detect_public_ips
  [[ "$PUBLIC_IPV4" == 107.173.211.29 && -z "$PUBLIC_IPV6" ]]
  [[ "$(public_ip_missing 6)" == '未检测到可用路由' ]]
  [[ "$(wc -l <"$TEST_DIR/curl.log")" -eq 1 ]]
  grep -Fq -- '--interface 192.0.2.1' "$TEST_DIR/curl.log"
done
TEST_V4_ROUTE=0 TEST_V6_ROUTE=global TEST_V6=1 PUBLIC_IPS_DETECTED=0
: >"$TEST_DIR/curl.log"
detect_public_ips
[[ -z "$PUBLIC_IPV4" && "$PUBLIC_IPV6" == 2001:db8::29 ]]
[[ "$(public_ip_missing 4)" == '未检测到可用路由' ]]
[[ "$(wc -l <"$TEST_DIR/curl.log")" -eq 1 ]]
grep -Fq -- '--interface 2001:db8::1' "$TEST_DIR/curl.log"
# Trigger timeout for IPv4 and a wrong-family GeoJS answer for IPv6.
TEST_V4_ROUTE=1 TEST_V4=0 TEST_IDENT=1 TEST_V6_WRONG_FAMILY=1 PUBLIC_IPS_DETECTED=0
: >"$TEST_DIR/curl.log"
detect_public_ips
[[ "$PUBLIC_IPV4_ROUTE" == 1 && "$PUBLIC_IPV6_ROUTE" == 1 ]]
[[ "$(public_ipv4_details)" == '198.51.100.4|DE|AS64500|Backup IPv4' ]]
[[ "$(public_ipv6_details)" == '2001:db8::46|DE|AS64501|Backup IPv6' ]]
detect_public_ips
[[ "$(wc -l <"$TEST_DIR/curl.log")" -eq 4 ]]
grep -Eq '^-4fsS .*--interface 192\.0\.2\.1 .*https://4\.ident\.me/json$' "$TEST_DIR/curl.log"
grep -Eq '^-6fsS .*--interface 2001:db8::1 .*https://6\.ident\.me/json$' "$TEST_DIR/curl.log"
(
  command() {
    if [[ "$*" == '-v jq' ]]; then return 1; fi
    builtin command "$@"
  }
  PUBLIC_IPS_DETECTED=0
  detect_public_ips
  [[ "$(public_ipv6_details)" == '2001:db8::46|DE|AS64501|Backup IPv6' ]]
)
# Invalid API data must never become an advertised public IP.
public_ip_query() { printf '{"ip":"bad","country_code":"US"}'; }
PUBLIC_IPS_DETECTED=0
detect_public_ips
[[ -z "$PUBLIC_IPV4" && -z "$PUBLIC_IPV6" ]]
printf '%s\n' IP_EGRESS_SMOKE_OK
