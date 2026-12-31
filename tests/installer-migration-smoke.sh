#!/usr/bin/env bash
set -Eeuo pipefail
export UI_LANGUAGE=zh
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT_DIR/argo-singbox.sh"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf -- "$TEST_ROOT"' EXIT
[[ "$PROJECT_NAME" == Argo-Singbox && "$PROJECT_CODE" == AGS ]]
[[ "$WORK_DIR" == /etc/argo-singbox && "$LOCAL_SCRIPT" == /etc/argo-singbox/argo-singbox.sh ]]
[[ "$CORE_SERVICE" == argo-singbox-core && "$ARGO_SERVICE" == argo-singbox-tunnel ]]
# No historical namespace detection, migration, deletion or service takeover.
for fn in migrate_legacy_install migrate_project_layout remove_legacy_services remove_legacy_symlink; do
  ! declare -F "$fn" >/dev/null
done
! grep -Eq '^((PREVIOUS|LEGACY|OLDER)_[A-Z_]+=|[[:space:]]*source "\$ENV_FILE")' "$ROOT_DIR/argo-singbox.sh"
# A foreign active generic core must stop installation, not be disabled/deleted.
systemctl() { [[ "$1" == is-active && "${*: -1}" == sing-box ]]; }
if (assert_service_names_available >/dev/null 2>&1); then exit 1; fi
# Only the current backup namespace is accepted; traversal and symlinks fail.
mkdir -p "$TEST_ROOT/current/argo-singbox-nodes-backup" "$TEST_ROOT/old/ags-nodes-backup"
printf 'Node|vless|/one|3011||global|||\n' >"$TEST_ROOT/current/argo-singbox-nodes-backup/nodes.conf"
cp "$TEST_ROOT/current/argo-singbox-nodes-backup/nodes.conf" "$TEST_ROOT/old/ags-nodes-backup/nodes.conf"
tar -czf "$TEST_ROOT/current.tar.gz" -C "$TEST_ROOT/current" argo-singbox-nodes-backup
tar -czf "$TEST_ROOT/old.tar.gz" -C "$TEST_ROOT/old" ags-nodes-backup
validate_backup_archive "$TEST_ROOT/current.tar.gz"
if (validate_backup_archive "$TEST_ROOT/old.tar.gz" >/dev/null 2>&1); then exit 1; fi
# First install and reinstall both prompt after the preferred endpoint.
ENV_FILE="$TEST_ROOT/argo-singbox.env"
NODES_CONFIG="$TEST_ROOT/nodes.conf"
load_env
UUID=11111111-1111-4111-8111-111111111111 ARGO_DOMAIN=tunnel.example.com ARGO_TOKEN=test-token
prompt_install_values >"$TEST_ROOT/first-install" <<'EOF'





EOF
grep -Fq '优选入口 [jsdelivr.com:443]' "$TEST_ROOT/first-install"
grep -Fq 'Argo 回源端口 [3010]' "$TEST_ROOT/first-install"
cp "$TEST_ROOT/current/argo-singbox-nodes-backup/nodes.conf" "$NODES_CONFIG"
printf "%s\n" "SERVER=entry.example.com" "SERVER_PORT=8443" >"$ENV_FILE"
load_env
prompt_install_values >"$TEST_ROOT/reinstall" <<'EOF'




4010
EOF
grep -Fq 'Argo 回源端口 [3010]' "$TEST_ROOT/reinstall"
grep -Fq '优选入口 [entry.example.com:8443]' "$TEST_ROOT/reinstall"
[[ "$ORIGIN_PORT" == 4010 && "$SERVER:$SERVER_PORT" == entry.example.com:8443 ]]
printf '%s\n' INSTALLER_NAMESPACE_SMOKE_OK
