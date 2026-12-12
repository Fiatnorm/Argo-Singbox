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
printf 'Node|vless|/one|3011|\n' >"$TEST_ROOT/current/argo-singbox-nodes-backup/nodes.conf"
cp "$TEST_ROOT/current/argo-singbox-nodes-backup/nodes.conf" "$TEST_ROOT/old/ags-nodes-backup/nodes.conf"
tar -czf "$TEST_ROOT/current.tar.gz" -C "$TEST_ROOT/current" argo-singbox-nodes-backup
tar -czf "$TEST_ROOT/old.tar.gz" -C "$TEST_ROOT/old" ags-nodes-backup
validate_backup_archive "$TEST_ROOT/current.tar.gz"
if (validate_backup_archive "$TEST_ROOT/old.tar.gz" >/dev/null 2>&1); then exit 1; fi
printf '%s\n' INSTALLER_NAMESPACE_SMOKE_OK
