#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_DIR="$(mktemp -d)"
trap 'rm -rf "$TEST_DIR"' EXIT
# Exercise OS identification and APT setup with fixture roots, not the host OS.
for fn in require_root install_cloudflare_warp; do
  definition="$(declare -f "$fn")"
  # Fixture tests isolate distribution logic from the host user ID.
  definition="${definition//'${EUID}'/0}"
  definition="${definition//\/etc\/os-release/$TEST_DIR/os-release}"
  definition="${definition//\/etc\/apt\/sources.list.d/$TEST_DIR/sources}"
  definition="${definition//\/usr\/share\/keyrings/$TEST_DIR/keys}"
  eval "$definition"
done
mkdir -p "$TEST_DIR/sources" "$TEST_DIR/keys"
WARP_TEST_INSTALLED=0
command() {
  [[ "${1:-}:${2:-}" != -v:warp-cli ]] || { [[ "$WARP_TEST_INSTALLED" == 1 ]]; return; }
  builtin command "$@"
}
systemctl() { :; }
apt-get() { printf '%s\n' "$*" >>"$TEST_DIR/apt.log"; [[ "$*" != 'install -y --no-install-recommends cloudflare-warp' ]] || WARP_TEST_INSTALLED=1; }
detect_arch() { ARCH=amd64; }
install() { [[ "$1" == -d ]] && mkdir -p "${@: -1}" || builtin command install "$@"; }
curl() { printf 'key fixture\n' >"${*: -1}"; }
gpg() {
  if [[ "$1" == --show-keys ]]; then
    printf 'fpr:::::::::C068A2B5771775193CBE1F2F6E2DD2174FA1C3BA:\n'
  else
    local arg next=0
    for arg in "$@"; do
      if ((next)); then printf 'binary key\n' >"$arg"; break; fi
      [[ "$arg" != --output ]] || next=1
    done
  fi
}
for distro in debian:13:trixie ubuntu:24.04:noble; do
  IFS=: read -r os version codename <<<"$distro"
  printf 'ID=%s\nVERSION_ID=%s\nVERSION_CODENAME=%s\n' "$os" "$version" "$codename" >"$TEST_DIR/os-release"
  unset VERSION_CODENAME UBUNTU_CODENAME
  require_root
  WARP_TEST_INSTALLED=0
  : >"$TEST_DIR/apt.log"
  install_cloudflare_warp auto >/dev/null
  grep -Fq "$codename main" "$TEST_DIR/sources/cloudflare-client.list"
  grep -Fq 'install -y --no-install-recommends cloudflare-warp' "$TEST_DIR/apt.log"
done
printf 'ID=fedora\n' >"$TEST_DIR/os-release"
if (require_root >/dev/null 2>&1); then exit 1; fi
printf '%s\n' DISTRO_SMOKE_OK
