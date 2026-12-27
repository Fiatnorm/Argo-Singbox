#!/usr/bin/env bash
set -Eeuo pipefail
export NO_COLOR=1 TERM=dumb
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT
cat >"$stage/stubs" <<'STUBS'
load_language() { :; }
record_script_run() { :; }
cleanup_config_snapshot() { :; }
ui_clear_screen() { :; }
menu() { printf 'menu'; }
config_maintenance() { printf maintenance; }
configure_language() { printf 'language'; }
show_nodes() { printf 'nodes'; }
manage_services() { printf 'services'; }
manage_config() { printf 'config'; }
traffic_statistics_menu() { printf 'stats'; }
doctor() { printf 'doctor'; }
install_menu() { printf 'install'; }
install_project() { printf 'install:%s:%s' "$1" "$2"; }
import_configuration() { printf 'import:%s' "$1"; }
sync_versions() { printf 'versions'; }
backup_restore_menu() { printf 'backup'; }
manage_bbr() { printf 'bbr'; }
uninstall_project() { printf 'uninstall'; }
traffic_collect() { printf 'collector'; }
STUBS
awk -v stubs="$stage/stubs" '
  /^if .*BASH_SOURCE.*then$/ {
    while ((getline line < stubs) > 0) print line
    close(stubs)
  }
  {print}
' "$root/argo-singbox.sh" >"$stage/launcher.sh"
mkdir "$stage/lower" "$stage/upper"
cp "$stage/launcher.sh" "$stage/lower/ags"
cp "$stage/launcher.sh" "$stage/upper/AGS"
for launcher in "$stage/lower/ags" "$stage/upper/AGS"; do
  [[ "$(bash "$launcher")" == menu ]]
  while read -r option expected; do
    [[ "$(bash "$launcher" "-$option")" == "$expected" ]]
    [[ "$(bash "$launcher" "-${option^^}")" == "$expected" ]]
  done <<'OPTIONS'
r maintenance
l language
n nodes
a services
c config
t stats
x doctor
i install
v versions
k backup
b bbr
u uninstall
OPTIONS
  [[ "$(bash "$launcher" -f 'config with spaces.env')" == 'import:config with spaces.env' ]]
  [[ "$(bash "$launcher" -F 'config with spaces.env')" == 'import:config with spaces.env' ]]
  [[ "$(bash "$launcher" -I -F 'config with spaces.env')" == 'install:local:config with spaces.env' ]]
  [[ "$(bash "$launcher" --traffic-collect)" == collector ]]
  if bash "$launcher" --TRAFFIC-COLLECT >/dev/null 2>&1; then exit 1; fi
done
(
  source "$root/argo-singbox.sh"
  UI_LANGUAGE=zh
  reapply_config() { printf ACTION_RELOAD; }
  import_configuration() { printf 'ACTION_IMPORT:%s' "$1"; }
  [[ "$(config_maintenance <<<1)" == *ACTION_RELOAD* ]]
  [[ "$(config_maintenance <<<$'2\n/tmp/test file.env')" == *'ACTION_IMPORT:/tmp/test file.env'* ]]
  [[ "$(config_maintenance <<<0; printf UNEXPECTED)" != *UNEXPECTED* ]]
  UI_LANGUAGE=en
  [[ "$(config_maintenance <<<0)" == *'Reload config'*'Import config'*'Exit'* ]]
)
printf 'CLI_SHORTCUTS_SMOKE_OK\n'
