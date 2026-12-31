#!/usr/bin/env bash
set -Eeuo pipefail

VERSION="2026.12.31.01"
PROJECT_NAME="Argo-Singbox"
PROJECT_CODE="AGS"
SCRIPT_NAME="argo-singbox.sh"
CHECKSUM_NAME="argo-singbox.sh.sha256"
COMMAND_NAME="ags"
COMMAND_NAME_UPPER="AGS"
PROJECT_RELEASE_URL="https://raw.githubusercontent.com/Fiatnorm/Argo-Singbox/main"
SING_BOX_REPO="SagerNet/sing-box"
TCP_BRUTAL_REPO="apernet/tcp-brutal"
TCP_BRUTAL_INSTALLER_REV="f11e52d88c7ad2285896de018c2d96d4687f0ab6"
TCP_BRUTAL_INSTALLER_SHA256="cd7615dd64836d8b239124cad776ac9e5a330830147e1a6892cb69e1ae6c9de6"
TCP_BRUTAL_VERSION="1.0.3"
TCP_BRUTAL_DKMS_SHA256="38526721f2e8a8c1907eb289d80526fc2bee9ca09b1f89d91362cea8ef1aad04"
WORK_DIR="/etc/argo-singbox"
CONFIG_DIR="${WORK_DIR}/config"
DATA_DIR="${WORK_DIR}/data"
SUBSCRIPTION_DIR="${WORK_DIR}/subscriptions"
ENV_FILE="${CONFIG_DIR}/argo-singbox.env"
PEER_ENV_FILE="/etc/argo-xray/config/argo-xray.env"
SING_BOX_CONFIG="${CONFIG_DIR}/sing-box.json"
NGINX_CONFIG="/etc/nginx/conf.d/argo-singbox.conf"
NODES_FILE="${DATA_DIR}/nodes.txt"
LOCAL_SCRIPT="${WORK_DIR}/argo-singbox.sh"
BIN_DIR="${WORK_DIR}/bin"
BACKUP_DIR="${WORK_DIR}/backup"
MANAGED_FILE="${WORK_DIR}/managed"
NODES_CONFIG="${CONFIG_DIR}/nodes.conf"
TRAFFIC_DB="${DATA_DIR}/traffic.db"
TRAFFIC_ERROR_FILE="${DATA_DIR}/traffic.last_error"
SUB_FILE="${SUBSCRIPTION_DIR}/subscription.txt"
SUB_BASE64_FILE="${SUBSCRIPTION_DIR}/subscription.base64"
SUB_CLASH_FILE="${SUBSCRIPTION_DIR}/subscription.clash.yaml"
SUB_SING_BOX_FILE="${SUBSCRIPTION_DIR}/subscription.sing-box.json"
SUB_AUTO_QR_FILE="${SUBSCRIPTION_DIR}/subscription.auto.svg"
RULE_SET_DIR="${DATA_DIR}/rule-set"
CORE_SERVICE="argo-singbox-core"
ARGO_SERVICE="argo-singbox-tunnel"
TRAFFIC_SERVICE="argo-singbox-traffic"
TRAFFIC_TIMER="argo-singbox-traffic"

DEFAULT_SERVER="jsdelivr.com"
DEFAULT_SERVER_PORT="443"

DEFAULT_ORIGIN_PORT=3010
DEFAULT_STATS_API_PORT=18085
DEFAULT_BRUTAL_UP_MBPS=1000
DEFAULT_BRUTAL_DOWN_MBPS=1000
MULTIPLEX_MAX_STREAMS=16
ORIGIN_PORT="$DEFAULT_ORIGIN_PORT"
IS_BRUTAL=false
MULTIPLEX_ENABLED=1
TCP_BRUTAL_ENABLED=1
WARP_GEOSITES=""
OUTBOUND_IP_FAMILY="auto"
CLIENT_FINGERPRINT="chrome"
WARP_IP_FAMILY="ipv4"

UI_LANGUAGE="${UI_LANGUAGE:-zh}"
SCRIPT_STATS_URL="https://abacus.jasoncameron.dev"
SCRIPT_STATS_NAMESPACE="${PROJECT_CODE,,}"
SCRIPT_STATS_KEY="fiatnorm"
SCRIPT_RUNS_TOTAL=""
SCRIPT_RUNS_REQUESTED=0
SCRIPT_RUNS_SHOWN=0
UI_WIDTH=64
UI_LABEL_WIDTH=18
if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
  C_RESET=$'\033[0m'; C_BOLD=$'\033[1m'; C_DIM=$'\033[2m'; C_UNDERLINE=$'\033[4m'
  C_BRIGHT_RED=$'\033[91m'; C_BRIGHT_GREEN=$'\033[92m'; C_BRIGHT_YELLOW=$'\033[93m'
  C_BRIGHT_BLUE=$'\033[94m'; C_BRIGHT_MAGENTA=$'\033[95m'; C_BRIGHT_CYAN=$'\033[96m'
  C_BRIGHT_WHITE=$'\033[97m'
else
  C_RESET=""; C_BOLD=""; C_DIM=""; C_UNDERLINE=""
  C_BRIGHT_RED=""; C_BRIGHT_GREEN=""
  C_BRIGHT_YELLOW=""; C_BRIGHT_BLUE=""; C_BRIGHT_MAGENTA=""; C_BRIGHT_CYAN=""
  C_BRIGHT_WHITE=""
fi
if [[ -t 2 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
  C_ERR_RESET=$'\033[0m'
  C_ERR_RED=$'\033[91m'
else
  C_ERR_RESET=""
  C_ERR_RED=""
fi
# Embedded UI translations: no translation service is used at runtime.
declare -A UI_EN
load_ui_dictionary() {
[[ ${UI_DICTIONARY_READY:-0} == 1 ]] && return 0
UI_DICTIONARY_READY=1
UI_EN=(
  ['客户端指纹']='Client fingerprint'
  ['当前指纹']='Current fingerprint'
  ['指纹选择']='Fingerprint selection'
  ['客户端指纹无效.']='Invalid client fingerprint.'
  ['客户端指纹选项无效.']='Invalid fingerprint option.'
  ['客户端指纹已更新']='Client fingerprint updated'
  ['WARP 出口']='WARP egress'
  ['请选择 [跟随全局]: ']='Select [Global]: '
  ['请选择 [独立设置]: ']='Select [Custom]: '
  ['请选择 [关闭]: ']='Select [Off]: '
  ['手动修改后重新应用']='Reapply manual edits'
  ['无法写入节点配置.']='Could not write the node configuration.'
  ['配置验证失败 · 正在恢复运行文件']='Apply failed. Restoring runtime files'
  ['配置文件含 NUL 字节.']='Configuration contains a NUL byte.'
  ['节点配置含控制字符.']='Control characters in node record.'
  ['行重复定义']='duplicates key'
  ['跟随全局']='Global'
  ['独立设置']='Custom'
  ['关闭']='Off'
  ['WARP 分流']='WARP routing'
  ['All 匹配全部目标, None 清空当前项.']='All matches all targets. None clears this field.'
  ['节点配置需要九个字段.']='Expected nine node fields.'
  ['WARP 末三项必须留空.']='Leave the last three WARP fields empty.'
  ['WARP 模式无效.']='Invalid WARP mode.'
  ['WARP 域名或分类无效.']='Invalid WARP domains or categories.'
  ['配置未生效 · 已恢复运行文件, 请检查手动修改.']='Apply failed. Runtime files restored. Check your edits.'
  ['WARP 状态']='WARP status'
  ['IPv4 出口']='IPv4 egress'
  ['IPv6 出口']='IPv6 egress'
  ['WARP 配置']='WARP configuration'
  ['未检测到可用路由']='No usable route detected'
  ['WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv4]: ']='WARP egress [warp-IPv4 / warp-IPv6; default warp-IPv4]: '
  ['WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IPv6]: ']='WARP egress [warp-IPv4 / warp-IPv6; default warp-IPv6]: '
  ['使用全局设置']='Using global settings'
  ['节点 WARP 配置无效.']='Invalid node WARP configuration.'
  ['all 必须单独填写在域名规则中.']='Enter all by itself in the domain field.'
  ['Argo 回源端口']='Argo origin port'
  ['另一项目正在使用 WARP SOCKS5 端口 ']='The other project uses WARP SOCKS5 port '
  ['请使用该共享端口.']='Use that shared port.'
  ['检测到另一项目, 保留共享的 Nginx, WARP 和通用工具.']='The other project is installed. Keeping shared Nginx, WARP and utilities.'
  ['第三方系统脚本下载失败.']='The third-party system script could not be downloaded.'
  ['Nginx 回源尚未提供当前订阅.']='The Nginx origin is not serving the current subscription yet.'
  ['配置所需的本地端口已被占用: ']='A required local port is already in use: '
  ['WARP 出口选项无效.']='Invalid WARP egress option.'
  ['WARP 出口已更新']='WARP egress updated'
  ['出口选择']='Egress selection'
  ['当前出口']='Current egress'
  ['证书验证']='Certificate verification'
  ['证书验证失败']='Certificate verification failed'
  ['TLS 连接未完成']='TLS connection incomplete'
  ['协议认证']='Protocol authentication'
  ['未验证']='Unverified'
  ['UUID / 协议认证需客户端实测']='Test UUID / authentication with a client'
  ['实际访问与出口需客户端实测']='Test traffic / egress with a client'
  ['TLS 证书验证失败']='TLS certificate verification failed'
  ['WARP 启停配置无效.']='Invalid WARP toggle.'
  ['端口无效.']='Invalid port.'
  ['上传']=Upload
  ['上传带宽']='Upload bandwidth'
  ['上传带宽无效.']='Invalid upload bandwidth.'
  ['上传带宽无效, 请输入']='Invalid upload bandwidth, please enter'
  ['下载']=Download
  ['下载失败(已尝试直连和']='Download failed (tried direct and '
  ['下载带宽']='Download bandwidth'
  ['下载带宽无效.']='Invalid download bandwidth.'
  ['下载带宽无效, 请输入']='Invalid download bandwidth, please enter'
  ['不可用']=Unavailable
  ['不可用 · 缺少 brutal 内核模块']='Unavailable · Missing brutal kernel module'
  ['不可达']='Not reachable'
  ['不存在']='does not exist'
  ['不支持的节点协议: ']='Unsupported node protocols:'
  ['不能使用其他版本头文件替代.']='Other version header files cannot be used instead.'
  ['不能删除最后一个']='Cannot delete the last one'
  ['与']=with
  ['与域名']='with domain name'
  ['与根分区空间充足.']='There is plenty of space with the root partition.'
  ['个提醒']=warnings
  ['个未监听']='not monitored'
  ['个错误']=errors
  ['中没有可安装的']='There is nothing to install in'
  ['为']=for
  ['主机']=Host
  ['也会同时停用.']='will also be deactivated at the same time.'
  ['人机挑战(']='Human-machine challenge ('
  ['仅打开节点备份与恢复菜单, 不接受文件路径参数.']='Only opens the node backup and recovery menu and does not accept file path parameters.'
  ['仅支持']='Only supports'
  ['仅支持通过']='Only supports passing'
  ['仅检测到']='Only detected'
  ['代理']=agent
  ['代理端口不能与']='The proxy port cannot be used with'
  ['代理端口不能与流量统计']='Proxy port cannot be used with traffic statistics'
  ['代理端口不能与节点监听端口相同: ']='The proxy port cannot be the same as the node listening port:'
  ['代理端口不能占用']='The proxy port cannot be occupied'
  ['代理端口不能占用流量统计']='The proxy port cannot occupy traffic statistics'
  ['代理端口不能占用节点监听端口']='The proxy port cannot occupy the node listening port'
  ['代理端口冲突: ']='Proxy port conflict:'
  ['代理端口无效.']='The proxy port is invalid.'
  ['以']=to
  ['优选入口']='Preferred entry'
  ['优选入口无效']='The preferred entrance is invalid'
  ['优选入口格式不正确.']='The preferred entry format is incorrect.'
  ['优选入口端口无效']='The preferred entry port is invalid'
  ['优选入口端口无效.']='The preferred ingress port is invalid.'
  ['传输优化']=Transport
  ['传输优化选项无效']='Transport optimization option is invalid'
  ['传输检查']='transmission check'
  ['传输路径']='Transport path'
  ['传输路径格式错误: ']='The transmission path format is incorrect:'
  ['低于']='lower than'
  ['低于官方最低要求']='Below official minimum requirements'
  ['使用']=Use
  ['使用最新备份: ']='Use the latest backup:'
  ['修改节点']='Edit node'
  ['修改配置']='Modify configuration'
  ['停用']=Disable
  ['全局']='Global'
  ['全局流量']='Traffic total'
  ['全局流量统计已通过.']='Global traffic statistics passed.'
  ['全局流量统计无效.']='Global traffic statistics are invalid.'
  ['全局统计']='Total traffic'
  ['公网']='Public network'
  ['公网传输探测失败(']='Public network transmission detection failed ('
  ['公网出口']='Public egress'
  ['公网出口检测']='Public egress detection'
  ['公网出口, 未生成']='Public network exit, not generated'
  ['内核, 网络参数或系统磁盘']='Kernel, network parameters or system disk'
  ['内核低于']='The kernel is lower than'
  ['内核升级引导']='Kernel upgrade boot'
  ['内核头文件']='Kernel header files'
  ['内核安装需要额外磁盘空间, 请确保']='Kernel installation requires additional disk space, please make sure'
  ['内核模块']='kernel module'
  ['内核管理脚本.']='Kernel management script.'
  ['内核软件包']='Kernel package'
  ['内核配置']='Kernel configuration'
  ['内核预检']='Kernel preflight'
  ['写入']=write
  ['出口']=export
  ['出口不可用']='Exit not available'
  ['出口只能选择 IPv4 或 IPv6.']='Choose IPv4 or IPv6.'
  ['出站']=Outbound
  ['出站地址族']='outbound address family'
  ['出站已切换为']='Outbound has been switched to'
  ['分流']=Routing
  ['分流.']=Diversion.
  ['分流已停用']='Diversion is disabled'
  ['分流规则']='Routing rules'
  ['分流?']='Diversion?'
  ['分类.']=classification.
  ['分类不能为空.']='Category cannot be empty.'
  ['分类无效: ']='Invalid classification:'
  ['分类: ']=Category:
  ['创建备份']='Create backup'
  ['删除分类']='Delete category'
  ['删除域名']='Delete domain name'
  ['删除操作']='Delete operation'
  ['删除节点']='Delete node'
  ['到']=Arrive
  ['刷新后当前内核仍不满足']='The current kernel is still not satisfied after refreshing'
  ['刷新统计']='Refresh traffic'
  ['功能特性']=Features
  ['协议']=Protocol
  ['占用']=occupy
  ['原因']=Reason
  ['原因: 定时器已停止']='Reason: The timer has stopped'
  ['原始节点']='Raw nodes'
  ['节点链接格式']='Node links'
  ['反代): ']='Anti-generation):'
  ['发布包结构无效.']='The release package structure is invalid.'
  ['发布包缺少']='Release package missing'
  ['发行版代号, 不能安全配置']='Release codename, cannot be safely configured'
  ['发行版新内核及其匹配头文件.']='Release the new kernel and its matching header files.'
  ['取消']=Cancel
  ['可取消本次安装.']='This installation can be canceled.'
  ['可安装']=Installable
  ['可用落地']='Available egress'
  ['可能修改']='may be modified'
  ['可能被其他网站使用']='May be used by other websites'
  ['可输入域名']='Domain name can be entered'
  ['可选功能']=Optional
  ['合计']=Total
  ['同意安装']='Agree to install'
  ['后重试.']='Try again later.'
  ['启停']='Start and stop'
  ['启停配置无效.']='The start and stop configuration is invalid.'
  ['启动标识']='Startup ID'
  ['启动第三方系统脚本']='Start third-party system scripts'
  ['启用']=Enable
  ['和']=and
  ['和当前业务连接, 请先保存其他任务.']='To connect to the current business, please save other tasks first.'
  ['回源']=Origin
  ['回源占用']='Back to source occupation'
  ['回源地址']='Return to source address'
  ['回源已更新: ']='The source has been updated:'
  ['回源端口']='Return-to-origin port'
  ['回源端口会占用']='The return-to-origin port will be occupied'
  ['回源端口冲突']='Back-to-origin port conflict'
  ['回源端口冲突: ']='Return-to-origin port conflict:'
  ['回源端口无效']='The return-to-origin port is invalid'
  ['回源端口无效.']='The return-to-origin port is invalid.'
  ['回源端口相同.']='The return-to-origin port is the same.'
  ['固定隧道']='fixed tunnel'
  ['在线安装']='Online installation'
  ['在线安装会先获取并校验最新版本脚本, 再替换本地脚本.']='Online installation will first fetch and verify the latest script, then replace the local script.'
  ['域名']=Domain
  ['域名.']='domain name.'
  ['域名无效']='Invalid domain name'
  ['域名格式不正确.']='The domain name format is incorrect.'
  ['域名规则']='Domain rules'
  ['域名: ']='Domain name:'
  ['基础服务']='Basic services'
  ['备份不能直接保存到项目根目录.']='Backups cannot be saved directly to the project root directory.'
  ['备份位置']='Backup location'
  ['备份归档']='Backup archive'
  ['备份归档不包含可恢复的节点配置']='Backup archive does not contain recoverable node configuration'
  ['备份归档为空.']='The backup archive is empty.'
  ['备份归档创建失败.']='Backup archive creation failed.'
  ['备份归档包含符号链接或其他特殊文件, 拒绝恢复.']='The backup archive contains symbolic links or other special files, which refuses to be restored.'
  ['备份归档包含越界路径, 拒绝恢复.']='The backup archive contains an out-of-bounds path and is refused recovery.'
  ['备份恢复']='Backup / Restore'
  ['备份操作']='Backup operation'
  ['备份文件不存在: ']='The backup file does not exist:'
  ['备份文件夹必须使用绝对路径.']='The backup folder must use an absolute path.'
  ['备份文件必须以']='The backup file must end with'
  ['备份来源']='Backup source'
  ['备份目录中没有可恢复的归档: ']='There are no recoverable archives in the backup directory:'
  ['备份结构中缺少']='missing from backup structure'
  ['备份节点配置']='Backup node configuration'
  ['备份路径必须使用绝对路径.']='The backup path must use an absolute path.'
  ['备份配置']='Backup configuration'
  ['失败']=Failed
  ['字段或节点无效']='Field or node is invalid'
  ['安装']=Install
  ['安装.']=Installation.
  ['安装依赖准备失败.']='Installation dependency preparation failed.'
  ['安装准备']='Installation preparation'
  ['安装后还需按官方说明为公网接口启用']='After installation, you need to enable the public network interface according to the official instructions.'
  ['安装器']=installer
  ['安装器.']=installer.
  ['安装失败; 当前发行版可能不受']='Installation failed; current distribution may not be supported'
  ['安装完成, 服务检查通过.']='The installation is complete and the service check passed.'
  ['安装已停止, 未覆盖现有服务.']='Installation stopped and existing services were not overwritten.'
  ['安装已完成, 但服务检查未全部通过; 请修复后再使用节点.']='The installation is complete, but all service checks did not pass; please repair before using the node.'
  ['安装方式']='Installation method'
  ['安装条件.']='Installation conditions.'
  ['安装脚本与校验值暂不一致, 正在重新获取(']='The installation script and the verification value are temporarily inconsistent and are being obtained again ('
  ['安装说明']='Installation instructions'
  ['安装配置']='Installation configuration'
  ['官方']=official
  ['官方依赖.']='Official reliance.'
  ['官方安装器']='Official installer'
  ['官方安装器执行失败.']='The official installer failed to execute.'
  ['官方安装器语法检查失败.']='The official installer syntax check failed.'
  ['官方核心已更新, 但全局流量账本未能初始化.']='The official core has been updated, but the global traffic ledger failed to initialize.'
  ['定时器已停止']='The timer has stopped'
  ['定时采集']='Regular collection'
  ['客户端, 注册与软件源?']='Client, registration and software source?'
  ['客户端.']=client.
  ['客户端切换到本地代理模式.']='The client switches to local proxy mode.'
  ['客户端安装完成.']='Client installation is complete.'
  ['客户端注册失败.']='Client registration failed.'
  ['客户端重新注册失败.']='Client re-registration failed.'
  ['客户端?']='Client?'
  ['将删除']='will be deleted'
  ['将安装']='will install'
  ['将检查更新']='Will check for updates'
  ['尚未安装.']='Not installed yet.'
  ['尚未采集']='Not collected yet'
  ['工具']=Tools
  ['已保留当前内核运行; 请稍后手动重启.']='The current kernel has been left running; please restart manually later.'
  ['已停止']=Stopped
  ['已停用.']=Disabled.
  ['已停用; 内核模块仍保留.']='Deprecated; kernel modules remain.'
  ['已关闭']=Closed
  ['已加载']=Loaded
  ['已卸载']=Uninstalled
  ['已取消']=Canceled
  ['已取消修改']='Changes cancelled'
  ['已取消停用']=Deactivated
  ['已取消内核升级']='Kernel upgrade canceled'
  ['已取消删除']=Undelete
  ['已取消卸载']='Uninstall canceled'
  ['已取消启动']='Startup canceled'
  ['已取消安装']='Installation canceled'
  ['已取消安装, 未写入配置.']='The installation has been canceled and the configuration has not been written.'
  ['已取消重置']='Reset canceled'
  ['已同步启用.']='Sync enabled.'
  ['已启动']=Started
  ['已启用']=Enabled
  ['已启用.']=Enabled.
  ['已启用; ']='Enabled;'
  ['已安装']=Installed
  ['已安装但']='Installed but'
  ['已安装并加载, 服务端与订阅配置已同步.']='Installed and loaded, server and subscription configurations have been synchronized.'
  ['已安装, 但找不到']='Installed but not found'
  ['已恢复修改前配置']='Configuration before modification has been restored'
  ['已恢复到执行恢复操作前的状态.']='Restored to the state before the restore operation was performed.'
  ['已改用']='Already used'
  ['已是目标版本.']='Already the target version.'
  ['已更新: ']=Updated:
  ['已被其他节点使用']='Already used by other nodes'
  ['已被占用']='Already occupied'
  ['已读取配置文件: ']='Configuration file read:'
  ['已通过']=Passed
  ['已配置']=Configured
  ['带宽']=Bandwidth
  ['常用操作']='Common actions'
  ['并复核当前内核的官方安装条件']='And review the official installation conditions of the current kernel'
  ['并跳过全部代理路径的']='and skip all proxy paths'
  ['应用配置']='Apply configuration'
  ['开关']=Switch
  ['开头']=Beginning
  ['异常']=Error
  ['异常: 本地']='Exception: local'
  ['异常: 进程未运行']='Exception: Process is not running'
  ['当前']=current
  ['当前为']=Currently
  ['当前入口']='Current entrance'
  ['当前内核']='Current kernel'
  ['当前内核不会立即切换, 现有服务会继续运行.']='The current core will not switch immediately and existing services will continue to run.'
  ['当前内核不支持加载']='The current kernel does not support loading'
  ['当前内核头文件并配置开机加载.']='The current kernel header file and configuration are loaded at boot.'
  ['当前内核支持安装']='The current kernel supports installation'
  ['当前内核未启用可加载模块(']='Loadable modules are not enabled in the current kernel ('
  ['当前内核缺少']='The current kernel is missing'
  ['当前显示']='Currently showing'
  ['当前核心的统计计数读取失败, 未重置历史数据.']='Failed to read the statistics count of the current core and the historical data was not reset.'
  ['当前没有']='No current '
  ['当前版本']='Current version'
  ['当前状态']='Current status'
  ['当前环境无法安全安装']='The current environment cannot be installed safely'
  ['当前环境是容器, 不能安全安装宿主机内核模块.']='The current environment is a container and the host kernel module cannot be safely installed.'
  ['当前系统不支持']='The current system does not support'
  ['当前脚本已是最新版本.']='The current script is the latest version.'
  ['当前落地']='Current egress'
  ['当前规则']='Current rules'
  ['当前运行内核']='Running kernel'
  ['当前运行内核的匹配头文件安装后仍不可用: ']='The matching header files for the currently running kernel are still unavailable after installation:'
  ['当前运行内核的精确头文件安装失败: ']='Installation of the exact header files for the currently running kernel failed:'
  ['当前运行进程不是']='The currently running process is not'
  ['当前配置']='Current configuration'
  ['待删除域名不能为空.']='The domain name to be deleted cannot be empty.'
  ['必填']=required
  ['保留']='keep'
  ['逗号分隔']='comma-separated'
  ['默认直连']='Direct by default'
  ['Direct · 恢复直连']='Direct · Restore direct connection'
  ['握手正常']='handshake OK'
  ['-=直连']='-=direct'
  ['必须以']='Must be'
  ['必须重启进入新内核, 再运行']='You must reboot into the new kernel and then run'
  ['恢复来源']='restore source'
  ['恢复节点配置']='Restore node configuration'
  ['恢复配置']='Restore config'
  ['或']=or
  ['或控制字符.']='or control characters.'
  ['或留空使用']='Or leave it blank to use'
  ['或输入']='or enter'
  ['执行']=Executed
  ['拒绝安装.']='Installation refused.'
  ['拒绝导入.']='Import refused.'
  ['拒绝覆盖.']='Deny coverage.'
  ['指向']='point to'
  ['探测未成功, 配置未变更.']='The detection was unsuccessful and the configuration has not been changed.'
  ['控制中心']='Control center'
  ['提醒']=Warning
  ['支持.']=Support.
  ['新内核与匹配头文件']='New kernel with matching header files'
  ['新内核与匹配头文件已安装.']='The new kernel with matching header files is installed.'
  ['新内核与匹配头文件?']='New kernel with matching headers?'
  ['新内核尚未启用; 请稍后重启, 再安装']='The new kernel has not been enabled yet; please reboot later and install again.'
  ['新内核或匹配头文件安装失败.']='Installation of new kernel or matching header files failed.'
  ['新增分类']='Add new category'
  ['新增域名']='Add domain name'
  ['新增域名不能为空.']='The new domain name cannot be empty.'
  ['新的节点参数']='New node parameters'
  ['无']=None
  ['无响应, 请检查当前核心配置与监听端口.']='No response, please check the current core configuration and listening port.'
  ['无效']=Invalid
  ['无效.']=Invalid.
  ['无效选项']='Invalid choice'
  ['无效选项(请输入']='Invalid option (please enter'
  ['无效选项: ']='Invalid choice: '
  ['无法使用']='Not available'
  ['无法初始化']='Unable to initialize'
  ['无法初始化流量数据库.']='Unable to initialize traffic database.'
  ['无法启动']='Unable to start'
  ['无法安装当前内核的精确头文件, 未继续安装']='Unable to install the exact header files for the current kernel, installation did not continue'
  ['无法把']='Can'"'"'t put it'
  ['无法构建']='Unable to build'
  ['无法确定']='Unable to determine'
  ['无法确认']='Unable to confirm'
  ['无法自动安装: 当前系统没有']='Unable to install automatically: The current system does not have'
  ['无法获取']='Unable to obtain'
  ['无法识别']=Unrecognized
  ['无法识别系统, 仅支持']='Unable to recognize the system, only supports'
  ['无法读取']='Unable to read'
  ['无法读取备份归档目录.']='Unable to read backup archive directory.'
  ['无法创建临时恢复目录.']='Unable to create the temporary restore directory.'
  ['无法读取备份归档.']='Unable to read the backup archive.'
  ['无法解压备份归档.']='Unable to extract the backup archive.'
  ['备份节点配置无效.']='The backup contains an invalid node configuration.'
  ['无法写入恢复后的节点配置.']='Unable to write the restored node configuration.'
  ['无法通过']='Unable to pass'
  ['无法重置流量统计.']='Unable to reset traffic statistics.'
  ['旧']=old
  ['时仅支持']='only supports'
  ['是']=yes
  ['暂不可读']='Not readable yet'
  ['更新']=update
  ['更新后验证失败, 正在自动回滚.']='Verification failed after update and is being automatically rolled back.'
  ['最新备份']='latest backup'
  ['最新安装脚本']='Latest installation script'
  ['最新版本']='Latest version'
  ['最近采集']='Recently collected'
  ['服务']=service
  ['服务器尚未加载']='The server has not loaded yet'
  ['服务器重启请求失败, 请手动执行']='Server restart request failed, please perform it manually'
  ['服务或端口异常']='Service or port exception'
  ['服务操作']='Service actions'
  ['服务文件一致']='Service files are consistent'
  ['服务文件不存在']='Service file does not exist'
  ['服务文件未同步']='Service files are not synchronized'
  ['服务状态']='Service status'
  ['服务管理']=Services
  ['未加载']='not loaded'
  ['未变更']=unchanged
  ['未启用']=Disabled
  ['未安装']='Not installed'
  ['未安装或未加载']='Not installed or not loaded'
  ['未安装新内核']='No new kernel installed'
  ['未执行任何变更.']='No changes were performed.'
  ['未找到']='not found'
  ['未找到节点: ']='Node not found:'
  ['未提供']='Not provided'
  ['未清理旧']='Not cleaning old'
  ['未监听.']='Not listening.'
  ['未知']=Unknown
  ['未知参数.可用参数: ']='Unknown parameters. Available parameters:'
  ['未知安装参数: ']='Unknown installation parameters:'
  ['未知安装模式: ']='Unknown installation mode:'
  ['未知页面提示模式: ']='Unknown page prompt mode:'
  ['未确认']=Unconfirmed
  ['公网 IP 查询失败 · 未确认出口']='Public IP lookup failed · Egress unverified'
  ['公网 IP 查询失败 · 无法确认 IPv4/IPv6']='Public IP lookup failed · IPv4/IPv6 unverified'
  ['未能验证公网出口, 请检查网络后重试.']='Could not verify public egress. Check the network and retry.'
  ['未能验证公网出口, 未生成 Sing-box 配置.']='Could not verify public egress. Sing-box configuration was not generated.'
  ['未运行']='Not running'
  ['未运行.']='Not running.'
  ['未运行或无法读取进程信息']='Not running or cannot read process information'
  ['未选择需要更新的组件.']='No components selected for update.'
  ['未通过']=failed
  ['未配置']='Not configured'
  ['本地']=local
  ['本地代理端口无效.']='The local proxy port is invalid.'
  ['本地安装']='Local installation'
  ['本地端口']='Local port'
  ['本地端口冲突']='local port conflict'
  ['本地端口无效']='Invalid local port'
  ['本次不会继续安装']='The installation will not continue this time'
  ['权限']=Permissions
  ['来源: ']=Source:
  ['构建标签.']='Build tags.'
  ['架构.']=architecture.
  ['架构没有受支持的内核元包升级引导.']='The architecture does not have a supported kernel metapackage upgrade boot.'
  ['查询失败']='Query failed'
  ['标签']=Label
  ['校验失败.']='Verification failed.'
  ['核心']=core
  ['核心服务已重启']='Core services have been restarted'
  ['核心服务重启']='Core service restart'
  ['格式不正确.']='The format is incorrect.'
  ['格式检查未通过']='Format check failed'
  ['检测到']=detected
  ['检测到未知命令链接']='Unknown command link detected'
  ['检测到现有']='Existing detected'
  ['检测到非本项目服务']='Non-project services detected'
  ['检测到非项目命令']='Non-project command detected'
  ['模块']=module
  ['模块.']=module.
  ['模块包']='module package'
  ['模块包结构无效.']='Invalid module package structure.'
  ['模块将保留.']='Modules will be retained.'
  ['模块已加载']='module loaded'
  ['模块未能加载.']='Module failed to load.'
  ['模块状态']='module status'
  ['模块, 请先执行']='module, please first execute "Install'
  ['次']=times
  ['正在停止']=Stopping
  ['正在创建节点配置备份']='Creating node configuration backup'
  ['正在刷新']=Refreshing
  ['正在启动']=Starting
  ['正在安装']=Installing
  ['正在安装已固定并校验的']='Installing fixed and verified'
  ['正在恢复修改前配置']='Restoring configuration before modification'
  ['正在恢复节点配置']='Restoring node configuration'
  ['正在校验备份归档']='Verifying backup archive'
  ['正在获取最新安装脚本']='Getting the latest installation script'
  ['正在配置']=Configuring
  ['正在重启服务器, ']='Restarting server,'
  ['正在重启核心服务']='Restarting core services'
  ['正常']=Healthy
  ['每分钟']='per minute'
  ['每次只能删除一个分类.']='Only one category can be deleted at a time.'
  ['每次只能删除一个域名.']='Only one domain name can be deleted at a time.'
  ['没有']=None
  ['没有可用的后续节点端口.']='No subsequent node ports are available.'
  ['注册删除失败.']='Registration deletion failed.'
  ['注册, 已取消启用.']='Registration, deactivated.'
  ['注册?']='Register?'
  ['流量数据库正忙, 请稍后重试.']='The traffic database is busy, please try again later.'
  ['流量统计']=Traffic
  ['流量统计定时器']='Traffic timer'
  ['流量统计定时器未运行.']='The traffic statistics timer is not running.'
  ['流量统计定时器运行正常.']='The traffic statistics timer is running normally.'
  ['流量统计已刷新.']='Traffic statistics have been refreshed.'
  ['流量统计已重置']='Traffic statistics have been reset'
  ['流量统计采集']='Traffic statistics collection'
  ['流量账本.']='Traffic ledger.'
  ['流量账本失败.']='Traffic ledger failed.'
  ['流量账本正忙.']='The traffic ledger is busy.'
  ['流量采集']='Traffic collector'
  ['添加分类']='Add category'
  ['添加域名']='Add domain name'
  ['添加节点']='Add node'
  ['版本.']=version.
  ['版本校验失败.']='Version verification failed.'
  ['状态']=Status
  ['状态报告']='Status report'
  ['用户运行此脚本.']='User runs this script.'
  ['用法: ']=Usage:
  ['的']=of
  ['的整数.']=integer.
  ['监听端口']='listening port'
  ['目标']=target
  ['目标.']=target.
  ['目标版本']='Target version'
  ['目标网址无效: ']='Invalid destination URL:'
  ['直连']='direct connection'
  ['直连出口']='Directly connected to the outlet'
  ['直连出站']='Direct egress'
  ['省略端口时使用']='Used when port is omitted'
  ['确认']=Confirm
  ['确认停用']='Confirm deactivation'
  ['确认删除并重新注册旧']='Confirm deletion and re-register the old'
  ['确认删除节点']='Confirm node deletion'
  ['确认卸载: ']='Confirm uninstall:'
  ['确认同时卸载']='Confirm to uninstall at the same time'
  ['确认启动第三方系统脚本?']='Are you sure you want to start the third-party system script?'
  ['确认安装']='Confirm installation'
  ['确认安装或更新']='Confirm installation or update'
  ['确认更新']='Confirm update'
  ['确认重置全部历史流量?']='Are you sure to reset all historical traffic?'
  ['空']=empty
  ['立即重启服务器?']='Restart the server now?'
  ['端口']=Port
  ['端口不能与']='Port cannot be used with'
  ['端口冲突: ']='Port conflict:'
  ['端口无效.']='The port is invalid.'
  ['端口相同.']='The ports are the same.'
  ['端口范围必须为']='Port range must be '
  ['端口过大, 无法为全部节点顺延监听端口.']='The port is too large and the listening port cannot be postponed for all nodes.'
  ['第三方']='third party'
  ['第三方工具']='Third party tools'
  ['第三方脚本不属于']='Third party scripts are not'
  ['等通用工具?可能被其他程序使用']='Waiting for a general tool? May be used by other programs'
  ['简体中文']='简体中文'
  ['管理命令']=Commands
  ['系统']=system
  ['系统内存']='system memory'
  ['系统工具']='System tools'
  ['系统未变更']='The system has not changed'
  ['系统环境']=System
  ['系统维护']=Maintenance
  ['系统缺少']='System is missing'
  ['累计值']='Cumulative value'
  ['组件已回滚到更新前版本, 请查看']='The component has been rolled back to the pre-update version, please check'
  ['组件更新']='Update components'
  ['缺少 jq, 无法检测最新正式版本: ']='Missing jq; cannot detect the latest stable release: '
  ['无法检测最新正式版本: ']='Cannot detect the latest stable release: '
  ['官方最新发布不是有效正式版本: ']='The latest official release is not a valid stable version: '
  ['组件版本']=Components
  ['结尾.']='The end.'
  ['统计']=statistics
  ['统计操作']='Traffic actions'
  ['统计数据未变更']='Statistics unchanged'
  ['统计状态']='Statistical status'
  ['统计起点']='statistical starting point'
  ['缺少']=Missing
  ['缺少 brutal 内核模块']='Missing brutal kernel module'
  ['缺少匹配头文件, 且']='A matching header file is missing, and'
  ['缺少配置事务快照.']='Configuration transaction snapshot is missing.'
  ['缺少项目所有权标记, 拒绝备份.']='Missing project ownership tag, backup rejected.'
  ['缺少项目所有权标记, 拒绝恢复节点配置.']='Missing project ownership tag, refusing to restore node configuration.'
  ['缺少项目所有权标记, 拒绝自动卸载; 请人工核对']='Project ownership tag is missing, automatic uninstallation is refused; please check manually'
  ['网络出站']=Egress
  ['脚本已更新, 正在使用新版继续安装.']='The script has been updated and the installation is continuing with the new version.'
  ['脚本统计']='Script runs'
  ['自动使用']='automatically used'
  ['自动适配']=Adaptive
  ['自适应']=Adaptive
  ['自适应订阅']='adaptive subscription'
  ['至少必须保留一个节点.']='At least one node must be retained.'
  ['至少需要一个域名或']='Requires at least one domain name or'
  ['节点']=node
  ['节点代理']='Node proxy'
  ['节点代理无效']='Node agent is invalid'
  ['节点代理格式无效']='Node agent format is invalid'
  ['节点列表']='Node list'
  ['节点协议']=Protocol
  ['节点协议无效']='Node protocol is invalid'
  ['节点参数']='Node parameters'
  ['节点已修改: ']='Node has been modified:'
  ['节点已删除: ']='Node deleted:'
  ['节点已添加: ']='Node added:'
  ['节点文件']='Node file'
  ['节点文件不存在, 请先安装.']='The node file does not exist, please install it first.'
  ['节点标签']=Label
  ['节点标签, 路径或端口重复.']='Duplicate node label, path, or port.'
  ['节点标签已存在: ']='Node label already exists:'
  ['节点标签无效: ']='Invalid node label:'
  ['节点标签无效: 不能为空, 首尾不能留空, 且不能包含']='The node label is invalid: it cannot be empty, the beginning and the end cannot be left blank, and it cannot contain'
  ['节点标签: ']='Node label:'
  ['节点概览']=Nodes
  ['节点端口与']='Node port and'
  ['节点端口与流量统计']='Node port and traffic statistics'
  ['节点端口仍被未知进程占用.为避免终止第三方服务, 安装已停止.']='The node port is still occupied by an unknown process. To avoid terminating third-party services, installation has been stopped.'
  ['节点端口错误: ']='Node port error:'
  ['节点管理']=Nodes
  ['节点落地']=Egress
  ['节点落地 IP']='Node egress IP'
  ['节点订阅']=Subscriptions
  ['节点配置']='Node config'
  ['节点配置不存在: ']='Node configuration does not exist:'
  ['节点配置为空: ']='Node configuration is empty:'
  ['节点配置备份完成: ']='Node configuration backup completed:'
  ['节点配置字段数量错误.']='The number of node configuration fields is wrong.'
  ['节点配置恢复失败, 已回滚到恢复前状态.']='The node configuration failed to be restored and has been rolled back to the state before restoration.'
  ['节点配置恢复失败, 正在回滚.']='Node configuration recovery failed and is being rolled back.'
  ['节点配置恢复完成: ']='Node configuration restoration is completed:'
  ['范围']=Scope
  ['菜单']=Menu
  ['行包含未知字段: ']='Row contains unknown fields:'
  ['行格式无效, 仅支持']='Invalid row format, only supported'
  ['行的单引号值无效.']='The row'"'"'s single quote value is invalid.'
  ['行的双引号值无效.']='The line'"'"'s double-quoted value is invalid.'
  ['行的未引用值不能包含空格或']='The unquoted value of a row cannot contain spaces or'
  ['被']=Be
  ['要删除的分类: ']='Categories to be deleted:'
  ['要删除的域名: ']='Domain name to be deleted:'
  ['规则']=Rules
  ['规则操作']='Rule operation'
  ['规则集, 旧配置未改动.']='Rule set, old configuration unchanged.'
  ['订阅']=Subscription
  ['订阅中心']='Subscription Center'
  ['订阅链接']='Subscription link'
  ['订阅面板']='Subscription panel'
  ['设置']=Set
  ['诊断完成']='Diagnostics complete'
  ['诊断结果']='Diagnostic result'
  ['语法检查失败.']='Syntax check failed.'
  ['语言设置']=Language
  ['语言设置已保存']='Language preference saved'
  ['请使用']='Please use'
  ['请先启用']='Please enable first'
  ['请先执行安装']='Please install first'
  ['请同步确认']='Please confirm simultaneously'
  ['请执行项目安装更新依赖.']='Please execute the project to install and update dependencies.'
  ['请确认']='Please confirm'
  ['请输入']='Please enter'
  ['请输入有效域名']='Please enter a valid domain name'
  ['请输入标准']='Please enter criteria'
  ['请选择节点落地']='Please select the node landing'
  ['请选择: ']='Select: '
  ['路径']=Path
  ['路径冲突']='path conflict'
  ['路径无效']='Invalid path'
  ['路由分流']=Routing
  ['软件包卸载失败, 请手工检查.']='Uninstallation of the software package failed, please check manually.'
  ['软件包索引']='Package index'
  ['软件包索引更新失败, 无法复核']='Package index update failed and cannot be reviewed'
  ['软件包索引更新失败, 未安装新内核.']='Package index update failed, new kernel not installed.'
  ['软件源.']='Software source.'
  ['软件源不可用; 请检查系统版本和网络后重试.']='The software source is unavailable; please check the system version and network and try again.'
  ['软件源并安装']='Software source and installation'
  ['软件源签名密钥下载失败.']='Software source signing key download failed.'
  ['软件源签名密钥指纹校验失败.']='Software source signature key fingerprint verification failed.'
  ['轻量版仅支持使用']='The lightweight version only supports the use of'
  ['输入']=input
  ['运行中']=Running
  ['运行内存']=Memory
  ['运行检查']='Runtime checks'
  ['监听正常.']='is listening normally.'
  ['端口检测: 本地端口监听正常.']='Port check: All local ports are listening normally.'
  ['端口检测失败 · 未监听: ']='Port check failed · Not listening: '
  ['公网传输探测超时, 未确认连通性; 请用客户端实测.']='Public transport probe timed out; connectivity is unconfirmed. Please test with a client.'
  ['运行正常.']='It works fine.'
  ['运行状态']='Runtime status'
  ['运行观测']=Monitoring
  ['运行诊断']=Diagnostics
  ['返回']=Back
  ['返回了无法解析的全局计数.']='An unresolved global count was returned.'
  ['进程内存不可读']='Process memory is not readable'
  ['连接即将断开']='The connection is about to be lost'
  ['连接恢复后, 请重新运行']='Once the connection is restored, run again'
  ['退出']=Exit
  ['退出脚本']=Exit
  ['选择']=Choose
  ['选择节点']='Select node'
  ['选项无效']='Invalid choice'
  ['部分进程不可读']='Some processes are unreadable'
  ['部分通用工具卸载失败, 请手工检查.']='Uninstallation of some common tools failed, please check manually.'
  ['配置']=Config
  ['配置.']=configuration.
  ['配置中心']=Configuration
  ['配置关闭']='Configuration off'
  ['配置导入']='Import config'
  ['配置导入已完成']='Configuration import completed'
  ['已恢复原配置, 服务未能恢复运行.']='Previous configuration restored. One or more services failed to recover.'
  ['无法创建配置快照.']='Could not create a configuration snapshot.'
  ['无法打开配置锁.']='Could not open the configuration lock.'
  ['另一个配置操作正在运行.']='Another configuration operation is in progress.'
  ['与快照不符或快照不可读']='Snapshot differs or is unreadable'
  ['未能保存上次有效配置']='Could not save the configuration snapshot.'
  ['配置已生效']='Configuration has taken effect'
  ['配置文件中的']='in the configuration file'
  ['配置文件必须是可读的普通文件, 且不能是符号链接: ']='The configuration file must be a readable ordinary file and cannot be a symbolic link:'
  ['配置文件第']='Configuration file no.'
  ['配置文件绝对路径: ']='Configuration file absolute path:'
  ['配置文件超过']='Profile exceeds'
  ['配置文件路径不能为空.']='The configuration file path cannot be empty.'
  ['配置无效.']='Invalid configuration.'
  ['配置未变更']='Configuration unchanged'
  ['配置未生效']='Configuration does not take effect'
  ['配置检查']='Configuration check'
  ['配置文件必须使用绝对路径.']='Use an absolute path to the config file.'
  ['逗号分隔, + 添加, - 删除, 省略符号则添加.']='Separate with commas. Use + to add (default) or - to remove.'
  ['配置维护']='Config maintenance'
  ['重载配置']='Reload config'
  ['导入配置']='Import config'
  ['节点 WARP']='Node WARP'
  ['geosite 规则']='geosite rules'
  ['分流模式']='Routing mode'
  ['分流模式无效.']='Invalid routing mode.'
  ['跳过 WARP']='Bypass WARP'
  ['Global · 跟随全局']='Global · Use global rules'
  ['Custom · 独立设置']='Custom · Use node rules'
  ['Off    · 跳过 WARP']='Off    · Bypass WARP'
  ['节点标签不能为空.']='Node tag cannot be empty.'
  ['配置输入']='Configuration input'
  ['配置验证失败']='Configuration verification failed'
  ['重启会立即中断']='Restart will interrupt immediately'
  ['重启后未运行.']='Not running after restarting.'
  ['重启后尚未就绪.']='Not ready after restarting.'
  ['WARP SOCKS5 未就绪.']='WARP SOCKS5 is not ready.'
  ['warp-svc 尚未就绪, 无法连接 WARP 本地控制接口.']='warp-svc is not ready. Could not reach the local WARP control interface.'
  ['重启后系统才会使用新内核.']='The system will use the new kernel only after restarting.'
  ['重启服务']='Restart service'
  ['重启核心服务']='Restart core services'
  ['重启确认']='Restart confirmation'
  ['重启范围']='Restart scope'
  ['重新注册.']='Register again.'
  ['重置统计']='Reset traffic'
  ['错误']=Error
  ['需注意']='Need to pay attention'
  ['项异常']='Item exception'
  ['项探测超时']='Item detection timeout'
  ['项目卸载']='Uninstall project'
  ['项目安装']='Install project'
  ['项目文件']='project files'
  ['项目服务']='Project services'
  ['项目未变更']='The project has not changed'
  ['项目目录内仅允许使用默认备份目录']='Only the default backup directory is allowed in the project directory'
  ['项目目录解析结果异常, 拒绝递归删除: ']='The project directory parsing result is abnormal and recursive deletion is refused:'
  ['项目管理']=Project
  ['项目配置']='Project configuration'
  ['项目配置与统计数据']='Project configuration and statistics'
  ['顺延后的节点端口会占用']='The node port after postponement will occupy'
  ['顺延后的节点端口会占用流量统计']='The postponed node port will occupy traffic statistics'
  ['风险提示']='Risk warning'
  ['默认']=Default
  ['默认保留']='Keep by default'
  ['默认目录']='default directory'
  ['默认)']='default)'
)
}
ui_text() {
  local rest="$*" output="" prefix part translated key candidate best_prefix best_key
  if [[ "${UI_LANGUAGE:-zh}" == zh || -z "$rest" ]]; then builtin printf '%s' "$rest"; return; fi
  load_ui_dictionary
  # Literal dictionary matches do not depend on platform-specific Chinese collation ranges.
  if [[ -n "${UI_EN[$rest]+present}" ]]; then builtin printf '%s' "${UI_EN[$rest]}"; return; fi
  while [[ -n "$rest" ]]; do
    best_key=""; best_prefix="$rest"
    for key in "${!UI_EN[@]}"; do
      [[ "$rest" == *"$key"* ]] || continue
      candidate="${rest%%"$key"*}"
      if [[ -z "$best_key" ]] || ((${#candidate} < ${#best_prefix})) ||
         { ((${#candidate} == ${#best_prefix})) && ((${#key} > ${#best_key})); }; then
        best_key="$key"; best_prefix="$candidate"
      fi
    done
    [[ -n "$best_key" ]] || { output+="$rest"; break; }
    prefix="$best_prefix"; part="$best_key"
    rest="${rest#"$prefix$part"}"; translated="${UI_EN[$part]}"
    [[ -z "$prefix" || "$prefix" != *[A-Za-z0-9] ]] || prefix+=" "
    [[ -z "$rest" || "$rest" != [A-Za-z0-9]* ]] || translated+=" "
    output+="${prefix}${translated}"
  done
  output="${output//：/: }"; output="${output//（/(}"; output="${output//）/)}"
  output="${output//；/; }"; output="${output//，/, }"; output="${output//。/.}"
  builtin printf '%s' "$output"
}
ui_printf() {
  local format
  format="$(ui_text "$1")"; shift
  builtin printf "$format" "$@"
}

ui_line() {
  local char="${1:--}"
  UI_LAST_WAS_LINE=1
  printf '%s%*s%s\n' "$C_BRIGHT_BLUE" "$UI_WIDTH" '' "$C_RESET" | tr ' ' "$char"
}
ui_ok() { printf '%s✓ %s%s\n' "$C_BRIGHT_GREEN" "$(ui_text "$*")" "$C_RESET"; }
ui_warn() { printf '%s! %s%s\n' "$C_BRIGHT_YELLOW" "$(ui_text "$*")" "$C_RESET"; }
ui_err() { printf '%s✗ %s%s\n' "$C_ERR_RED" "$(ui_text "$*")" "$C_ERR_RESET" >&2; }
ui_info() { printf '%s• %s%s\n' "$C_BRIGHT_CYAN" "$(ui_text "$*")" "$C_RESET"; }
green() { ui_ok "$@"; }
yellow() { ui_warn "$@"; }
red() { ui_err "$@"; }
info() { ui_info "$@"; }
display_width() {
  local LC_ALL=C
  local text="$1" character code continuation remaining width=0
  while [[ -n "$text" ]]; do
    character="${text:0:1}"; text="${text:1}"
    printf -v code '%d' "'$character"
    remaining=0
    if ((code >= 0xc2 && code <= 0xdf)); then
      remaining=1; code=$((code & 0x1f))
    elif ((code >= 0xe0 && code <= 0xef)); then
      remaining=2; code=$((code & 0x0f))
    elif ((code >= 0xf0 && code <= 0xf4)); then
      remaining=3; code=$((code & 0x07))
    fi
    while ((remaining > 0)) && [[ -n "$text" ]]; do
      printf -v continuation '%d' "'${text:0:1}"
      ((continuation >= 0x80 && continuation <= 0xbf)) || break
      text="${text:1}"
      code=$(((code << 6) | (continuation & 0x3f)))
      remaining=$((remaining - 1))
    done
    if (( (code >= 0x0300 && code <= 0x036f) || (code >= 0xfe00 && code <= 0xfe0f) )); then
      continue
    elif (( (code >= 0x1100 && code <= 0x115f) || code == 0x2329 || code == 0x232a ||
      (code >= 0x2e80 && code <= 0xa4cf && code != 0x303f) ||
      (code >= 0xac00 && code <= 0xd7a3) || (code >= 0xf900 && code <= 0xfaff) ||
      (code >= 0xfe10 && code <= 0xfe19) || (code >= 0xfe30 && code <= 0xfe6f) ||
      (code >= 0xff00 && code <= 0xff60) || (code >= 0xffe0 && code <= 0xffe6) ||
      (code >= 0x1f300 && code <= 0x1faff) || (code >= 0x20000 && code <= 0x3fffd) )); then
      width=$((width + 2))
    else width=$((width + 1)); fi
  done
  printf '%s' "$width"
}
pad_right() {
  local text="$1" target="$2" width pad
  width="$(display_width "$text")"
  pad=$((target - width))
  ((pad < 0)) && pad=0
  printf '%s%*s' "$text" "$pad" ''
}
pad_left() {
  local text="$1" target="$2" width pad
  width="$(display_width "$text")"
  pad=$((target - width))
  ((pad < 0)) && pad=0
  printf '%*s%s' "$pad" '' "$text"
}
clip_text() {
  local text="$1" target="$2" clipped="$1"
  if (( $(display_width "$text") <= target )); then
    printf '%s' "$text"
    return
  fi
  while [[ -n "$clipped" ]] && (( $(display_width "$clipped") > target - 1 )); do
    clipped="${clipped:0:${#clipped}-1}"
  done
  printf '%s~' "$clipped"
}
fit_text() {
  local text target
  text="$(clip_text "$1" "$2")"
  target="$2"
  pad_right "$text" "$target"
}
ui_page() {
  local title mode="${2:-none}" hint="" hint_text="" title_width hint_width padding default_text exit_text
  title="$(ui_text "$1")"
  [[ -z "${3:-}" ]] || title="${PROJECT_NAME} · $3 $title"
  case "$mode" in
    main) hint_text="退出" ;;
    back) hint_text="返回" ;;
    cancel) hint_text="取消" ;;
    default) hint="Enter · 默认 | 0 · 退出" ;;
    none) ;;
    *) die "未知页面提示模式: ${mode}" ;;
  esac
  hint_text="$(ui_text "$hint_text")"; hint="$(ui_text "$hint")"
  default_text="$(ui_text 默认)"; exit_text="$(ui_text 退出)"
  [[ -z "$hint_text" ]] || hint="0 · ${hint_text}"
  printf '%s%s◆ %s%s' "$C_BOLD" "$C_BRIGHT_MAGENTA" "$title" "$C_RESET"
  if [[ -n "$hint" ]]; then
    title_width="$(display_width "◆ $title")"
    hint_width="$(display_width "$hint")"
    padding=$((UI_WIDTH - title_width - hint_width))
    if ((padding < 2)); then
      [[ -n "${3:-}" ]] || printf '\n'
      padding=2
    fi
    if [[ "$mode" == "default" ]]; then
      printf '%*s%sEnter%s · %s%s%s | %s0%s · %s%s%s\n' "$padding" '' \
        "$C_BRIGHT_YELLOW" "$C_RESET" "$C_BRIGHT_WHITE" "$default_text" "$C_RESET" \
        "$C_BRIGHT_YELLOW" "$C_RESET" "$C_BRIGHT_WHITE" "$exit_text" "$C_RESET"
    else
      printf '%*s%s0%s · %s%s\n' "$padding" '' "$C_BRIGHT_YELLOW" "$C_BRIGHT_WHITE" \
        "$hint_text" "$C_RESET"
    fi
  else
    printf '\n'
  fi
  ui_line
}
brand() {
  local mode="${2:-none}"
  case "$mode" in main|back|cancel) mode=default ;; esac
  ui_page "$1" "$mode" "${3:-}"
  show_script_runs
}
system_summary() {
  local os="Linux" arch kernel
  if [[ -r /etc/os-release ]]; then
    os="$(
      # shellcheck disable=SC1091
      source /etc/os-release
      printf '%s' "${NAME:-${PRETTY_NAME:-Linux}}${VERSION_ID:+ $VERSION_ID}"
    )"
  fi
  case "$(uname -m)" in
    x86_64|amd64) arch="amd64" ;;
    aarch64|arm64) arch="arm64" ;;
    *) arch="$(uname -m)" ;;
  esac
  kernel="$(uname -r)"
  printf '%s · %s · Kernel %s' "$os" "$arch" "${kernel%%[+-]*}"
}
ip_json_string() {
  if command -v jq >/dev/null 2>&1; then
    jq -rs --arg key "$2" 'select(length == 1) | .[0] | objects | .[$key] | strings' \
      <<<"$1" 2>/dev/null || true
  else
    # The install path can reach this before jq is available. Both APIs return flat objects.
    local json object_pattern='^[[:space:]]*\{.*\}[[:space:]]*$'
    json="$(tr '\n' ' ' <<<"$1")"
    [[ "$json" =~ $object_pattern ]] || return 0
    sed -n "s/.*\"$2\"[[:space:]]*:[[:space:]]*\"\([^\"]*\)\".*/\1/p" <<<"$json"
  fi
}
public_ip_from_json() {
  local family="$1" ip
  ip="$(ip_json_string "$2" ip)"
  case "$family" in
    4) valid_ipv4 "$ip" || return 1 ;;
    6) [[ "$ip" == *:* && "$ip" != :: && "$ip" != ::1 ]] &&
       valid_ipv6 "$ip" || return 1 ;;
    *) return 1 ;;
  esac
  printf '%s\n' "$ip"
}

public_ip_query() {
  local family="$1" route source destination=1.1.1.1 json url
  [[ "$family" == 4 || "$family" == 6 ]] || return 1
  [[ "$family" != 6 ]] || destination=2606:4700:4700::1111
  route="$(ip -"$family" route get "$destination" 2>/dev/null)" || return 1
  source="$(awk '{for(i=1;i<NF;i++) if($i=="src") {print $(i+1); exit}}' <<<"$route")"
  case "$family" in
    4) valid_ipv4 "$source" && [[ "$source" != 0.* && "$source" != 127.* && "$source" != 169.254.* ]] || return 1 ;;
    6) [[ "$source" == *:* && "$source" != :: && "$source" != ::1 && "${source,,}" != fe[89ab]* ]] || return 1 ;;
  esac
  for url in "$GEOJS_GEO_URL" "https://$family.ident.me/json"; do
    if json="$(curl -"$family"fsS --noproxy '*' --interface "$source" --connect-timeout 2 --max-time 3 \
      "$url" 2>/dev/null)" && public_ip_from_json "$family" "$json" >/dev/null; then
      printf '%s\n' "$json"
      return 0
    fi
  done
  # A usable route with no verified response is distinct from a missing route.
  return 0
}
detect_public_ips() {
  local stage ipv4_pid ipv6_pid
  [[ "${PUBLIC_IPS_DETECTED:-0}" == 1 ]] && return 0
  stage="$(mktemp -d)" || return 1
  public_ip_query 4 >"$stage/ipv4" & ipv4_pid=$!
  public_ip_query 6 >"$stage/ipv6" & ipv6_pid=$!
  PUBLIC_IPV4_ROUTE=1 PUBLIC_IPV6_ROUTE=1
  wait "$ipv4_pid" || PUBLIC_IPV4_ROUTE=0
  wait "$ipv6_pid" || PUBLIC_IPV6_ROUTE=0
  PUBLIC_IPV4_JSON="$(cat "$stage/ipv4")"
  PUBLIC_IPV6_JSON="$(cat "$stage/ipv6")"
  rm -rf "$stage"
  PUBLIC_IPV4="$(public_ip_from_json 4 "$PUBLIC_IPV4_JSON" || true)"
  PUBLIC_IPV6="$(public_ip_from_json 6 "$PUBLIC_IPV6_JSON" || true)"
  PUBLIC_IPS_DETECTED=1
}
direct_strategy() {
  if [[ -n "$PUBLIC_IPV4" && -z "$PUBLIC_IPV6" ]]; then printf ipv4_only; return
  elif [[ -z "$PUBLIC_IPV4" && -n "$PUBLIC_IPV6" ]]; then printf ipv6_only; return; fi
  case "${1:-}" in
    direct:ipv4) printf prefer_ipv4 ;;
    direct:ipv6) printf prefer_ipv6 ;;
    *) printf prefer_ipv4 ;;
  esac
}
select_node_egress() {
  local current="$1" choice default=4
  detect_public_ips
  [[ "$current" == direct:ipv6 || ( -z "$PUBLIC_IPV4" && -n "$PUBLIC_IPV6" ) ]] && default=6
  [[ -n "$PUBLIC_IPV4" || -n "$PUBLIC_IPV6" ]] || die "未能验证公网出口, 请检查网络后重试."
  menu_hint "$(pad_right "$(ui_text 'IPv4 出口')" "$UI_LABEL_WIDTH")  ${PUBLIC_IPV4:-没有}"
  menu_hint "$(pad_right "$(ui_text 'IPv6 出口')" "$UI_LABEL_WIDTH")  ${PUBLIC_IPV6:-没有}"
  if [[ -n "$PUBLIC_IPV4" && -n "$PUBLIC_IPV6" ]]; then
    read_input "直连出口 [IPv4 / IPv6; 默认 IPv${default}]: " choice
    case "${choice,,}" in
      "") choice="$default" ;;
      ipv4|4) choice=4 ;;
      ipv6|6) choice=6 ;;
      *) die "出口只能选择 IPv4 或 IPv6." ;;
    esac
  elif [[ -n "$PUBLIC_IPV4" ]]; then choice=4
  else choice=6; fi
  NODE_EGRESS="direct:ipv${choice}"
}
service_process_ids() {
  local unit="$1" group main base
  main="$(systemctl show "$unit" -p MainPID --value 2>/dev/null || true)"
  [[ "$main" =~ ^[1-9][0-9]*$ ]] && printf '%s\n' "$main"
  group="$(systemctl show "$unit" -p ControlGroup --value 2>/dev/null || true)"
  # 不读取根 cgroup, 避免将整台 VPS 或其他服务统计为项目进程.
  [[ "$group" == /* && "$group" != / && "$group" != *..* ]] || return 0
  for base in "${CGROUP_ROOT:-/sys/fs/cgroup}" "${CGROUP_ROOT:-/sys/fs/cgroup}/systemd"; do
    [[ -d "$base$group" ]] || continue
    find "$base$group" -type f -name cgroup.procs -exec cat {} + 2>/dev/null || true
  done
}
traffic_timer_running() {
  local state
  state="$(systemctl show "${TRAFFIC_TIMER}.timer" -p SubState --value 2>/dev/null)" || return 1
  [[ "$state" == waiting || "$state" == running ]]
}

traffic_timer_status() {
  if traffic_timer_running; then
    ui_printf '已启用 · 每分钟'
  else ui_printf '未启用 · 定时器已停止'; fi
}
is_direct_outbound() { [[ -z "$1" || "$1" == direct || "$1" == direct:ipv4 || "$1" == direct:ipv6 ]]; }
GEOJS_GEO_URL="https://get.geojs.io/v1/ip/geo.json"
public_ip_details() {
  local family="$1" json ip country asn organization
  [[ "$family" == "4" || "$family" == "6" ]] || return 2
  if [[ "${PUBLIC_IPS_DETECTED:-0}" == 1 ]]; then
    if [[ "$family" == 4 ]]; then json="${PUBLIC_IPV4_JSON:-}"; else json="${PUBLIC_IPV6_JSON:-}"; fi
  else
    json="$(public_ip_query "$family")" || return 1
  fi
  json="$(tr '\n' ' ' <<<"$json")"
  [[ -n "$json" ]] || return 1
  if command -v jq >/dev/null 2>&1; then
    IFS='|' read -r ip country asn organization < <(jq -r '
      [.ip // "", .country_code // .cc // "", .asn // "", .organization_name // .organization // .aso // ""]
      | map(tostring) | join("|")' <<<"$json" 2>/dev/null) || return 1
  else
    ip="$(ip_json_string "$json" ip)"
    country="$(ip_json_string "$json" country_code)"
    [[ -n "$country" ]] || country="$(ip_json_string "$json" cc)"
    asn="$(sed -n 's/.*"asn"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' <<<"$json" | head -n 1)"
    organization="$(ip_json_string "$json" organization_name)"
    [[ -n "$organization" ]] || organization="$(ip_json_string "$json" organization)"
    [[ -n "$organization" ]] || organization="$(ip_json_string "$json" aso)"
  fi
  if [[ "$family" == "4" ]]; then
    valid_ipv4 "$ip" || return 1
  else
    [[ "$ip" != :: && "$ip" != ::1 && "$ip" == *:* ]] && valid_endpoint_host "$ip" || return 1
  fi
  organization="$(sed -E 's/^AS[0-9]+[[:space:]]+//' <<<"$organization")"
  [[ "$asn" =~ ^[0-9]+$ ]] && asn="AS${asn}"
  printf '%s|%s|%s|%s' "$ip" "${country:-未知}" "${asn:-未知}" "${organization:-未知}"
}
public_ip_missing() {
  local route="PUBLIC_IPV${1}_ROUTE"
  if [[ "${!route:-1}" == 0 ]]; then
    printf '未检测到可用路由'
  else
    printf '公网 IP 查询失败 · 未确认出口'
  fi
}

public_ipv4_details() { public_ip_details 4; }
public_ipv6_details() { public_ip_details 6; }
public_node_egress_ip() {
  local family="${OUTBOUND_IP_FAMILY:-auto}" details=""
  case "$family" in
    ipv4) details="$(public_ipv4_details 2>/dev/null || true)" ;;
    ipv6) details="$(public_ipv6_details 2>/dev/null || true)" ;;
    auto)
      details="$(public_ipv4_details 2>/dev/null || true)"
      [[ -n "$details" ]] || details="$(public_ipv6_details 2>/dev/null || true)"
      ;;
    *) ;;
  esac
  if [[ -n "$details" ]]; then printf '%s' "${details%%|*}"
  else ui_printf '未知'
  fi
}
effective_outbound_ip_family() {
  case "${OUTBOUND_IP_FAMILY:-auto}" in
    ipv4) printf 'ipv4' ;;
    ipv6) printf 'ipv6' ;;
    auto)
      if public_ipv4_details >/dev/null 2>&1; then printf 'ipv4'
      elif public_ipv6_details >/dev/null 2>&1; then printf 'ipv6'
      else return 1
      fi
      ;;
    *) return 2 ;;
  esac
}
node_overview() {
  [[ -s "$NODES_CONFIG" ]] || { printf 'VLESS 0 · VMess 0 · Trojan 0'; return; }
  awk -F'|' '
    {protocols[$2]++}
    END {
      printf "VLESS %d · VMess %d · Trojan %d", protocols["vless"], protocols["vmess"], protocols["trojan"]
    }
  ' "$NODES_CONFIG"
}
control_panel() {
  local UI_LABEL_WIDTH=12
  printf '%s%s' "$C_BOLD" "$C_BRIGHT_CYAN"
  cat <<'EOF'
    ___                     _____ _             __
   /   |  _________ _____  / ___/(_)___  ____ _/ /_  ____  _  __
  / /| | / ___/ __ `/ __ \ \__ \/ / __ \/ __ `/ __ \/ __ \| |/_/
 / ___ |/ /  / /_/ / /_/ /___/ / / / / / /_/ / /_/ / /_/ />  <
/_/  |_/_/   \__, /\____//____/_/_/ /_/\__, /_.___/\____/_/|_|
            /____/                    /____/
EOF
  printf '%s\n' "$C_RESET"
  printf '%s%s%s  %sv%s%s · Argo Tunnel · Sing-box Core\n' \
    "$C_BOLD" "$C_BRIGHT_MAGENTA" "$PROJECT_NAME" "$C_BRIGHT_YELLOW" "$VERSION" "$C_RESET"
  key_value "功能特性" "WS/TLS · WARP · h2mux · TCP Brutal"
  key_value "系统环境" "$(system_summary)"
  show_script_runs
  ui_line
  UI_TIGHT_SECTION=1
}
service_status() {
  local service="$1"
  if ! systemctl list-unit-files "${service}.service" --no-legend 2>/dev/null |
    grep -q "^${service}.service"; then
    ui_printf '未安装'
  elif systemctl is-active --quiet "$service"; then
    ui_printf '已启用 · 运行中'
  elif systemctl is-enabled --quiet "$service" 2>/dev/null; then
    ui_printf '已启用 · 异常: 进程未运行'
  else
    ui_printf '未启用 · 已停止'
  fi
}
service_label() {
  case "$1" in
    nginx) printf 'Nginx' ;;
    "$CORE_SERVICE") printf '%s Core' "Sing-box" ;;
    "$ARGO_SERVICE") printf 'Argo Tunnel' ;;
    *) printf '%s' "$1" ;;
  esac
}
warp_status() {
  if [[ "${WARP_ENABLED:-0}" != "1" ]]; then
    ui_printf '未启用 · 可选功能'
  elif warp_proxy_listening; then
    ui_printf '已启用 · 运行中 · 127.0.0.1:%s' "$WARP_PROXY_PORT"
  else
    ui_printf '已启用 · 异常: 本地 SOCKS5 不可用'
  fi
}
component_version_value() {
  local core_version tunnel_version version_color
  core_version="$(local_core_version 2>/dev/null || ui_printf '未安装')"
  tunnel_version="$(local_cloudflared_version 2>/dev/null || ui_printf '未安装')"
  field_label "组件版本"
  printf '%sSing-box ' "$C_BRIGHT_WHITE"
  version_color="$C_BRIGHT_WHITE"
  [[ "$core_version" != [0-9]* ]] || version_color="$C_BRIGHT_YELLOW"
  printf '%s%s%s · cloudflared ' "$version_color" "$core_version" "$C_BRIGHT_WHITE"
  version_color="$C_BRIGHT_WHITE"
  [[ "$tunnel_version" != [0-9]* ]] || version_color="$C_BRIGHT_YELLOW"
  printf '%s%s%s\n' "$version_color" "$tunnel_version" "$C_RESET"
}
ui_pause() {
  if [[ -t 0 && -t 1 && "${TERM:-dumb}" != dumb ]]; then
    sleep 0.06
  fi
}

ui_clear_screen() {
  if [[ -t 0 && -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != dumb ]]; then
    printf '\033[H\033[2J'
  fi
}

section() {
  if [[ "${UI_TIGHT_SECTION:-0}" == "1" || "${UI_LAST_WAS_LINE:-0}" == "1" ]]; then
    UI_TIGHT_SECTION=0
  else
    printf '\n'
  fi
  UI_LAST_WAS_LINE=0
  ui_pause
  printf '%s%s▸ %s%s\n' "$C_BOLD" "$C_BRIGHT_BLUE" "$(ui_text "$*")" "$C_RESET"
}
subsection() { section "$*"; }
field_label() {
  printf '%s' "$C_BRIGHT_CYAN"
  pad_right "$(ui_text "$1")" "$UI_LABEL_WIDTH"
  printf '%s  ' "$C_RESET"
}
field_text() { printf '%s%s%s\n' "$2" "$1" "$C_RESET"; }
key_value() {
  local value value_color="$C_BRIGHT_WHITE"
  if [[ "$2" == /* ]]; then value="$2"; else value="$(ui_text "$2")"; fi
  field_label "$1"
  case "$1" in
    运行内存|Memory) value_color="$C_BRIGHT_MAGENTA" ;;
    管理命令|Commands)
      printf '%s%s%s / %s%s%s\n' "$C_BRIGHT_MAGENTA" "$COMMAND_NAME" "$C_BRIGHT_WHITE" \
        "$C_BRIGHT_MAGENTA" "$COMMAND_NAME_UPPER" "$C_RESET"
      return ;;
  esac
  field_text "$value" "$value_color"
}
ip_value() {
  local value
  value="$(ui_text "$2")"
  field_label "$1"
  field_text "$value" "$C_BRIGHT_MAGENTA"
}
endpoint_value() {
  local label="$1" host="$2" port="$3" color="$C_BRIGHT_WHITE" display_host="$2"
  [[ "$host" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ || "$host" =~ ^[0-9A-Fa-f:]+$ ]] && color="$C_BRIGHT_MAGENTA"
  [[ "$host" == *:* && "$host" != \[*\] ]] && display_host="[${host}]"
  field_label "$label"
  printf '%s%s:%s%s\n' "$color" "$display_host" "$port" "$C_RESET"
}
state_value() {
  local color="$C_BRIGHT_YELLOW" value="$2"
  case "$2" in
    *异常*|*错误*|*无效*|不可用*|未运行*|失败*|*Error*|*Invalid*|*Unavailable*|*Failed*|*Not\ running*) color="$C_BRIGHT_RED" ;;
    已启用*|运行中*|已通过*|已配置*|Enabled*|Running*|Passed*|Configured*) color="$C_BRIGHT_GREEN" ;;
    未配置*|未启用*|已停止*|未安装*|需注意*) color="$C_BRIGHT_YELLOW" ;;
  esac
  if [[ "$1" == "节点概览" ]]; then
    color="$C_BRIGHT_MAGENTA"
  fi
  value="$(ui_text "$value")"
  field_label "$1"
  field_text "$value" "$color"
}
link_value() {
  field_label "$1"
  printf '%s%s%s%s\n' "$C_BRIGHT_WHITE" "$C_UNDERLINE" "$2" "$C_RESET"
}
prompt() { printf '%s%s› %s%s' "$C_BOLD" "$C_BRIGHT_MAGENTA" "$(ui_text "$*")" "$C_RESET"; }
read_prompt() {
  local _readline_prompt _readline_color _readline_status=0
  if [[ -t 0 && -t 1 && -t 2 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != dumb ]]; then
    if [[ "${READLINE_READY:-0}" != 1 ]]; then
      set -o emacs
      bind -m emacs-standard '"\C-a": beginning-of-line' '"\C-e": end-of-line' \
        '"\C-w": unix-word-rubout' '"\C-u": unix-line-discard' \
        '"\C-k": kill-line' '"\C-y": yank' '"\C-l": clear-screen'
      READLINE_READY=1
    fi
    _readline_prompt="$(prompt "$1")"
    [[ "$1" != 优选入口* ]] || _readline_prompt+="$C_BRIGHT_MAGENTA"
    # Readline must exclude each ANSI sequence from its cursor-width calculation.
    for _readline_color in "$C_BOLD" "$C_BRIGHT_MAGENTA" "$C_RESET"; do
      [[ -z "$_readline_color" ]] || _readline_prompt="${_readline_prompt//"$_readline_color"/$'\001'"$_readline_color"$'\002'}"
    done
    IFS= read -e -r -p "$_readline_prompt" "$2" || _readline_status=$?
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_RESET"
  else
    prompt "$1"
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_BRIGHT_MAGENTA"
    IFS= read -r "$2" || _readline_status=$?
    [[ "$1" != 优选入口* ]] || printf '%s' "$C_RESET"
  fi
  return "$_readline_status"
}
after_menu_selection() {
  # Redirected input has no terminal echo to end the prompt line.
  [[ -t 0 ]] || printf '\n'
  printf '\n'
  # The next section already has its leading blank line.
  UI_LAST_WAS_LINE=1
  UI_AFTER_INPUT=0
  ui_pause
}

read_choice() {
  read_prompt "$1" REPLY
  REPLY="${REPLY%$'\r'}"
  [[ -n "$REPLY" ]] || REPLY=0
  if [[ "$REPLY" =~ ^[0-9]+$ && "$REPLY" != 0 ]]; then
    after_menu_selection
  fi
}
read_input() {
  read_prompt "$1" "$2" || return $?
  printf -v "$2" '%s' "${!2%$'\r'}"
  [[ "${!2}" != 0 ]] || exit 0
  UI_AFTER_INPUT=1
}
is_confirmed() { [[ "${1:-}" =~ ^[Yy]$ ]]; }

cancel_config_change() {
  [[ -n "${CONFIG_SNAPSHOT:-}" && -d "$CONFIG_SNAPSHOT" ]] && rm -rf "$CONFIG_SNAPSHOT"
  unset CONFIG_SNAPSHOT
  release_config_lock
  yellow "已取消修改 · 配置未变更"
}
cleanup_config_snapshot() {
  local snapshot="${CONFIG_SNAPSHOT:-}"
  [[ -n "$snapshot" && -d "$snapshot" ]] && rm -rf -- "$snapshot"
  return 0
}
trap cleanup_config_snapshot EXIT
menu_item() {
  local number_color="$C_BRIGHT_YELLOW"
  printf '  %s%2s%s  %s' "$number_color" "$1" "$C_RESET" "$C_BRIGHT_WHITE"
  pad_right "$(ui_text "$2")" 28
  printf '%s%s%s%s\n' "$C_RESET" "$C_BRIGHT_CYAN" "${3:+[$3]}" "$C_RESET"
}
menu_hint() {
  printf '  %s•%s %s%s%s\n' "$C_BRIGHT_CYAN" "$C_RESET" "$C_DIM" "$(ui_text "$*")" "$C_RESET"
}
menu_hint_link() {
  printf '  %s•%s %s%s%s %s%s%s%s\n' "$C_BRIGHT_CYAN" "$C_RESET" \
    "$C_DIM" "$1" "$C_RESET" "$C_BRIGHT_WHITE" "$C_UNDERLINE" "$2" "$C_RESET"
}
protocol_label() {
  case "$1" in
    vless) printf 'VLESS' ;;
    vmess) printf 'VMess' ;;
    trojan) printf 'Trojan' ;;
    *) printf '%s' "$1" ;;
  esac
}

node_type_label() {
  case "$1" in
    vless) printf 'VLESS+WS+TLS' ;;
    vmess) printf 'VMess+WS+TLS' ;;
    trojan) printf 'Trojan+WS+TLS' ;;
    *) printf '%s' "$1" ;;
  esac
}
valid_node_tag() {
  local value="$1"
  [[ -n "$value" && $(display_width "$value") -le 48 ]] || return 1
  case "$value" in PROXY|AUTO|DIRECT) return 1 ;; esac
  [[ "$value" != [[:space:]]* && "$value" != *[[:space:]] ]] || return 1
  ! LC_ALL=C grep -q '[[:cntrl:]|]' <<<"$value"
}
json_escape() {
  local value="$1"
  value="${value//\\/\\\\}"
  value="${value//\"/\\\"}"
  printf '%s' "$value"
}
uri_encode() {
  local value="$1" char encoded="" i hex LC_ALL=C
  for ((i=0; i<${#value}; i++)); do
    char="${value:i:1}"
    case "$char" in
      [A-Za-z0-9._~-]) encoded+="$char" ;;
      ' ') encoded+='%20' ;;
      *) printf -v hex '%%%02X' "'$char"; encoded+="$hex" ;;
    esac
  done
  printf '%s' "$encoded"
}
die() { red "$*"; exit 1; }

require_root() {
  local os_id
  [[ ${EUID} -eq 0 ]] || die "请使用 root 用户运行此脚本."
  command -v systemctl >/dev/null 2>&1 || die "当前系统不支持 systemd."
  [[ -r /etc/os-release ]] || die "无法识别系统, 仅支持 Debian/Ubuntu."
  os_id="$(
    # shellcheck disable=SC1091
    source /etc/os-release
    printf '%s' "${ID:-}"
  )"
  [[ "$os_id" == "debian" || "$os_id" == "ubuntu" ]] ||
    die "仅支持 Debian/Ubuntu + systemd."
}

load_env() {
  # Runtime configuration must not override the separately saved UI language.
  if [[ -f "$ENV_FILE" ]]; then
    load_config_file "$ENV_FILE" quiet || return 1
  fi
  UUID="${UUID:-}"
  ARGO_DOMAIN="${ARGO_DOMAIN:-}"
  SERVER="${SERVER:-$DEFAULT_SERVER}"
  SERVER_PORT="${SERVER_PORT:-$DEFAULT_SERVER_PORT}"
  ARGO_TOKEN="${ARGO_TOKEN:-}"
  ORIGIN_PORT="${ORIGIN_PORT:-$DEFAULT_ORIGIN_PORT}"
  WARP_ENABLED="${WARP_ENABLED:-0}"
  WARP_PROXY_PORT="${WARP_PROXY_PORT:-40000}"
  WARP_DOMAINS="${WARP_DOMAINS:-}"
  WARP_GEOSITES="${WARP_GEOSITES:-}"
  STATS_API_PORT="${STATS_API_PORT:-$DEFAULT_STATS_API_PORT}"
  BRUTAL_UP_MBPS="${BRUTAL_UP_MBPS:-$DEFAULT_BRUTAL_UP_MBPS}"
  BRUTAL_DOWN_MBPS="${BRUTAL_DOWN_MBPS:-$DEFAULT_BRUTAL_DOWN_MBPS}"
  MULTIPLEX_ENABLED="${MULTIPLEX_ENABLED:-1}"
  TCP_BRUTAL_ENABLED="${TCP_BRUTAL_ENABLED:-1}"
  OUTBOUND_IP_FAMILY="${OUTBOUND_IP_FAMILY:-auto}"
  CLIENT_FINGERPRINT="${CLIENT_FINGERPRINT:-chrome}"
  WARP_IP_FAMILY="${WARP_IP_FAMILY:-ipv4}"
}

ensure_project_layout() {
  install -d -m 700 "$CONFIG_DIR" "$DATA_DIR" "$RULE_SET_DIR"
  install -d -m 755 "$SUBSCRIPTION_DIR"
}

save_env() {
  local old_umask temp
  old_umask="$(umask)"
  ensure_project_layout
  validate_environment || return 1
  umask 077
  temp="$(mktemp "${ENV_FILE}.tmp.XXXXXX")"
  {
    printf 'UUID=%q\n' "$UUID"
    printf 'ARGO_DOMAIN=%q\n' "$ARGO_DOMAIN"
    printf 'SERVER=%q\n' "$SERVER"
    printf 'SERVER_PORT=%q\n' "$SERVER_PORT"
    printf 'ARGO_TOKEN=%q\n' "$ARGO_TOKEN"
    printf 'ORIGIN_PORT=%q\n' "$ORIGIN_PORT"
    printf 'WARP_ENABLED=%q\n' "$WARP_ENABLED"
    printf 'WARP_PROXY_PORT=%q\n' "$WARP_PROXY_PORT"
    printf 'WARP_DOMAINS=%q\n' "$WARP_DOMAINS"
    printf 'WARP_GEOSITES=%q\n' "$WARP_GEOSITES"
    printf 'STATS_API_PORT=%q\n' "$STATS_API_PORT"
    printf 'BRUTAL_UP_MBPS=%q\n' "$BRUTAL_UP_MBPS"
    printf 'BRUTAL_DOWN_MBPS=%q\n' "$BRUTAL_DOWN_MBPS"
    printf 'MULTIPLEX_ENABLED=%q\n' "$MULTIPLEX_ENABLED"
    printf 'TCP_BRUTAL_ENABLED=%q\n' "$TCP_BRUTAL_ENABLED"
    printf 'OUTBOUND_IP_FAMILY=%q\n' "$OUTBOUND_IP_FAMILY"
    printf 'CLIENT_FINGERPRINT=%q\n' "$CLIENT_FINGERPRINT"
    printf 'WARP_IP_FAMILY=%q\n' "$WARP_IP_FAMILY"
  } >"$temp"
  chmod 600 "$temp"
  mv -f "$temp" "$ENV_FILE"
  umask "$old_umask"
}

valid_uuid() { [[ "${1,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]]; }
valid_path() { [[ "$1" =~ ^/[A-Za-z0-9._~-]+$ ]]; }
normalize_port() {
  local value="$1"
  [[ "$value" =~ ^[0-9]+$ ]] || return 1
  value="${value#"${value%%[!0]*}"}"
  [[ -n "$value" && ${#value} -le 5 ]] && ((10#$value <= 65535)) || return 1
  printf '%s' "$((10#$value))"
}
valid_port() { normalize_port "$1" >/dev/null; }
valid_bandwidth_mbps() { [[ "$1" =~ ^[0-9]{1,6}$ ]] && ((10#$1 >= 1 && 10#$1 <= 100000)); }
valid_argo_token() { [[ "$1" =~ ^[A-Za-z0-9._~+/=-]+$ ]]; }
valid_domain() { [[ "$1" =~ ^([A-Za-z0-9-]+\.)*[A-Za-z0-9-]+$ ]]; }
valid_ipv4() {
  local value="$1" part count=0 old_ifs="$IFS"
  IFS='.'
  for part in $value; do
    [[ "$part" =~ ^[0-9]{1,3}$ ]] && ((10#$part <= 255)) || { IFS="$old_ifs"; return 1; }
    ((count+=1))
  done
  IFS="$old_ifs"
  ((count == 4))
}
valid_ipv6() {
  local value="$1" left right part count=0 compressed=0
  [[ "$value" =~ ^[0-9A-Fa-f:]+$ && "$value" == *:* ]] || return 1
  if [[ "$value" == *::* ]]; then
    compressed=1; left="${value%%::*}"; right="${value#*::}"
    [[ "$right" != *::* && "$right" != :* && "$right" != *: && "$left" != :* && "$left" != *: ]] || return 1
    value="${left}${left:+:}${right}"
  else
    [[ "$value" != :* && "$value" != *: ]] || return 1
  fi
  local IFS=:
  for part in $value; do
    [[ "$part" =~ ^[0-9A-Fa-f]{1,4}$ ]] || return 1
    ((count+=1))
  done
  if ((compressed)); then ((count < 8)); else ((count == 8)); fi
}
valid_endpoint_host() {
  local value="$1"
  if [[ "$value" == *:* ]]; then
    valid_ipv6 "$value"
  elif [[ "$value" =~ ^[0-9]+(\.[0-9]+){3}$ ]]; then
    valid_ipv4 "$value"
  else
    valid_domain "$value"
  fi
}
config_import_key_allowed() {
  case "$1" in
    UUID|ARGO_DOMAIN|SERVER|SERVER_PORT|ARGO_TOKEN|ORIGIN_PORT|WARP_ENABLED|WARP_PROXY_PORT|WARP_DOMAINS|WARP_GEOSITES|STATS_API_PORT|BRUTAL_UP_MBPS|BRUTAL_DOWN_MBPS|MULTIPLEX_ENABLED|TCP_BRUTAL_ENABLED|OUTBOUND_IP_FAMILY|CLIENT_FINGERPRINT|WARP_IP_FAMILY) return 0 ;;
    *) return 1 ;;
  esac
}

load_config_file() {
  local file="$1" line key value line_number=0 seen="|" server_value=""
  [[ -f "$file" && ! -L "$file" && -r "$file" ]] || die "配置文件必须是可读的普通文件, 且不能是符号链接: ${file}"
  (( $(wc -c <"$file") <= 65536 )) || die "配置文件超过 64 KiB, 拒绝导入."
  if IFS= read -r -d '' line <"$file"; then die "配置文件含 NUL 字节."; fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    ((line_number+=1))
    line="${line%$'\r'}"
    ((line_number == 1)) && line="${line#$'\xef\xbb\xbf'}"
    [[ "$line" =~ ^[[:space:]]*$ || "$line" =~ ^[[:space:]]*# ]] && continue
    [[ "$line" =~ ^[[:space:]]*([A-Z][A-Z0-9_]*)[[:space:]]*=[[:space:]]*(.*)[[:space:]]*$ ]] ||
      die "配置文件第 ${line_number} 行格式无效, 仅支持 KEY=value."
    key="${BASH_REMATCH[1]}"; value="${BASH_REMATCH[2]}"
    value="${value%"${value##*[![:space:]]}"}"
    config_import_key_allowed "$key" || die "配置文件第 ${line_number} 行包含未知字段: ${key}"
    [[ "$seen" != *"|${key}|"* ]] || die "配置文件第 ${line_number} 行重复定义 ${key}."
    seen+="${key}|"
    if [[ "$value" == \'*\' && ${#value} -ge 2 ]]; then
      value="${value:1:${#value}-2}"
      [[ "$value" != *\'* ]] || die "配置文件第 ${line_number} 行的单引号值无效."
    elif [[ "$value" == \"*\" && ${#value} -ge 2 ]]; then
      value="${value:1:${#value}-2}"
      [[ "$value" != *\"* ]] || die "配置文件第 ${line_number} 行的双引号值无效."
    elif [[ "$value" =~ [[:space:]\#] ]]; then
      die "配置文件第 ${line_number} 行的未引用值不能包含空格或 #."
    else
      # Decode the list separators and category markers escaped by save_env's printf %q.
      case "$key" in
        WARP_DOMAINS|WARP_GEOSITES) value="${value//\\,/,}"; value="${value//\\!/!}" ;;
      esac
    fi
    if [[ "$key" == "SERVER" ]]; then
      server_value="$value"
    else
      printf -v "$key" '%s' "$value"
    fi
  done <"$file"
  if [[ "$seen" == *'|SERVER|'* ]]; then
    if [[ "$seen" == *'|SERVER_PORT|'* ]]; then
      valid_endpoint_host "$server_value" || die "配置文件中的 SERVER 无效."
      SERVER="$server_value"
    else
      parse_endpoint "$server_value"
    fi
  fi
  [[ "${2:-}" == quiet ]] || green "已读取配置文件: ${file}"
}



tcp_brutal_system_name() { uname -s; }
tcp_brutal_kernel_release() { uname -r; }
tcp_brutal_modules_directory_exists() { [[ -d "/lib/modules/$1" ]]; }
tcp_brutal_headers_directory_exists() { [[ -d "/lib/modules/$1/build" ]]; }
tcp_brutal_apt_available() {
  command -v apt-get >/dev/null 2>&1 && command -v apt-cache >/dev/null 2>&1
}
tcp_brutal_package_installable() {
  local package="$1" candidate
  if command -v dpkg-query >/dev/null 2>&1 &&
    dpkg-query -W -f='${Status}' "$package" 2>/dev/null | grep -q '^install ok installed$'; then
    return 0
  fi
  candidate="$(LC_ALL=C apt-cache policy "$package" 2>/dev/null |
    awk '$1 == "Candidate:" {print $2; exit}')"
  [[ -n "$candidate" && "$candidate" != "(none)" ]]
}
tcp_brutal_dkms_available() {
  command -v dkms >/dev/null 2>&1 || tcp_brutal_package_installable dkms
}

tcp_brutal_debian_system() {
  local os_id=""
  [[ -r /etc/os-release ]] || return 1
  os_id="$(
    # shellcheck disable=SC1091
    source /etc/os-release
    printf '%s' "${ID:-}"
  )"
  [[ "$os_id" == "debian" ]]
}

tcp_brutal_debian_meta_packages() {
  local arch
  arch="$(dpkg --print-architecture 2>/dev/null || true)"
  case "$arch" in
    amd64|arm64) printf 'linux-image-%s linux-headers-%s' "$arch" "$arch" ;;
    *) return 1 ;;
  esac
}

tcp_brutal_container_detected() {
  if command -v systemd-detect-virt >/dev/null 2>&1 &&
    systemd-detect-virt --container >/dev/null 2>&1; then
    return 0
  fi
  [[ -e /proc/vz ]] && return 0
  grep -qaE '(docker|lxc|containerd|kubepods|openvz)' /proc/1/cgroup 2>/dev/null
}

tcp_brutal_kernel_modules_enabled() {
  local release="$1" config_file
  for config_file in "/boot/config-${release}" /proc/config.gz; do
    [[ -r "$config_file" ]] || continue
    if [[ "$config_file" == *.gz ]]; then
      command -v zgrep >/dev/null 2>&1 || continue
      zgrep -q '^# CONFIG_MODULES is not set' "$config_file" && return 1
      zgrep -q '^CONFIG_MODULES=y' "$config_file" && return 0
    else
      grep -q '^# CONFIG_MODULES is not set' "$config_file" && return 1
      grep -q '^CONFIG_MODULES=y' "$config_file" && return 0
    fi
  done
  return 0
}

tcp_brutal_kernel_at_least() {
  local release="${1%%-*}" required_major="$2" required_minor="$3"
  local major minor _
  IFS='.' read -r major minor _ <<<"$release"
  [[ "$major" =~ ^[0-9]+$ && "$minor" =~ ^[0-9]+$ ]] || return 1
  ((10#$major > required_major || (10#$major == required_major && 10#$minor >= required_minor)))
}

tcp_brutal_preflight() {
  local system release headers_package
  TCP_BRUTAL_SUPPORT_ERROR=""
  TCP_BRUTAL_SUPPORT_WARNING=""
  TCP_BRUTAL_HEADERS_STATE=""
  TCP_BRUTAL_HEADERS_PACKAGE=""
  TCP_BRUTAL_REMEDIATION=""
  system="$(tcp_brutal_system_name 2>/dev/null || true)"
  release="$(tcp_brutal_kernel_release 2>/dev/null || true)"
  TCP_BRUTAL_CHECKED_KERNEL="$release"
  if [[ "$system" != "Linux" ]]; then
    TCP_BRUTAL_SUPPORT_ERROR="TCP Brutal 仅支持 Linux."
    return 1
  fi
  if [[ -z "$release" || "${release,,}" == *microsoft* ]]; then
    TCP_BRUTAL_SUPPORT_ERROR="当前内核不支持加载 TCP Brutal 模块."
    return 1
  fi
  if ! tcp_brutal_kernel_at_least "$release" 4 9; then
    TCP_BRUTAL_SUPPORT_ERROR="当前内核 ${release} 低于官方最低要求 4.9."
    return 1
  fi
  if tcp_brutal_container_detected; then
    TCP_BRUTAL_SUPPORT_ERROR="当前环境是容器, 不能安全安装宿主机内核模块."
    return 1
  fi
  if ! tcp_brutal_modules_directory_exists "$release"; then
    TCP_BRUTAL_SUPPORT_ERROR="当前内核缺少 /lib/modules/${release}, 无法构建 DKMS 模块."
    return 1
  fi
  if ! tcp_brutal_kernel_modules_enabled "$release"; then
    TCP_BRUTAL_SUPPORT_ERROR="当前内核未启用可加载模块(CONFIG_MODULES)."
    return 1
  fi
  if ! tcp_brutal_apt_available; then
    TCP_BRUTAL_SUPPORT_ERROR="Argo-Singbox 仅支持通过 Debian/Ubuntu APT 安装 TCP Brutal 官方依赖."
    return 1
  fi
  if ! tcp_brutal_dkms_available; then
    TCP_BRUTAL_SUPPORT_ERROR="APT 中没有可安装的 dkms, 无法使用 TCP Brutal 官方 DKMS 安装器."
    return 1
  fi
  if tcp_brutal_headers_directory_exists "$release"; then
    TCP_BRUTAL_HEADERS_STATE="已安装"
  else
    headers_package="linux-headers-${release}"
    TCP_BRUTAL_HEADERS_PACKAGE="$headers_package"
    if ! tcp_brutal_package_installable "$headers_package"; then
      TCP_BRUTAL_SUPPORT_ERROR="当前运行内核 ${release} 缺少匹配头文件, 且 APT 中没有可安装的 ${headers_package}; 不能使用其他版本头文件替代."
      if tcp_brutal_debian_system && tcp_brutal_debian_meta_packages >/dev/null; then
        TCP_BRUTAL_REMEDIATION="debian-kernel-upgrade"
      fi
      return 1
    fi
    TCP_BRUTAL_HEADERS_STATE="可安装 · ${headers_package}"
  fi
  if ! tcp_brutal_kernel_at_least "$release" 4 13; then
    TCP_BRUTAL_SUPPORT_WARNING="内核低于 4.13, 安装后还需按官方说明为公网接口启用 fq pacing; 低于 5.8 时仅支持 IPv4."
  elif ! tcp_brutal_kernel_at_least "$release" 5 8; then
    TCP_BRUTAL_SUPPORT_WARNING="内核低于 5.8, TCP Brutal 仅支持 IPv4."
  fi
  return 0
}

guide_tcp_brutal_debian_kernel() {
  local apt_refreshed="${1:-0}" answer meta_packages_text
  local -a meta_packages
  meta_packages_text="$(tcp_brutal_debian_meta_packages)" ||
    die "当前 Debian 架构没有受支持的内核元包升级引导."
  read -r -a meta_packages <<<"$meta_packages_text"
  section "内核升级引导"
  menu_hint "将安装 Debian 发行版新内核及其匹配头文件."
  key_value "内核软件包" "$meta_packages_text"
  menu_hint "当前内核不会立即切换, 现有服务会继续运行."
  menu_hint "本次不会继续安装 TCP Brutal."
  menu_hint "必须重启进入新内核, 再运行 ${COMMAND_NAME} -c."
  menu_hint "内核安装需要额外磁盘空间, 请确保 /boot 与根分区空间充足."
  read_input "同意安装 Debian 新内核与匹配头文件? [y/N]: " answer
  [[ "$answer" =~ ^[Yy]$ ]] || { yellow "已取消内核升级 · 未安装新内核"; return 0; }

  if [[ "$apt_refreshed" != "1" ]]; then
    info "正在刷新 APT 软件包索引..."
    apt-get update || die "APT 软件包索引更新失败, 未安装新内核."
  fi
  info "正在安装 Debian 新内核与匹配头文件..."
  DEBIAN_FRONTEND=noninteractive apt-get install -y "${meta_packages[@]}" ||
    die "Debian 新内核或匹配头文件安装失败."
  green "Debian 新内核与匹配头文件已安装."
  section "重启确认"
  menu_hint "重启会立即中断 SSH 和当前业务连接, 请先保存其他任务."
  menu_hint "重启后系统才会使用新内核."
  menu_hint "连接恢复后, 请重新运行 ${COMMAND_NAME} -c 安装 TCP Brutal."
  read_input "立即重启服务器? [y/N]: " answer
  if [[ "$answer" =~ ^[Yy]$ ]]; then
    info "正在重启服务器, SSH 连接即将断开..."
    sync
    systemctl reboot || die "服务器重启请求失败, 请手动执行 reboot."
    return 0
  fi
  yellow "新内核尚未启用; 请稍后重启, 再安装 TCP Brutal."
}

detect_tcp_brutal() {
  IS_BRUTAL=false
  if command -v lsmod >/dev/null 2>&1 && lsmod 2>/dev/null | awk '$1 == "brutal" { found=1 } END { exit !found }'; then
    IS_BRUTAL=true
    return 0
  fi
  if command -v lsmod >/dev/null 2>&1 && command -v modprobe >/dev/null 2>&1 &&
    modprobe brutal >/dev/null 2>&1 &&
    lsmod 2>/dev/null | awk '$1 == "brutal" { found=1 } END { exit !found }'; then
    IS_BRUTAL=true
  fi
}

tcp_brutal_status() {
  detect_tcp_brutal
  if [[ "$TCP_BRUTAL_ENABLED" != "1" ]]; then
    ui_printf '未启用 · 模块%s' "$([[ "$IS_BRUTAL" == "true" ]] && ui_printf '已加载' || ui_printf '未加载')"
  elif [[ "$MULTIPLEX_ENABLED" != "1" ]]; then
    ui_printf '未启用 · h2mux 未启用'
  elif [[ "$IS_BRUTAL" == "true" ]]; then
    ui_printf '已启用 · %s/%s Mbps' "$BRUTAL_UP_MBPS" "$BRUTAL_DOWN_MBPS"
  else
    ui_printf '不可用 · 缺少 brutal 内核模块'
  fi
}

multiplex_status() {
  if [[ "$MULTIPLEX_ENABLED" == "1" ]]; then
    ui_printf '已启用 · %s streams · padding' "$MULTIPLEX_MAX_STREAMS"
  else
    ui_printf '未启用'
  fi
}

tcp_brutal_config_value() {
  if [[ "$TCP_BRUTAL_ENABLED" == "1" && "$MULTIPLEX_ENABLED" == "1" && "$IS_BRUTAL" == "true" ]]; then
    printf true
  else
    printf false
  fi
}

validate_environment() {
  valid_uuid "$UUID" || die "UUID 格式不正确."
  valid_argo_token "$ARGO_TOKEN" || die "Argo Token 格式不正确."
  valid_domain "$ARGO_DOMAIN" || die "Argo 域名格式不正确."
  valid_endpoint_host "$SERVER" || die "优选入口格式不正确."
  valid_port "$SERVER_PORT" || die "优选入口端口无效."
  valid_port "$ORIGIN_PORT" || die "Argo 回源端口无效."
  valid_port "$STATS_API_PORT" || die "流量统计 API 端口无效."
  valid_bandwidth_mbps "$BRUTAL_UP_MBPS" || die "TCP Brutal 上传带宽无效."
  valid_bandwidth_mbps "$BRUTAL_DOWN_MBPS" || die "TCP Brutal 下载带宽无效."
  [[ "$MULTIPLEX_ENABLED" =~ ^[01]$ ]] || die "Multiplex 启停配置无效."
  BRUTAL_UP_MBPS="$((10#$BRUTAL_UP_MBPS))"
  BRUTAL_DOWN_MBPS="$((10#$BRUTAL_DOWN_MBPS))"
  [[ "$TCP_BRUTAL_ENABLED" =~ ^[01]$ ]] || die "TCP Brutal 启停配置无效."
  [[ "$CLIENT_FINGERPRINT" =~ ^(chrome|firefox)$ ]] || die "客户端指纹无效."
  [[ "$WARP_IP_FAMILY" =~ ^(ipv4|ipv6)$ ]] || die "WARP 出口选项无效."
  [[ "$WARP_ENABLED" =~ ^[01]$ ]] || die "WARP 启停配置无效."
  [[ "$OUTBOUND_IP_FAMILY" =~ ^(auto|ipv4|ipv6)$ ]] || die "节点落地 IP 配置无效."
  local port_key
  for port_key in SERVER_PORT ORIGIN_PORT STATS_API_PORT WARP_PROXY_PORT; do
    local normalized_port
    normalized_port="$(normalize_port "${!port_key}")" || die "端口无效."
    printf -v "$port_key" '%s' "$normalized_port"
  done
  WARP_DOMAINS="$(normalize_warp_domains "$WARP_DOMAINS")" || return 1
  WARP_GEOSITES="$(normalize_warp_geosites "$WARP_GEOSITES")" || return 1
  ((10#$STATS_API_PORT != 10#$ORIGIN_PORT)) || die "流量统计 API 端口不能与 Argo 回源端口相同."
  if [[ "$WARP_ENABLED" == "1" ]]; then
    valid_port "$WARP_PROXY_PORT" || die "WARP 本地代理端口无效."
    ((10#$WARP_PROXY_PORT != 10#$STATS_API_PORT)) || die "WARP 代理端口不能与流量统计 API 端口相同."
    ((10#$WARP_PROXY_PORT != 10#$ORIGIN_PORT)) || die "WARP 代理端口不能与 Argo 回源端口相同."
    if [[ -s "$NODES_CONFIG" ]] &&
      awk -F'|' -v port="$WARP_PROXY_PORT" '$4 == port {found=1} END {exit !found}' "$NODES_CONFIG"; then
      die "WARP 代理端口不能与节点监听端口相同: ${WARP_PROXY_PORT}"
    fi
    validate_shared_warp_port || return 1
  fi
}

normalize_warp_domains() {
  local input="$1" item host output="" seen=","
  local -a items
  IFS=',' read -ra items <<<"$input"
  for item in "${items[@]}"; do
    item="${item//[[:space:]]/}"
    [[ -n "$item" ]] || continue
    host="${item#*://}"; host="${host%%/*}"; host="${host%%:*}"
    host="${host#.}"
    [[ "$host" =~ ^([A-Za-z0-9-]+\.)*[A-Za-z0-9-]+$ ]] ||
      die "WARP 目标网址无效: ${item}"
    host="${host,,}"
    [[ "$seen" == *",${host},"* ]] && continue
    output+="${output:+,}${host}"
    seen+="${host},"
  done
  printf '%s\n' "$output"
}

normalize_warp_geosites() {
  local input="$1" item category output="" seen=","
  local -a items
  IFS=',' read -ra items <<<"$input"
  for item in "${items[@]}"; do
    item="${item//[[:space:]]/}"
    [[ -n "$item" ]] || continue
    category="${item,,}"
    category="${category#geosite:}"
    category="${category#geosite-}"
    [[ "$category" =~ ^[a-z0-9][a-z0-9_!@.-]*$ ]] ||
      die "WARP geosite 分类无效: ${item}"
    [[ "$seen" == *",${category},"* ]] && continue
    output+="${output:+,}${category}"
    seen+="${category},"
  done
  printf '%s\n' "$output"
}

# Short readers discard the remaining fields. Keep empty trailing columns.
read_node() {
  IFS='|' read -r "$@" _ || [[ -n "${!1}" ]]
}

normalize_node_warp_rule() {
  local family="${1,,}" domains="$2" geosites
  [[ "$family" == ipv4 || "$family" == ipv6 ]] || die "WARP 出口选项无效."
  [[ ",${domains,,}," != *,none,* && ",${3,,}," != *,none,* ]] || die "WARP 域名或分类无效."
  geosites="$(normalize_warp_geosites "$3")" || return 1
  if [[ "${domains,,}" == all && -z "$geosites" ]]; then
    printf 'custom|all||warp:%s\n' "$family"
    return 0
  fi
  domains="$(normalize_warp_domains "$domains")" || return 1
  [[ ",$domains," != *,all,* && ",$geosites," != *,all,* ]] ||
    die "all 必须单独填写在域名规则中."
  printf 'custom|%s|%s|warp:%s\n' "$domains" "$geosites" "$family"
}

warp_geosite_categories() {
  local tag mode sites categories="" global_sites="${WARP_GEOSITES:-}"
  [[ "$WARP_ENABLED" == 1 && -s "$NODES_CONFIG" ]] || return 0
  while read_node tag _ _ _ _ mode _ sites _; do
    case "$mode" in
      global) categories+=",$global_sites"; global_sites="" ;;
      custom) categories+=",$sites" ;;
    esac
  done <"$NODES_CONFIG"
  normalize_warp_geosites "$categories"
}


warp_domains_json() {
  local domain first=1 old_ifs="$IFS"
  IFS=','
  for domain in $1; do
    ((first)) || printf ','
    first=0
    printf '"%s"' "$domain"
  done
  IFS="$old_ifs"
}

warp_geosite_tags_json() {
  local category first=1 old_ifs="$IFS"
  IFS=','
  for category in $1; do
    [[ -n "$category" ]] || continue
    ((first)) || printf ','
    first=0
    printf '"geosite-%s"' "$category"
  done
  IFS="$old_ifs"
}

# Authenticated proxy URLs only; values are validated before serialization.
parse_node_proxy() {
  local value="$1" type=socks host port username password extra authority credentials
  if [[ "$value" == *://* ]]; then
    case "$value" in
      socks5://*) type=socks; authority="${value#socks5://}" ;;
      http://*) type=http; authority="${value#http://}" ;;
      *) return 1 ;;
    esac
    authority="${authority%/}"
    [[ "$authority" == *@* && "$authority" != *[/$'\n'$'\r''|']* ]] || return 1
    credentials="${authority%@*}"; authority="${authority##*@}"
    [[ "$credentials" == *:* ]] || return 1
    username="${credentials%%:*}"; password="${credentials#*:}"
    if [[ "$authority" == \[* ]]; then
      [[ "$authority" =~ ^\[([0-9A-Fa-f:]+)\]:([0-9]+)$ ]] || return 1
      host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
    else
      [[ "$authority" == *:* ]] || return 1
      host="${authority%:*}"; port="${authority##*:}"
    fi
  else
    return 1
  fi
  valid_endpoint_host "$host" && valid_port "$port" || return 1
  [[ "$username" =~ ^[A-Za-z0-9._~-]+$ && "$password" =~ ^[A-Za-z0-9._~-]+$ ]] || return 1
  printf '%s|%s|%s|%s|%s\n' "$type" "$host" "$((10#$port))" "$username" "$password"
}
valid_node_proxy() { parse_node_proxy "$1" >/dev/null; }
node_outbound_value() {
  local values type host port username password
  if [[ -z "$1" ]] || is_direct_outbound "$1"; then
    case "$(direct_strategy "$1")" in
      ipv4_only|prefer_ipv4) host="${PUBLIC_IPV4:-${PUBLIC_IPV6:-}}" ;;
      ipv6_only|prefer_ipv6) host="${PUBLIC_IPV6:-${PUBLIC_IPV4:-}}" ;;
    esac
    [[ -n "$1" && "$1" != direct ]] || host="${2:-$host}"
    printf 'Direct · %s' "${host:-$(ui_text 未知)}"
    return
  fi
  values="$(parse_node_proxy "$1")" || return 1
  IFS='|' read -r type host port username password <<<"$values"
  [[ "$type" == socks ]] && type=SOCKS5 || type=HTTP
  [[ "$host" != *:* ]] || host="[$host]"
  printf '%s · %s' "$type" "$host"
  [[ "$type" != HTTP ]] || printf ' (TCP only)'
}

ensure_nodes_config() {
  [[ -f "$NODES_CONFIG" ]] && return
  local origin
  origin="$(normalize_port "$ORIGIN_PORT")" || die "Argo 回源端口无效."
  ((origin <= 65532)) || die "端口过大, 无法为全部节点顺延监听端口."
  cat >"$NODES_CONFIG" <<EOF
AGS-Vl|vless|/ags-vl|$((origin + 1))||global|||
AGS-Vm|vmess|/ags-vm|$((origin + 2))||global|||
AGS-Tr|trojan|/ags-tr|$((origin + 3))||global|||
EOF
  chmod 600 "$NODES_CONFIG"
}

next_node_port() {
  local highest="$ORIGIN_PORT" port candidate
  while IFS='|' read -r _ _ _ port _; do
    valid_port "$port" && ((10#$port > 10#$highest)) && highest="$port"
  done <"$NODES_CONFIG"
  candidate="$((10#$highest + 1))"
  while ((candidate <= 65535)); do
    if ((candidate != 10#$STATS_API_PORT && candidate != 10#$ORIGIN_PORT)) &&
      { [[ "$WARP_ENABLED" != "1" ]] || ((candidate != 10#$WARP_PROXY_PORT)); }; then
      printf '%s\n' "$candidate"
      return 0
    fi
    ((candidate+=1))
  done
  die "没有可用的后续节点端口."
}

validate_nodes_config() {
  local tag protocol path port socks seen_tags="|" seen_paths="|" seen_ports="|" canonical="" original_port changed=0 temp line
  local row=0 mode domains sites family fields normalized
  [[ -f "$NODES_CONFIG" && ! -L "$NODES_CONFIG" && -s "$NODES_CONFIG" ]] || die "节点配置为空: ${NODES_CONFIG}"
  if IFS= read -r -d '' line <"$NODES_CONFIG"; then die "nodes.conf · 节点配置含控制字符."; fi
  while IFS= read -r line || { [[ -n "$line" ]] && changed=1; }; do
    ((row+=1))
    fields="${line//[!|]/}"
    [[ ${#fields} == 8 ]] || die "nodes.conf:$row · 节点配置需要九个字段."
    [[ "$line" != *[[:cntrl:]]* ]] || die "nodes.conf:$row · 节点配置含控制字符."
    read_node tag protocol path port socks mode domains sites family <<<"$line"
    case "$mode" in
      global|off) [[ -z "$family$domains$sites" ]] || die "nodes.conf:$row · WARP 末三项必须留空." ;;
      custom)
        [[ "$family" == warp:ipv4 || "$family" == warp:ipv6 ]] ||
          die "nodes.conf:$row · WARP 出口选项无效."
        normalized="$(normalize_node_warp_rule "${family#warp:}" "$domains" "$sites")" &&
          [[ "$normalized" == "$mode|$domains|$sites|$family" ]] ||
          die "nodes.conf:$row · WARP 域名或分类无效."
        ;;
      *) die "nodes.conf:$row · WARP 模式无效." ;;
    esac
    valid_node_tag "$tag" || die "nodes.conf:$row · 节点标签无效: ${tag}"
    case "$protocol" in
      vless|vmess|trojan) ;;
      *) die "nodes.conf:$row · 不支持的节点协议: ${protocol}" ;;
    esac
    valid_path "$path" || die "nodes.conf:$row · 传输路径格式错误: ${path}"
    original_port="$port"
    port="$(normalize_port "$port")" || die "nodes.conf:$row · 节点端口错误: ${original_port}"
    [[ "$port" == "$original_port" ]] || changed=1
    ((10#$port != 10#$ORIGIN_PORT)) || die "nodes.conf:$row · 节点端口与 Argo 回源端口冲突: ${port}"
    ((10#$port != 10#$STATS_API_PORT)) || die "nodes.conf:$row · 节点端口与流量统计 API 端口冲突: ${port}"
    { [[ "$WARP_ENABLED" != "1" ]] || ((10#$port != 10#$WARP_PROXY_PORT)); } ||
      die "nodes.conf:$row · 节点端口与 WARP 代理端口冲突: ${port}"
    [[ "$seen_tags" != *"|${tag}|"* && "$seen_paths" != *"|${path}|"* &&
      "$seen_ports" != *"|${port}|"* ]] || die "nodes.conf:$row · 节点标签, 路径或端口重复."
    seen_tags+="${tag}|"; seen_paths+="${path}|"; seen_ports+="${port}|"
    is_direct_outbound "$socks" || valid_node_proxy "$socks" || die "nodes.conf:$row · 节点代理格式无效."
    canonical+="${tag}|${protocol}|${path}|${port}|${socks}|${mode}|${domains}|${sites}|${family}"$'\n'
  done <"$NODES_CONFIG"
  if ((changed)); then
    temp="$(mktemp "${NODES_CONFIG}.XXXXXX")"
    printf '%s' "$canonical" >"$temp"
    chmod 600 "$temp"
    mv -f "$temp" "$NODES_CONFIG"
  fi
}

detect_arch() {
  case "$(uname -m)" in
    x86_64|amd64) ARCH="amd64" ;;
    aarch64|arm64) ARCH="arm64" ;;
    *) die "仅支持 amd64 和 arm64 架构." ;;
  esac
}

try_download() {
  local url="$1" output="$2"
  local candidate
  for candidate in "$url" \
    "https://ghproxy.lvedong.eu.org/${url}" \
    "https://accel.cloudflare.nyc.mn/${url}"; do
    if curl -fsSL --retry 3 --retry-all-errors --connect-timeout 10 --max-time 180 \
      "$candidate" -o "${output}.part"; then
      if [[ -s "${output}.part" ]]; then
        mv -f "${output}.part" "$output"
        return 0
      fi
    fi
    rm -f "${output}.part"
  done
  return 1
}

download() {
  local url="$1" output="$2"
  try_download "$url" "$output" ||
    die "下载失败(已尝试直连和 GitHub 反代): ${url}"
}

ensure_warp_geosite_files() {
  local category target url stage categories old_ifs="$IFS"
  if (($#)); then categories="$1"; else categories="$(warp_geosite_categories)" || return 1; fi
  [[ -n "$categories" ]] || return 0
  install -d -m 700 "$RULE_SET_DIR"
  IFS=','
  for category in $categories; do
    target="${RULE_SET_DIR}/geosite-${category}.srs"
    [[ -s "$target" ]] && continue
    stage="$(mktemp "${RULE_SET_DIR}/.geosite-${category}.XXXXXX")"
    url="https://raw.githubusercontent.com/SagerNet/sing-geosite/rule-set/geosite-${category}.srs"
    if ! try_download "$url" "$stage"; then
      rm -f "$stage"
      IFS="$old_ifs"
      die "无法获取 geosite-${category} 规则集, 旧配置未改动."
    fi
    install -m 600 "$stage" "$target"
    rm -f "$stage"
  done
  IFS="$old_ifs"
}

fetch_latest_installer() {
  local target="$1" checksum expected attempt
  checksum="$(mktemp)"
  for attempt in {1..3}; do
    download "${PROJECT_RELEASE_URL}/${CHECKSUM_NAME}" "$checksum"
    download "${PROJECT_RELEASE_URL}/${SCRIPT_NAME}" "$target"
    expected="$(awk -v script="$SCRIPT_NAME" '$2 == script || $2 == "*" script {print $1; exit}' "$checksum")"
    if [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] &&
      printf '%s  %s\n' "$expected" "$target" | sha256sum -c - >/dev/null; then
      rm -f "$checksum"
      bash -n "$target" || die "最新安装脚本 Bash 语法检查失败."
      chmod 755 "$target"
      return 0
    fi
    yellow "安装脚本与校验值暂不一致, 正在重新获取(${attempt}/3)."
  done
  rm -f "$checksum"
  die "最新安装脚本 SHA256 校验失败."
}

install_dependencies() {
  command -v apt-get >/dev/null 2>&1 || die "轻量版仅支持使用 apt 的 Debian/Ubuntu."
  apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates nginx openssl tar unzip qrencode jq sqlite3 util-linux iproute2
}

confirm_warp_install() {
  local answer
  command -v warp-cli >/dev/null 2>&1 && return 0
  read_input "确认安装 Cloudflare WARP 客户端? [y/N]: " answer || return 1
  is_confirmed "$answer" || die "已取消安装 Cloudflare WARP 客户端."
}

install_cloudflare_warp() {
  local mode="${1:-prompt}" codename key_file fingerprint
  command -v warp-cli >/dev/null 2>&1 && return
  [[ "$mode" == auto ]] || confirm_warp_install || return 1
  command -v apt-get >/dev/null 2>&1 ||
    die "无法自动安装: 当前系统没有 apt-get."
  detect_arch
  codename="$(
    # shellcheck disable=SC1091
    source /etc/os-release
    printf '%s' "${VERSION_CODENAME:-${UBUNTU_CODENAME:-}}"
  )"
  [[ "$codename" =~ ^[a-z0-9][a-z0-9-]*$ ]] ||
    die "无法识别 Debian/Ubuntu 发行版代号, 不能安全配置 Cloudflare 软件源."

  info "正在配置 Cloudflare 官方 APT 软件源并安装 cloudflare-warp..."
  DEBIAN_FRONTEND=noninteractive apt-get update
  DEBIAN_FRONTEND=noninteractive apt-get install -y curl ca-certificates gnupg
  key_file="$(mktemp)"
  if ! curl -fL --retry 3 --retry-all-errors --connect-timeout 10 --max-time 60 \
    https://pkg.cloudflareclient.com/pubkey.gpg -o "$key_file"; then
    rm -f "$key_file"
    die "Cloudflare 软件源签名密钥下载失败."
  fi
  fingerprint="$(gpg --show-keys --with-colons "$key_file" 2>/dev/null |
    awk -F: '$1 == "fpr" {print $10; exit}')"
  if [[ "$fingerprint" != "C068A2B5771775193CBE1F2F6E2DD2174FA1C3BA" ]]; then
    rm -f "$key_file"
    die "Cloudflare 软件源签名密钥指纹校验失败."
  fi
  gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg \
    "$key_file"
  rm -f "$key_file"
  # APT verifies repository signatures as _apt, even when the installer runs as root.
  chmod 644 /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg ||
    die "无法写入 Cloudflare 软件源签名密钥权限."
  printf 'deb [arch=%s signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ %s main\n' \
    "$ARCH" "$codename" >/etc/apt/sources.list.d/cloudflare-client.list
  chmod 644 /etc/apt/sources.list.d/cloudflare-client.list ||
    die "无法写入 Cloudflare 软件源配置权限."
  apt-get update ||
    die "Cloudflare 软件源不可用; 请检查系统版本和网络后重试."
  DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends cloudflare-warp ||
    die "cloudflare-warp 安装失败; 当前发行版可能不受 Cloudflare 支持."
  command -v warp-cli >/dev/null 2>&1 ||
    die "cloudflare-warp 已安装, 但找不到 warp-cli."
  green "Cloudflare WARP 客户端安装完成."
}

# Read the sibling's generated WARP fields without evaluating shell code.
peer_warp_port() {
  local key value enabled=0 port=""
  [[ -r "$PEER_ENV_FILE" ]] || return 0
  while IFS='=' read -r key value; do
    case "$key" in
      WARP_ENABLED) enabled="${value//[\'\"]/}" ;;
      WARP_PROXY_PORT) port="${value//[\'\"]/}" ;;
    esac
  done <"$PEER_ENV_FILE"
  if [[ "$enabled" == 1 ]] && valid_port "$port"; then
    printf '%s\n' "$((10#$port))"
  fi
}

validate_shared_warp_port() {
  local peer_port
  [[ "$WARP_ENABLED" == 1 ]] || return 0
  peer_port="$(peer_warp_port)" || return 1
  if [[ -n "$peer_port" && "$((10#$WARP_PROXY_PORT))" != "$peer_port" ]]; then
    die "另一项目正在使用 WARP SOCKS5 端口 ${peer_port}. 请使用该共享端口."
  fi
}

check_warp_proxy_port() {
  local port="$((10#$WARP_PROXY_PORT))" mode="${1:-available}" listeners warp_pid
  if ! listeners="$(ss -lntpH "sport = :${port}" 2>/dev/null)"; then
    [[ "$mode" == ready ]] || red "无法检查监听端口 ${port}."
    return 1
  fi
  if [[ -z "$listeners" ]]; then
    [[ "$mode" == available ]]
    return
  fi
  warp_pid="$(systemctl show warp-svc -p MainPID --value 2>/dev/null || true)"
  if [[ "$warp_pid" =~ ^[1-9][0-9]*$ ]] && awk -v pid="pid=${warp_pid}," -v endpoint="127.0.0.1:$port" -v mode="$mode" '
    {
      if ($4 == endpoint) loopback = 1
      if (!gsub(pid, "") || /pid=[0-9]+,/) foreign = 1
    }
    END {exit (foreign || (mode == "ready" && !loopback))}
  ' <<<"$listeners"; then
    return 0
  fi
  [[ "$mode" == ready ]] || red "配置所需的本地端口已被占用: ${port}"
  return 1
}

warp_proxy_listening() {
  systemctl is-active --quiet warp-svc 2>/dev/null && check_warp_proxy_port ready
}

configure_warp_proxy() {
  local mode="${1:-prompt}" attempt
  [[ "$WARP_ENABLED" == "1" ]] || return 0
  validate_shared_warp_port || return 1
  warp_proxy_listening && return 0
  check_warp_proxy_port || return 1
  install_cloudflare_warp "$mode"
  systemctl enable --now warp-svc >/dev/null 2>&1 || die "无法启动 warp-svc."
  # The service can be active before warp-cli can connect to its control socket.
  for attempt in {1..20}; do
    warp-cli --accept-tos status >/dev/null 2>&1 && break
    ((attempt < 20)) || die "warp-svc 尚未就绪, 无法连接 WARP 本地控制接口."
    sleep .5
  done
  ensure_warp_registration
  warp-cli --accept-tos mode proxy >/dev/null &&
    warp-cli --accept-tos proxy port "$WARP_PROXY_PORT" >/dev/null &&
    warp-cli --accept-tos connect >/dev/null ||
    die "无法把 WARP 客户端切换到本地代理模式."
  for attempt in {1..20}; do
    warp_proxy_listening && return 0
    sleep 0.5
  done
  die "WARP SOCKS5 未就绪."
}

ensure_warp_registration() {
  local output answer
  warp-cli --accept-tos registration show >/dev/null 2>&1 && return
  output="$(mktemp)"
  if warp-cli --accept-tos registration new >"$output" 2>&1; then
    rm -f "$output"
    return
  fi
  if grep -qi "Old registration is still around" "$output"; then
    cat "$output" >&2
    rm -f "$output"
    read_input "确认删除并重新注册旧 WARP 注册? [y/N]: " answer
    is_confirmed "$answer" ||
      die "未清理旧 WARP 注册, 已取消启用."
    warp-cli --accept-tos registration delete >/dev/null 2>&1 ||
      die "旧 WARP 注册删除失败."
    warp-cli --accept-tos registration new >/dev/null ||
      die "WARP 客户端重新注册失败."
    return
  fi
  cat "$output" >&2
  rm -f "$output"
  die "WARP 客户端注册失败."
}

verify_github_asset() {
  local file="$1" repo="$2" release="$3" asset_name="$4" metadata expected
  metadata="$(mktemp)"
  download "https://api.github.com/repos/${repo}/releases/${release}" "$metadata"
  expected="$(awk -v wanted="$asset_name" '
    { payload = payload $0 }
    END {
      name_pattern = "\"name\"[[:space:]]*:[[:space:]]*\"" wanted "\""
      if (!match(payload, name_pattern)) exit
      remainder = substr(payload, RSTART + RLENGTH)
      if (!match(remainder, /"digest"[[:space:]]*:[[:space:]]*"sha256:[^"]+"/)) exit
      digest = substr(remainder, RSTART, RLENGTH)
      sub(/^.*sha256:/, "", digest)
      sub(/".*$/, "", digest)
      print digest
    }' "$metadata")"
  rm -f "$metadata"
  [[ "$expected" =~ ^[a-fA-F0-9]{64}$ ]] || die "GitHub 未提供 ${asset_name} 的 SHA256, 拒绝安装."
  printf '%s  %s\n' "$expected" "$file" | sha256sum -c - >/dev/null ||
    die "${asset_name} SHA256 校验失败."
}

get_latest_stable_version() {
  local repo="$1" metadata version
  command -v jq >/dev/null 2>&1 || die "缺少 jq, 无法检测最新正式版本: ${repo}"
  metadata="$(mktemp)"
  if ! try_download "https://api.github.com/repos/${repo}/releases/latest" "$metadata"; then
    rm -f "$metadata"
    die "无法检测最新正式版本: ${repo}"
  fi
  if ! version="$(jq -er '
    select(type == "object" and .draft == false and .prerelease == false)
    | .tag_name | select(type == "string")
    | select(test("^v?[0-9]+\\.[0-9]+\\.[0-9]+$"))
    | ltrimstr("v")' "$metadata")"; then
    rm -f "$metadata"
    die "官方最新发布不是有效正式版本: ${repo}"
  fi
  rm -f "$metadata"
  printf '%s\n' "$version"
}

get_sing_box_version() {
  get_latest_stable_version "$SING_BOX_REPO"
}

get_cloudflared_version() {
  get_latest_stable_version "cloudflare/cloudflared"
}

stage_sing_box() {
  local version="${1:-}" target="$2" archive temp_dir version_output asset_name archive_root
  [[ -n "$version" ]] || version="$(get_sing_box_version)"
  [[ -n "$version" ]] || die "无法确定 sing-box 版本."
  asset_name="sing-box-${version}-linux-${ARCH}.tar.gz"
  archive_root="sing-box-${version}-linux-${ARCH}"
  archive="$(mktemp --suffix=.tar.gz)"
  download "https://github.com/${SING_BOX_REPO}/releases/download/v${version}/${asset_name}" "$archive"
  verify_github_asset "$archive" "$SING_BOX_REPO" "tags/v${version}" "$asset_name"
  temp_dir="$(mktemp -d)"
  tar -xzf "$archive" -C "$temp_dir"
  [[ -x "$temp_dir/${archive_root}/sing-box" ]] || die "官方 Sing-box 发布包结构无效."
  install -m 755 "$temp_dir/${archive_root}/sing-box" "$target"
  version_output="$("$target" version 2>&1)"
  grep -Fq "sing-box version ${version}" <<<"$version_output" ||
    die "官方 Sing-box 版本校验失败."
  grep -Fq "with_clash_api" <<<"$version_output" ||
    die "官方 Sing-box 发布包缺少 Clash API 构建标签."
  rm -rf "$archive" "$temp_dir"
}

stage_cloudflared() {
  local version="${1:-}" target="$2" suffix
  [[ -n "$version" ]] || version="$(get_cloudflared_version)"
  [[ -n "$version" ]] || die "无法确定 cloudflared 版本."
  [[ "$ARCH" == "amd64" ]] && suffix="amd64" || suffix="arm64"
  download "https://github.com/cloudflare/cloudflared/releases/download/${version}/cloudflared-linux-${suffix}" "$target"
  verify_github_asset "$target" "cloudflare/cloudflared" "tags/${version}" "cloudflared-linux-${suffix}"
  chmod 755 "$target"
  "$target" --version >/dev/null
}

local_core_version() {
  "$BIN_DIR/sing-box" version 2>/dev/null | awk '/version/{sub(/^v/, "", $NF); print $NF; exit}'
}

core_check() {
  local binary="${1:-${BIN_DIR}/sing-box}" config="${2:-$SING_BOX_CONFIG}"
  "$binary" check -c "$config"
}

local_cloudflared_version() {
  "$BIN_DIR/cloudflared" --version 2>/dev/null |
    awk '{for (i=1; i<=NF; i++) if ($i=="version") {print $(i+1); exit}}'
}

write_sing_box_config() (
  local config_target="${1:-$SING_BOX_CONFIG}" check_binary="${2:-${BIN_DIR}/sing-box}"
  local tag protocol path port socks first=1 values host proxy_port username password brutal_value multiplex_json category outbound_family direct_fields proxy_type
  local mode rule_domains rule_geosites family categories match
  ensure_project_layout || return 1
  ensure_nodes_config
  validate_environment || return 1
  validate_nodes_config || return 1
  categories="$(warp_geosite_categories)" || return 1
  ensure_warp_geosite_files "$categories" || return 1
  detect_tcp_brutal
  if [[ "${OUTBOUND_IP_FAMILY:-auto}" == auto ]]; then detect_public_ips; fi
  outbound_family="$(effective_outbound_ip_family)" ||
    die "未能验证公网出口, 未生成 Sing-box 配置."
  case "$outbound_family" in
    ipv4) direct_fields=',"inet4_bind_address":"0.0.0.0","domain_resolver":{"server":"local","strategy":"ipv4_only"}' ;;
    ipv6) direct_fields=',"inet6_bind_address":"::","domain_resolver":{"server":"local","strategy":"ipv6_only"}' ;;
    *) die "节点落地 IP 配置无效." ;;
  esac
  brutal_value="$(tcp_brutal_config_value)"
  if [[ "$MULTIPLEX_ENABLED" == "1" ]]; then
    multiplex_json="\"multiplex\":{\"enabled\":true,\"padding\":true,\"brutal\":{\"enabled\":${brutal_value},\"up_mbps\":${BRUTAL_UP_MBPS},\"down_mbps\":${BRUTAL_DOWN_MBPS}}}"
  else
    multiplex_json='"multiplex":{"enabled":false}'
  fi
  SING_BOX_CONFIG="$(mktemp "${config_target}.XXXXXX")"
  trap 'rm -f -- "$SING_BOX_CONFIG"' EXIT
  printf '{"log":{"level":"info","timestamp":true},"dns":{"servers":[{"type":"local","tag":"local"}]},"inbounds":[\n' >"$SING_BOX_CONFIG"
  while read_node tag protocol path port socks; do
    tag="$(json_escape "$tag")"
    ((first)) || printf ',\n' >>"$SING_BOX_CONFIG"; first=0
    printf '{"type":"%s","tag":"%s","listen":"127.0.0.1","listen_port":%s,' "$protocol" "$tag" "$port" >>"$SING_BOX_CONFIG"
    case "$protocol" in
      trojan) printf '"users":[{"password":"%s"}],' "$UUID" >>"$SING_BOX_CONFIG" ;;
      vmess) printf '"users":[{"uuid":"%s","alterId":0}],' "$UUID" >>"$SING_BOX_CONFIG" ;;
      vless) printf '"users":[{"uuid":"%s","flow":""}],' "$UUID" >>"$SING_BOX_CONFIG" ;;
    esac
    printf '"transport":{"type":"ws","path":"%s","max_early_data":2560,"early_data_header_name":"Sec-WebSocket-Protocol"},' "$path" >>"$SING_BOX_CONFIG"
    printf '%s}' "$multiplex_json" >>"$SING_BOX_CONFIG"
  done <"$NODES_CONFIG"
  printf '\n],"outbounds":[{"type":"direct","tag":"direct"%s}' "$direct_fields" >>"$SING_BOX_CONFIG"
  if [[ "$WARP_ENABLED" == "1" ]]; then
    valid_port "$WARP_PROXY_PORT" || die "WARP 本地代理端口无效."
    printf ',{"type":"socks","tag":"warp","server":"127.0.0.1","server_port":%s,"version":"5"}' \
      "$WARP_PROXY_PORT" >>"$SING_BOX_CONFIG"
  fi
  while read_node tag protocol path port socks; do
    tag="$(json_escape "$tag")"
    [[ -n "$socks" && "$socks" != direct ]] || continue
    if is_direct_outbound "$socks"; then
      case "$socks" in direct:ipv4) proxy_type=prefer_ipv4 ;; direct:ipv6) proxy_type=prefer_ipv6 ;; esac
      printf ',{"type":"direct","tag":"direct-%s","domain_resolver":{"server":"local","strategy":"%s"}}' "$tag" "$proxy_type" >>"$SING_BOX_CONFIG"
      continue
    fi
    values="$(parse_node_proxy "$socks")"; IFS='|' read -r proxy_type host proxy_port username password <<<"$values"
    printf ',{"type":"%s","tag":"socks-%s","server":"%s","server_port":%s,"username":"%s","password":"%s"' \
      "$proxy_type" "$tag" "$host" "$proxy_port" "$username" "$password" >>"$SING_BOX_CONFIG"
    [[ "$proxy_type" != socks ]] || printf ',"version":"5"' >>"$SING_BOX_CONFIG"
    printf '}' >>"$SING_BOX_CONFIG"
  done <"$NODES_CONFIG"
  printf '],"experimental":{"clash_api":{"external_controller":"127.0.0.1:%s"}},"route":{"default_domain_resolver":"local","rules":[' \
    "$STATS_API_PORT" >>"$SING_BOX_CONFIG"; first=1
  if [[ "$WARP_ENABLED" == "1" ]]; then
    printf '{"action":"sniff"}' >>"$SING_BOX_CONFIG"
    first=0
    while read_node tag _ _ _ _ mode rule_domains rule_geosites family; do
      case "$mode" in
        off) continue ;;
        global) family="$WARP_IP_FAMILY"; rule_domains="$WARP_DOMAINS"; rule_geosites="$WARP_GEOSITES" ;;
        custom) family="${family#warp:}" ;;
      esac
      tag="$(json_escape "$tag")"
      if [[ "$mode" == custom && "$rule_domains" == all ]]; then
        printf ',{"inbound":["%s"],"action":"resolve","server":"local","strategy":"%s_only"},{"inbound":["%s"],"action":"route","outbound":"warp"}' \
          "$tag" "$family" "$tag" >>"$SING_BOX_CONFIG"
        continue
      fi
      if [[ -n "$rule_domains" ]]; then
        printf -v match '"inbound":["%s"],"domain_suffix":[%s]' "$tag" "$(warp_domains_json "$rule_domains")"
        printf ',{%s,"action":"resolve","server":"local","strategy":"%s_only"},{%s,"action":"route","outbound":"warp"}' \
          "$match" "$family" "$match" >>"$SING_BOX_CONFIG"
      fi
      if [[ -n "$rule_geosites" ]]; then
        printf -v match '"inbound":["%s"],"rule_set":[%s]' "$tag" "$(warp_geosite_tags_json "$rule_geosites")"
        printf ',{%s,"action":"resolve","server":"local","strategy":"%s_only"},{%s,"action":"route","outbound":"warp"}' \
          "$match" "$family" "$match" >>"$SING_BOX_CONFIG"
      fi
    done <"$NODES_CONFIG"
  fi
  while read_node tag protocol path port socks; do
    tag="$(json_escape "$tag")"
    [[ -n "$socks" && "$socks" != direct ]] || continue
    ((first)) || printf ',' >>"$SING_BOX_CONFIG"; first=0
    if [[ "$socks" == http://* ]]; then
      printf '{"inbound":["%s"],"network":"udp","action":"reject"},' "$tag" >>"$SING_BOX_CONFIG"
    fi
    if is_direct_outbound "$socks"; then proxy_type=direct; else proxy_type=socks; fi
    printf '{"inbound":["%s"],"action":"route","outbound":"%s-%s"}' "$tag" "$proxy_type" "$tag" >>"$SING_BOX_CONFIG"
  done <"$NODES_CONFIG"
  printf ']' >>"$SING_BOX_CONFIG"
  if [[ -n "$categories" ]]; then
    printf ',"rule_set":[' >>"$SING_BOX_CONFIG"; first=1
    while IFS= read -r category; do
      [[ -n "$category" ]] || continue
      ((first)) || printf ',' >>"$SING_BOX_CONFIG"; first=0
      printf '{"type":"local","tag":"geosite-%s","format":"binary","path":"%s/geosite-%s.srs"}' \
        "$category" "$RULE_SET_DIR" "$category" >>"$SING_BOX_CONFIG"
    done < <(tr ',' '\n' <<<"$categories")
    printf ']' >>"$SING_BOX_CONFIG"
  fi
  printf ',"final":"direct"}}\n' >>"$SING_BOX_CONFIG"
  chmod 600 "$SING_BOX_CONFIG"
  core_check "$check_binary" "$SING_BOX_CONFIG" || return 1
  mv -f -- "$SING_BOX_CONFIG" "$config_target"
)


subscription_index_rows() {
  local route file size format download bytes_attribute
  while IFS='|' read -r route file format; do
    size="$(stat -c %s "$file" 2>/dev/null || printf 0)"B
    bytes_attribute=" data-bytes=\"${size%B}\""
    if [[ "$route" == auto ]]; then
      format='<span data-adaptive="adaptive"></span>'
      size='<span data-adaptive="client"></span>'
      bytes_attribute=""
    fi
    download="$PROJECT_NAME.txt"
    case "$route" in clash) download="$PROJECT_NAME.yaml" ;; sing-box) download="$PROJECT_NAME.json" ;; esac
    printf '<div class="row"><div class="file-cell"><span class="file"><span class="file-icon"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 3.5h7l4 4V20H7Z"></path><path d="M14 3.5V8h4M10 12h5M10 15h5"></path></svg></span>%s</span></div><span class="format">%s</span><span class="size"%s>%s</span><button type="button" class="download file-qr" data-file="%s" title="QR" aria-label="QR %s"><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="3" width="7" height="7" rx="1"/><rect x="14" y="3" width="7" height="7" rx="1"/><rect x="3" y="14" width="7" height="7" rx="1"/><path d="M14 14h3v3h-3zM20 14v.01M17 17h3v3h-3zM14 20h.01"/></svg><span class="download-label">QR</span></button><button type="button" class="download file-copy" data-file="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><rect x="8" y="8" width="12" height="13" rx="2"/><path d="M16 8V3H3v13h5"/></svg><span class="download-label" data-i18n="copy"></span></button><a class="download file-open" href="%s" data-file="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M13 21H4V3h9l5 5v5M13 3v5h5"></path><path d="M21 16h-6v6M15 16l7 7"></path></svg><span class="download-label" data-i18n="openFile"></span></a><a class="download file-download" data-file="%s" href="%s" download="%s"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M12 3v12m-5-5 5 5 5-5M5 17v4h14v-4"/></svg><span class="download-label" data-i18n="download"></span></a></div>' \
      "$route" "$format" "$bytes_attribute" "$size" "$route" "$route" "$route" "$route" "$route" "$route" "$route" "$download"
  done <<EOF
raw|${SUB_FILE}|URI
auto|${SUB_BASE64_FILE}|Adaptive
base64|${SUB_BASE64_FILE}|Base64
clash|${SUB_CLASH_FILE}|YAML
sing-box|${SUB_SING_BOX_FILE}|JSON
EOF
}

write_subscription_panel() (
  local panel_temp icon_temp stage template html language selected="$UI_LANGUAGE" modified modified_hidden rows
  stage="$(mktemp -d "${SUBSCRIPTION_DIR}/.panel.XXXXXX")" || return 1
  panel_temp="$stage/index.html"; icon_temp="$stage/favicon.svg"
  trap 'rm -rf "$stage"' EXIT
  # assets/subscription-panel.html is embedded for standalone installs.
  template="$(base64 -d <<'HTML'
PCFkb2N0eXBlIGh0bWw+CjxodG1sIGxhbmc9IkBMQU5HQCI+PGhlYWQ+PG1ldGEgY2hhcnNldD0i
dXRmLTgiPjxtZXRhIG5hbWU9InZpZXdwb3J0IiBjb250ZW50PSJ3aWR0aD1kZXZpY2Utd2lkdGgs
aW5pdGlhbC1zY2FsZT0xIj48bWV0YSBuYW1lPSJjb2xvci1zY2hlbWUiIGNvbnRlbnQ9ImxpZ2h0
IGRhcmsiPjxiYXNlIGhyZWY9Ii9AVVVJREAvIj48dGl0bGU+QUdTIFN1YnNjcmlwdGlvbjwvdGl0
bGU+PGxpbmsgcmVsPSJpY29uIiB0eXBlPSJpbWFnZS9zdmcreG1sIiBocmVmPSJmYXZpY29uLnN2
ZyI+PHNjcmlwdD4KY29uc3QgYnJvd3NlclRoZW1lID0gd2luZG93Lm1hdGNoTWVkaWEoJyhwcmVm
ZXJzLWNvbG9yLXNjaGVtZTogZGFyayknKTsKbGV0IHNlbGVjdGVkVGhlbWU7CnRyeSB7IHNlbGVj
dGVkVGhlbWUgPSBsb2NhbFN0b3JhZ2UuZ2V0SXRlbSgnYWdzLXRoZW1lJyk7IH0gY2F0Y2gge30K
ZG9jdW1lbnQuZG9jdW1lbnRFbGVtZW50LmRhdGFzZXQudGhlbWUgPSBzZWxlY3RlZFRoZW1lID09
PSAnZGFyaycgfHwgc2VsZWN0ZWRUaGVtZSA9PT0gJ2xpZ2h0JwogID8gc2VsZWN0ZWRUaGVtZSA6
IChicm93c2VyVGhlbWUubWF0Y2hlcyA/ICdkYXJrJyA6ICdsaWdodCcpOwo8L3NjcmlwdD48c3R5
bGU+Cjpyb290e2NvbG9yLXNjaGVtZTpsaWdodDtmb250LWZhbWlseToiUm9ib3RvIEZsZXgiLFJv
Ym90bywiU2Vnb2UgVUkiLCJQaW5nRmFuZyBTQyIsIk5vdG8gU2FucyBTQyIsIk1pY3Jvc29mdCBZ
YUhlaSIsc2Fucy1zZXJpZjstLXN1cmZhY2U6I2ZlZjdmZjstLWxvdzojZjdmMmZhOy0tbWlkOiNm
M2VkZjc7LS1oaWdoOiNlY2U2ZjA7LS1oaWdoZXN0OiNlNmUwZTk7LS1pbms6IzFkMWIyMDstLW11
dGVkOiM0OTQ1NGY7LS1vdXRsaW5lOiNjYWM0ZDA7LS1wcmltYXJ5OiM2NzUwYTQ7LS1vbi1wcmlt
YXJ5OiNmZmY7LS1jb250YWluZXI6I2VhZGRmZjstLW9uLWNvbnRhaW5lcjojMjEwMDVkOy0tc3Vj
Y2VzczojYjZmMmNjOy0tb24tc3VjY2VzczojMDAyMTExOy0tc3VjY2Vzcy1hY2NlbnQ6IzI4NmE0
ODstLWVycm9yOiNmOWRlZGM7LS1vbi1lcnJvcjojNDEwZTBiOy0tZXJyb3ItYWNjZW50OiNiMzI2
MWU7LS13YXJuOiNmZmRmOTA7LS1vbi13YXJuOiMyNDFhMDA7LS13YXJuLWFjY2VudDojNzE1YzAw
Oy0taW5mbzojZGJlOWZmOy0tb24taW5mbzojMGIzYjc1fQo6cm9vdFtkYXRhLXRoZW1lPSJkYXJr
Il17Y29sb3Itc2NoZW1lOmRhcms7LS1zdXJmYWNlOiMxMjEyMTg7LS1sb3c6IzE5MTkyMDstLW1p
ZDojMjAyMDI5Oy0taGlnaDojMjkyODMyOy0taGlnaGVzdDojMzQzMjNmOy0taW5rOiNlN2UxZWM7
LS1tdXRlZDojYzljM2QwOy0tb3V0bGluZTojNDk0NjUyOy0tcHJpbWFyeTojY2JjMmZmOy0tb24t
cHJpbWFyeTojMzMyNjYyOy0tY29udGFpbmVyOiM0YzNmNzg7LS1vbi1jb250YWluZXI6I2U3ZGVm
ZjstLXN1Y2Nlc3M6IzE0M2MyYzstLW9uLXN1Y2Nlc3M6I2Q2ZjZlNDstLXN1Y2Nlc3MtYWNjZW50
OiNhOWVmY2E7LS1lcnJvcjojNWYxNzE3Oy0tb24tZXJyb3I6I2ZmZGFkNjstLWVycm9yLWFjY2Vu
dDojZmZiNGFiOy0td2FybjojNGQ0MTEyOy0tb24td2FybjojZmZlMzhhOy0td2Fybi1hY2NlbnQ6
I2Y0ZDA2ZjstLWluZm86IzFiMzg1ZjstLW9uLWluZm86I2JkZDlmZn0KKntib3gtc2l6aW5nOmJv
cmRlci1ib3h9Cmh0bWx7bWluLXdpZHRoOjMyMHB4O2JhY2tncm91bmQ6dmFyKC0tc3VyZmFjZSk7
LXdlYmtpdC10ZXh0LXNpemUtYWRqdXN0OjEwMCU7dGV4dC1zaXplLWFkanVzdDoxMDAlfQpib2R5
e21hcmdpbjowO21pbi13aWR0aDozMjBweDttaW4taGVpZ2h0OjEwMGR2aDtvdmVyZmxvdy14Omhp
ZGRlbjtvdmVyZmxvdy15OmF1dG87YmFja2dyb3VuZDp2YXIoLS1zdXJmYWNlKTtjb2xvcjp2YXIo
LS1pbmspO2ZvbnQtc2l6ZToxNXB4O2xpbmUtaGVpZ2h0OjEuNTt0ZXh0LXJlbmRlcmluZzpvcHRp
bWl6ZUxlZ2liaWxpdHl9CmF7Y29sb3I6aW5oZXJpdDt0ZXh0LWRlY29yYXRpb246bm9uZX0KYnV0
dG9ue2ZvbnQ6aW5oZXJpdH0KYnV0dG9ue2N1cnNvcjpwb2ludGVyfQphOmZvY3VzLXZpc2libGUs
YnV0dG9uOmZvY3VzLXZpc2libGV7b3V0bGluZTozcHggc29saWQgdmFyKC0tcHJpbWFyeSk7b3V0
bGluZS1vZmZzZXQ6M3B4fQpbaGlkZGVuXXtkaXNwbGF5Om5vbmUhaW1wb3J0YW50fQoudG9wYmFy
e3Bvc2l0aW9uOnN0aWNreTt0b3A6MDt6LWluZGV4OjIwO2hlaWdodDo3MnB4O2Rpc3BsYXk6Zmxl
eDthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlmeS1jb250ZW50OnNwYWNlLWJldHdlZW47cGFkZGlu
ZzowIDI0cHggMCAxOHB4O2JhY2tncm91bmQ6dmFyKC0tbG93KTtib3JkZXItYm90dG9tOjFweCBz
b2xpZCB2YXIoLS1vdXRsaW5lKX0KLmJyYW5ke2Rpc3BsYXk6aW5saW5lLWZsZXg7Z2FwOjEycHg7
YWxpZ24taXRlbXM6Y2VudGVyO21pbi1oZWlnaHQ6NDhweDtmb250LXNpemU6MjJweDtmb250LXdl
aWdodDo3MDA7bGV0dGVyLXNwYWNpbmc6LS4wMmVtfQouYnJhbmQgaW1ne3dpZHRoOjQ0cHg7aGVp
Z2h0OjQ0cHg7ZmxleDowIDAgYXV0bztkaXNwbGF5OmJsb2NrfQoudG9wYmFyLWFjdGlvbnN7ZGlz
cGxheTpmbGV4O2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6MTJweH0KLmNoaXB7ZGlzcGxheTppbmxp
bmUtZmxleDthbGlnbi1pdGVtczpjZW50ZXI7bWluLWhlaWdodDozOHB4O3BhZGRpbmc6MCAxNnB4
O2JvcmRlci1yYWRpdXM6OTk5cHg7YmFja2dyb3VuZDp2YXIoLS1jb250YWluZXIpO2NvbG9yOnZh
cigtLW9uLWNvbnRhaW5lcik7Zm9udC1zaXplOjEzcHg7Zm9udC13ZWlnaHQ6NzUwO3doaXRlLXNw
YWNlOm5vd3JhcH0KLnJhaWx7cG9zaXRpb246Zml4ZWQ7aW5zZXQ6NzJweCBhdXRvIDAgMDt3aWR0
aDo4OHB4O3BhZGRpbmc6MTZweCA4cHg7YmFja2dyb3VuZDp2YXIoLS1sb3cpO2JvcmRlci1yaWdo
dDoxcHggc29saWQgdmFyKC0tb3V0bGluZSk7ZGlzcGxheTpmbGV4O2ZsZXgtZGlyZWN0aW9uOmNv
bHVtbjthbGlnbi1pdGVtczpjZW50ZXI7Z2FwOjhweDt6LWluZGV4OjE1fQoubmF2LWl0ZW17ZGlz
cGxheTpmbGV4O2ZsZXgtZGlyZWN0aW9uOmNvbHVtbjthbGlnbi1pdGVtczpjZW50ZXI7anVzdGlm
eS1jb250ZW50OmNlbnRlcjtnYXA6NHB4O3dpZHRoOjY0cHg7bWluLWhlaWdodDo2NHB4O3BhZGRp
bmc6N3B4IDRweDtib3JkZXItcmFkaXVzOjIycHg7Y29sb3I6dmFyKC0tbXV0ZWQpO2ZvbnQtc2l6
ZToxMnB4O2ZvbnQtd2VpZ2h0OjcwMDtib3JkZXI6MDtiYWNrZ3JvdW5kOnRyYW5zcGFyZW50O3Ry
YW5zaXRpb246YmFja2dyb3VuZC1jb2xvciAuMTZzIGVhc2UsY29sb3IgLjE2cyBlYXNlLG9wYWNp
dHkgLjE2cyBlYXNlLHRyYW5zZm9ybSAuMTZzIGVhc2V9Ci5uYXYtaXRlbS5hY3RpdmV7YmFja2dy
b3VuZDp2YXIoLS1jb250YWluZXIpO2NvbG9yOnZhcigtLW9uLWNvbnRhaW5lcil9Ci5uYXYtaXRl
bTpob3Zlcjpub3QoLmRpc2FibGVkKTpub3QoLmFjdGl2ZSl7YmFja2dyb3VuZDp2YXIoLS1oaWdo
KTtjb2xvcjp2YXIoLS1pbmspfQoubmF2LWl0ZW06YWN0aXZlOm5vdCguZGlzYWJsZWQpe3RyYW5z
Zm9ybTpzY2FsZSguOTcpfQoubmF2LWl0ZW0ubGljZW5zZXttYXJnaW4tdG9wOmF1dG99CnN2Z3t3
aWR0aDoyMnB4O2hlaWdodDoyMnB4O2ZpbGw6bm9uZTtzdHJva2U6Y3VycmVudENvbG9yO3N0cm9r
ZS13aWR0aDoxLjg7c3Ryb2tlLWxpbmVjYXA6cm91bmQ7c3Ryb2tlLWxpbmVqb2luOnJvdW5kfQou
bmF2LWl0ZW0gc3Zne3dpZHRoOjIzcHg7aGVpZ2h0OjIzcHh9Ci5zaGVsbHttYXJnaW4tbGVmdDo4
OHB4O21pbi1oZWlnaHQ6Y2FsYygxMDBkdmggLSA3MnB4KTtwYWRkaW5nOjMycHggMjRweCA0OHB4
O2Rpc3BsYXk6Z3JpZDtwbGFjZS1pdGVtczpjZW50ZXJ9Cm1haW57d2lkdGg6bWluKDExNjBweCwx
MDAlKTttaW4taGVpZ2h0OjA7ZGlzcGxheTpmbGV4O2ZsZXgtZGlyZWN0aW9uOmNvbHVtbjtqdXN0
aWZ5LWNvbnRlbnQ6Y2VudGVyO2dhcDoyMHB4fQoudmlld3ttaW4taGVpZ2h0OjA7YW5pbWF0aW9u
OmFwcGVhciAuMjRzIGVhc2Utb3V0fQoucGFnZS1oZWFkZXJ7ZGlzcGxheTpmbGV4O2p1c3RpZnkt
Y29udGVudDpzcGFjZS1iZXR3ZWVuO2FsaWduLWl0ZW1zOmVuZDtnYXA6MjBweDttYXJnaW4tYm90
dG9tOjIycHg7ZmxleC13cmFwOndyYXB9Ci5leWVicm93e21hcmdpbjowIDAgOHB4O2NvbG9yOnZh
cigtLXByaW1hcnkpO2ZvbnQtc2l6ZToxMnB4O2ZvbnQtd2VpZ2h0OjgwMDtsZXR0ZXItc3BhY2lu
ZzouMTJlbTt0ZXh0LXRyYW5zZm9ybTp1cHBlcmNhc2V9Cmgxe21hcmdpbjowO2ZvbnQtc2l6ZTpj
bGFtcCgzNHB4LDQuNHZ3LDUycHgpO2ZvbnQtd2VpZ2h0OjUyMDtsaW5lLWhlaWdodDoxLjA2O2xl
dHRlci1zcGFjaW5nOi0uMDM1ZW07dGV4dC13cmFwOmJhbGFuY2V9Cmgye2ZvbnQtc2l6ZToyMXB4
O2ZvbnQtd2VpZ2h0OjYyMDtsZXR0ZXItc3BhY2luZzotLjAxNWVtO21hcmdpbjowIDAgOHB4fQpw
e21hcmdpbjowfQouYnV0dG9uLC5kb3dubG9hZHtkaXNwbGF5OmlubGluZS1mbGV4O2FsaWduLWl0
ZW1zOmNlbnRlcjtqdXN0aWZ5LWNvbnRlbnQ6Y2VudGVyO2dhcDo3cHg7bWluLXdpZHRoOjQ0cHg7
bWluLWhlaWdodDo0NHB4O2JvcmRlcjowO2JvcmRlci1yYWRpdXM6OTk5cHg7Zm9udC1mYW1pbHk6
aW5oZXJpdDt0cmFuc2l0aW9uOmJveC1zaGFkb3cgLjE2cyBlYXNlLGJhY2tncm91bmQtY29sb3Ig
LjE2cyBlYXNlLGZpbHRlciAuMTZzIGVhc2UsdHJhbnNmb3JtIC4xNnMgZWFzZX0KLmJ1dHRvbntw
YWRkaW5nOjAgMjJweDtiYWNrZ3JvdW5kOnZhcigtLXByaW1hcnkpO2NvbG9yOnZhcigtLW9uLXBy
aW1hcnkpO2ZvbnQtc2l6ZToxMy41cHg7Zm9udC13ZWlnaHQ6NzYwfQouZG93bmxvYWR7cGFkZGlu
ZzowIDE0cHg7YmFja2dyb3VuZDp2YXIoLS1jb250YWluZXIpO2NvbG9yOnZhcigtLW9uLWNvbnRh
aW5lcik7Zm9udC1zaXplOjEycHg7Zm9udC13ZWlnaHQ6NzYwfQouYnV0dG9uOmhvdmVyOm5vdCg6
ZGlzYWJsZWQpe2ZpbHRlcjpicmlnaHRuZXNzKDEuMDYpO3RyYW5zZm9ybTp0cmFuc2xhdGVZKC0x
cHgpfQouZG93bmxvYWQ6aG92ZXJ7Ym94LXNoYWRvdzowIDRweCAxMnB4IGNvbG9yLW1peChpbiBz
cmdiLHZhcigtLXByaW1hcnkpIDI0JSx0cmFuc3BhcmVudCk7YmFja2dyb3VuZDpjb2xvci1taXgo
aW4gc3JnYix2YXIoLS1jb250YWluZXIpIDg4JSx2YXIoLS1wcmltYXJ5KSk7dHJhbnNmb3JtOnRy
YW5zbGF0ZVkoLTFweCl9Ci5idXR0b246YWN0aXZlOm5vdCg6ZGlzYWJsZWQpe3RyYW5zZm9ybTp0
cmFuc2xhdGVZKDApIHNjYWxlKC45Nyl9Ci5kb3dubG9hZDphY3RpdmV7YmFja2dyb3VuZDpjb2xv
ci1taXgoaW4gc3JnYix2YXIoLS1jb250YWluZXIpIDgwJSx2YXIoLS1wcmltYXJ5KSk7dHJhbnNm
b3JtOnRyYW5zbGF0ZVkoMCkgc2NhbGUoLjk2KX0KLmJ1dHRvbjpkaXNhYmxlZCwuZG93bmxvYWQ6
ZGlzYWJsZWR7b3BhY2l0eTouNTU7Y3Vyc29yOm5vdC1hbGxvd2VkO3RyYW5zZm9ybTpub25lfQou
aWNvbi1idG46aG92ZXI6bm90KDpkaXNhYmxlZCl7ZmlsdGVyOmJyaWdodG5lc3MoMS4wNik7dHJh
bnNmb3JtOnRyYW5zbGF0ZVkoLTFweCl9Ci5pY29uLWJ0bi5zZWNvbmRhcnk6aG92ZXI6bm90KDpk
aXNhYmxlZCl7ZmlsdGVyOm5vbmU7YmFja2dyb3VuZDp2YXIoLS1oaWdoZXN0KX0KLmljb24tYnRu
OmFjdGl2ZTpub3QoOmRpc2FibGVkKXt0cmFuc2Zvcm06c2NhbGUoLjk2KX0KLmZpbGVze292ZXJm
bG93OmhpZGRlbjtib3JkZXI6MXB4IHNvbGlkIHZhcigtLW91dGxpbmUpO2JvcmRlci1yYWRpdXM6
MjRweDtiYWNrZ3JvdW5kOnZhcigtLWxvdyl9Ci5yb3d7ZGlzcGxheTpncmlkO2dyaWQtdGVtcGxh
dGUtY29sdW1uczpyZXBlYXQoMyxtaW5tYXgoMCwxZnIpKSA4MHB4IDg0cHggODRweCAxMTJweDth
bGlnbi1pdGVtczpjZW50ZXI7Y29sdW1uLWdhcDoxMnB4O3BhZGRpbmc6MCAyMHB4O21pbi1oZWln
aHQ6NjRweH0KLnJvdysucm93e2JvcmRlci10b3A6MXB4IHNvbGlkIHZhcigtLW91dGxpbmUpfQou
cm93Om5vdCguaGVhZCl7dHJhbnNpdGlvbjpiYWNrZ3JvdW5kLWNvbG9yIC4xNnMgZWFzZX0KLnJv
dzpub3QoLmhlYWQpOmhvdmVye2JhY2tncm91bmQ6dmFyKC0taGlnaCl9Ci5oZWFke21pbi1oZWln
aHQ6NDRweDtiYWNrZ3JvdW5kOnZhcigtLWhpZ2gpO2NvbG9yOnZhcigtLXByaW1hcnkpO2ZvbnQt
c2l6ZToxM3B4O2ZvbnQtd2VpZ2h0OjgwMDtsZXR0ZXItc3BhY2luZzouMDRlbX0KLnJvdz4qe3Rl
eHQtYWxpZ246Y2VudGVyO2p1c3RpZnktc2VsZjpjZW50ZXJ9Ci5maWxlLWNlbGx7anVzdGlmeS1z
ZWxmOnN0cmV0Y2g7bWluLXdpZHRoOjB9Ci5maWxle2Rpc3BsYXk6Z3JpZDtncmlkLXRlbXBsYXRl
LWNvbHVtbnM6MzRweCBtaW5tYXgoMCwxZnIpO2FsaWduLWl0ZW1zOmNlbnRlcjtnYXA6MTBweDt3
aWR0aDoxMjhweDttYXgtd2lkdGg6MTAwJTttYXJnaW46YXV0bztwYWRkaW5nOjA7Zm9udC1zaXpl
OjE1LjVweDtmb250LXdlaWdodDo2ODA7bGV0dGVyLXNwYWNpbmc6LS4wMWVtO3RleHQtYWxpZ246
bGVmdDt3aGl0ZS1zcGFjZTpub3dyYXB9Ci5maWxlLWljb257ZGlzcGxheTpncmlkO3BsYWNlLWl0
ZW1zOmNlbnRlcjt3aWR0aDozNHB4O2hlaWdodDozNHB4O2JvcmRlci1yYWRpdXM6MTFweDtiYWNr
Z3JvdW5kOnZhcigtLWNvbnRhaW5lcik7Y29sb3I6dmFyKC0tb24tY29udGFpbmVyKX0KLmZpbGUt
aWNvbiBzdmd7d2lkdGg6MThweDtoZWlnaHQ6MThweH0KLmZvcm1hdCwuc2l6ZXtmb250LXNpemU6
MTMuNXB4O2NvbG9yOnZhcigtLW11dGVkKTtmb250LXZhcmlhbnQtbnVtZXJpYzp0YWJ1bGFyLW51
bXN9Ci5yb3cgLmRvd25sb2Fke3dpZHRoOjEwMCU7bWluLXdpZHRoOjQ0cHg7aGVpZ2h0OjQ0cHg7
bWluLWhlaWdodDo0NHB4O3BhZGRpbmc6MCAxMnB4O2ZsZXgtc2hyaW5rOjB9Ci5kb3dubG9hZCBz
dmd7d2lkdGg6MThweDtoZWlnaHQ6MThweDtmbGV4OjAgMCBhdXRvO3N0cm9rZS13aWR0aDoxLjl9
Ci5kb3dubG9hZC1sYWJlbHt3aGl0ZS1zcGFjZTpub3dyYXB9Ci5hY3Rpb24taGVhZCBzdmd7ZGlz
cGxheTpub25lfQoudGhlbWUtdG9nZ2xle3dpZHRoOjQ0cHg7aGVpZ2h0OjQ0cHg7cGFkZGluZzow
O2Rpc3BsYXk6Z3JpZDtwbGFjZS1pdGVtczpjZW50ZXI7Ym9yZGVyOjA7Ym9yZGVyLXJhZGl1czo1
MCU7YmFja2dyb3VuZDp2YXIoLS1oaWdoZXN0KTtjb2xvcjp2YXIoLS1pbmspO3RyYW5zaXRpb246
YmFja2dyb3VuZC1jb2xvciAuMTZzIGVhc2UsY29sb3IgLjE2cyBlYXNlLHRyYW5zZm9ybSAuMTZz
IGVhc2V9Ci50aGVtZS10b2dnbGU6aG92ZXJ7YmFja2dyb3VuZDp2YXIoLS1jb250YWluZXIpO2Nv
bG9yOnZhcigtLW9uLWNvbnRhaW5lcik7dHJhbnNmb3JtOnRyYW5zbGF0ZVkoLTFweCl9Ci50aGVt
ZS10b2dnbGU6YWN0aXZle3RyYW5zZm9ybTpzY2FsZSguOTYpfQoudGhlbWUtdG9nZ2xlIC5zdW57
ZGlzcGxheTpub25lfQo6cm9vdFtkYXRhLXRoZW1lPSJkYXJrIl0gLnRoZW1lLXRvZ2dsZSAuc3Vu
e2Rpc3BsYXk6YmxvY2t9Cjpyb290W2RhdGEtdGhlbWU9ImRhcmsiXSAudGhlbWUtdG9nZ2xlIC5t
b29ue2Rpc3BsYXk6bm9uZX0KLnRvYXN0e3Bvc2l0aW9uOmZpeGVkO2xlZnQ6NTAlO2JvdHRvbToy
OHB4O3RyYW5zZm9ybTp0cmFuc2xhdGVYKC01MCUpO3BhZGRpbmc6MTNweCAyMHB4O21heC13aWR0
aDpjYWxjKDEwMCUgLSAzMnB4KTtib3JkZXItcmFkaXVzOjE2cHg7YmFja2dyb3VuZDp2YXIoLS1p
bmspO2NvbG9yOnZhcigtLXN1cmZhY2UpO2JveC1zaGFkb3c6MCA0cHggMTZweCByZ2IoMCAwIDAg
LyAuMjIpO3otaW5kZXg6NDA7Zm9udC1zaXplOjE0cHg7Zm9udC13ZWlnaHQ6NTUwfQoudG9hc3Qu
ZXJyb3J7YmFja2dyb3VuZDp2YXIoLS1lcnJvcik7Y29sb3I6dmFyKC0tb24tZXJyb3IpO2JvcmRl
cjoxcHggc29saWQgdmFyKC0tZXJyb3ItYWNjZW50KX0KLm1vZGFsOjpiYWNrZHJvcHtiYWNrZ3Jv
dW5kOnJnYig1IDUgMTAgLyAuNTYpO2JhY2tkcm9wLWZpbHRlcjpibHVyKDZweCl9Ci5tb2RhbDpu
b3QoW29wZW5dKXtkaXNwbGF5Om5vbmV9Ci5tb2RhbHttYXgtaGVpZ2h0OmNhbGMoMTAwZHZoIC0g
MjRweCk7b3ZlcmZsb3c6YXV0bztiYWNrZ3JvdW5kOnZhcigtLW1pZCk7Y29sb3I6dmFyKC0taW5r
KTtib3JkZXI6MXB4IHNvbGlkIHZhcigtLW91dGxpbmUpO2JvcmRlci1yYWRpdXM6MjRweDtwYWRk
aW5nOjI0cHg7d2lkdGg6bWluKDM2MHB4LDEwMCUpO2Rpc3BsYXk6ZmxleDtmbGV4LWRpcmVjdGlv
bjpjb2x1bW47YWxpZ24taXRlbXM6Y2VudGVyO2dhcDoxNHB4O3RleHQtYWxpZ246Y2VudGVyO2Jv
eC1zaGFkb3c6MCAyNHB4IDgwcHggcmdiKDAgMCAwIC8gLjQyKX0KLm1vZGFsLXRpdGxle21hcmdp
bjowfQoubW9kYWwtcXJ7ZmxleDpub25lO3dpZHRoOm1pbigyNDBweCwxMDAlKTthc3BlY3QtcmF0
aW86MTtiYWNrZ3JvdW5kOiNmZmY7Ym9yZGVyLXJhZGl1czoxNnB4O3BhZGRpbmc6MTJweDtib3Jk
ZXI6MXB4IHNvbGlkIHZhcigtLW91dGxpbmUpfQoubW9kYWwtcXIgaW1ne3dpZHRoOjEwMCU7aGVp
Z2h0OjEwMCU7ZGlzcGxheTpibG9ja30KLm1vZGFsLXVybHt3aWR0aDoxMDAlO2ZvbnQtc2l6ZTox
Mi41cHg7Y29sb3I6dmFyKC0tbXV0ZWQpO2JhY2tncm91bmQ6dmFyKC0taGlnaCk7cGFkZGluZzo4
cHggMTJweDtib3JkZXItcmFkaXVzOjEycHg7d29yZC1icmVhazpicmVhay1hbGw7bWF4LWhlaWdo
dDo4MHB4O292ZXJmbG93OmF1dG99Ci5tb2RhbC1hY3Rpb25ze2Rpc3BsYXk6ZmxleDthbGlnbi1p
dGVtczpjZW50ZXI7Z2FwOjE0cHh9CiNxci1jb3B5LWZlZWRiYWNrLmVycm9ye2NvbG9yOnZhcigt
LWVycm9yLWFjY2VudCl9Ci5pY29uLWJ0bnt3aWR0aDo0NHB4O2hlaWdodDo0NHB4O3BhZGRpbmc6
MDtkaXNwbGF5OmdyaWQ7cGxhY2UtaXRlbXM6Y2VudGVyO2JvcmRlcjowO2JvcmRlci1yYWRpdXM6
NTAlO2FzcGVjdC1yYXRpbzoxO2JhY2tncm91bmQ6dmFyKC0tcHJpbWFyeSk7Y29sb3I6dmFyKC0t
b24tcHJpbWFyeSk7dHJhbnNpdGlvbjpiYWNrZ3JvdW5kLWNvbG9yIC4xNnMgZWFzZSx0cmFuc2Zv
cm0gLjE2cyBlYXNlLGZpbHRlciAuMTZzIGVhc2V9Ci5pY29uLWJ0bi5zZWNvbmRhcnl7YmFja2dy
b3VuZDp2YXIoLS1oaWdoKTtjb2xvcjp2YXIoLS1pbmspO2JvcmRlcjoxcHggc29saWQgdmFyKC0t
b3V0bGluZSl9Ci5pY29uLWJ0biBzdmd7d2lkdGg6MjBweDtoZWlnaHQ6MjBweH0Kbm9zY3JpcHR7
ZGlzcGxheTpibG9jaztjb2xvcjp2YXIoLS1lcnJvci1hY2NlbnQpfQpAa2V5ZnJhbWVzIGFwcGVh
cntmcm9te29wYWNpdHk6MDt0cmFuc2Zvcm06dHJhbnNsYXRlWSg4cHgpfXRve29wYWNpdHk6MTt0
cmFuc2Zvcm06bm9uZX19CkBtZWRpYShwcmVmZXJzLXJlZHVjZWQtbW90aW9uOnJlZHVjZSl7Kiwq
OjpiZWZvcmUsKjo6YWZ0ZXJ7YW5pbWF0aW9uOm5vbmUhaW1wb3J0YW50O3RyYW5zaXRpb246bm9u
ZSFpbXBvcnRhbnR9fQpAbWVkaWEobWluLXdpZHRoOjcwMHB4KSBhbmQgKG1pbi1oZWlnaHQ6NjUw
cHgpey5oZWFkPi5oZWFkLWZpbGV7dHJhbnNmb3JtOnRyYW5zbGF0ZVgoLTE0cHgpfX0KQG1lZGlh
KG1heC13aWR0aDoxMTAwcHgpLCAoaGVpZ2h0IDwgNjUwcHgpewogIC5yb3d7Z3JpZC10ZW1wbGF0
ZS1jb2x1bW5zOm1pbm1heCgxMTZweCwxZnIpIG1pbm1heCg2MHB4LC43ZnIpIG1pbm1heCg3MnB4
LC44ZnIpIHJlcGVhdCg0LDQ0cHgpO2NvbHVtbi1nYXA6MTBweDtwYWRkaW5nOjAgMTZweH0KICAu
cm93IC5kb3dubG9hZHtwb3NpdGlvbjpyZWxhdGl2ZTt3aWR0aDo0NHB4O21pbi13aWR0aDo0NHB4
O2hlaWdodDo0NHB4O21pbi1oZWlnaHQ6NDRweDthc3BlY3QtcmF0aW86MTtwYWRkaW5nOjA7Z2Fw
OjA7Ym9yZGVyLXJhZGl1czo1MCU7ZmxleDowIDAgYXV0b30KICAuZG93bmxvYWQtbGFiZWwsLmhl
YWQgLmFjdGlvbi1oZWFkPnNwYW57ZGlzcGxheTpub25lfQogIC5hY3Rpb24taGVhZCBzdmd7ZGlz
cGxheTpibG9jazttYXJnaW46YXV0b30KICAuc2hlbGx7cGFkZGluZzoyNHB4IDIwcHh9Cn0KQG1l
ZGlhKHdpZHRoIDwgNzAwcHgpLCAoaGVpZ2h0IDwgNjUwcHgpewogIGJvZHl7aGVpZ2h0OmF1dG87
bWluLWhlaWdodDoxMDBkdmg7b3ZlcmZsb3c6YXV0bztvdmVyc2Nyb2xsLWJlaGF2aW9yLXk6bm9u
ZX0KICAudG9wYmFye2hlaWdodDo1NnB4O3BhZGRpbmc6MCAxNnB4fQogIC5icmFuZHtnYXA6MTBw
eDtmb250LXNpemU6MjBweH0KICAuYnJhbmQgaW1ne3dpZHRoOjM0cHg7aGVpZ2h0OjM0cHh9CiAg
LnJhaWx7aW5zZXQ6YXV0byAwIDA7aGVpZ2h0OmNhbGMoNjRweCArIGVudihzYWZlLWFyZWEtaW5z
ZXQtYm90dG9tKSk7d2lkdGg6YXV0bztmbGV4LWRpcmVjdGlvbjpyb3c7YWxpZ24taXRlbXM6c3Ry
ZXRjaDtwYWRkaW5nOjRweCA0cHggY2FsYyg0cHggKyBlbnYoc2FmZS1hcmVhLWluc2V0LWJvdHRv
bSkpO2JvcmRlci1yaWdodDowO2JvcmRlci10b3A6MXB4IHNvbGlkIHZhcigtLW91dGxpbmUpO2dh
cDoycHh9CiAgLm5hdi1pdGVte2ZsZXg6MTt3aWR0aDphdXRvO21pbi13aWR0aDowO21pbi1oZWln
aHQ6NTRweDtwYWRkaW5nOjRweCAycHg7Ym9yZGVyLXJhZGl1czoxOHB4O2ZvbnQtc2l6ZToxMC41
cHg7Z2FwOjJweDt3aGl0ZS1zcGFjZTpub3dyYXB9CiAgLm5hdi1pdGVtIHN2Z3t3aWR0aDoyMHB4
O2hlaWdodDoyMHB4fQogIC5uYXYtaXRlbS5saWNlbnNle21hcmdpbi10b3A6MH0KICAuc2hlbGx7
bWFyZ2luLWxlZnQ6MDtkaXNwbGF5OmJsb2NrO21pbi1oZWlnaHQ6YXV0bztwYWRkaW5nOjE2cHgg
MTJweCBjYWxjKDc2cHggKyBlbnYoc2FmZS1hcmVhLWluc2V0LWJvdHRvbSkpfQogIG1haW57d2lk
dGg6bWluKDcyMHB4LDEwMCUpO21hcmdpbjowIGF1dG87Z2FwOjE0cHh9CiAgLnBhZ2UtaGVhZGVy
e2ZsZXgtZGlyZWN0aW9uOmNvbHVtbjthbGlnbi1pdGVtczpmbGV4LXN0YXJ0O2dhcDoxMHB4O21h
cmdpbi1ib3R0b206MTRweH0KICAuZXllYnJvd3tkaXNwbGF5Om5vbmV9CiAgaDF7Zm9udC1zaXpl
OjI4cHh9CiAgLmNoaXB7bWF4LXdpZHRoOjEwMCU7bWluLWhlaWdodDozMHB4O3BhZGRpbmc6MCAx
MnB4O2ZvbnQtc2l6ZToxMnB4fQogIC5idXR0b257bWluLWhlaWdodDo0MnB4O3BhZGRpbmc6MCAx
OHB4O2xpbmUtaGVpZ2h0OjEuM30KICAuZmlsZXN7Ym9yZGVyLXJhZGl1czoxOHB4fQogIC5maWxl
cyAuaGVhZHtkaXNwbGF5Om5vbmV9CiAgLmZpbGVzIC5yb3c6bm90KC5oZWFkKXtncmlkLXRlbXBs
YXRlLWNvbHVtbnM6bWF4LWNvbnRlbnQgbWlubWF4KDAsMWZyKSByZXBlYXQoNCw0MHB4KTtncmlk
LXRlbXBsYXRlLWFyZWFzOiJuYW1lIG5hbWUgcXIgY29weSBvcGVuIGRsIiAiZm9ybWF0IHNpemUg
cXIgY29weSBvcGVuIGRsIjtnYXA6MnB4IDZweDtwYWRkaW5nOjExcHggMTJweDttaW4taGVpZ2h0
OjB9CiAgLnJvdz4uZmlsZS1jZWxse2dyaWQtYXJlYTpuYW1lO21pbi13aWR0aDowfQogIC5yb3c+
LmZvcm1hdHtncmlkLWFyZWE6Zm9ybWF0fQogIC5yb3c+LnNpemV7Z3JpZC1hcmVhOnNpemU7cGFk
ZGluZy1sZWZ0OjZweH0KICAucm93Pi5mb3JtYXQsLnJvdz4uc2l6ZXtqdXN0aWZ5LXNlbGY6c3Rh
cnQ7dGV4dC1hbGlnbjpsZWZ0O2ZvbnQtc2l6ZToxMnB4O2xpbmUtaGVpZ2h0OjEuMzt3aGl0ZS1z
cGFjZTpub3dyYXB9CiAgLnJvdz4uZmlsZS1xcntncmlkLWFyZWE6cXJ9CiAgLnJvdz4uZmlsZS1j
b3B5e2dyaWQtYXJlYTpjb3B5fQogIC5yb3c+LmZpbGUtb3BlbntncmlkLWFyZWE6b3Blbn0KICAu
cm93Pi5maWxlLWRvd25sb2Fke2dyaWQtYXJlYTpkbH0KICAucm93IC5kb3dubG9hZHt3aWR0aDo0
MHB4O21pbi13aWR0aDo0MHB4O2hlaWdodDo0MHB4O21pbi1oZWlnaHQ6NDBweDthc3BlY3QtcmF0
aW86MTtwYWRkaW5nOjA7Z2FwOjA7Ym9yZGVyLXJhZGl1czo1MCU7ZmxleDowIDAgYXV0bzthbGln
bi1zZWxmOmNlbnRlcjtqdXN0aWZ5LXNlbGY6Y2VudGVyfQogIC5yb3cgLmRvd25sb2FkIHN2Z3t3
aWR0aDoxN3B4O2hlaWdodDoxN3B4fQogIC5maWxle2Rpc3BsYXk6YmxvY2s7d2lkdGg6YXV0bztm
b250LXNpemU6MTVweDtsaW5lLWhlaWdodDoxLjM7b3ZlcmZsb3ctd3JhcDphbnl3aGVyZX0KICAu
ZmlsZS1pY29ue2Rpc3BsYXk6bm9uZX0KICAudG9hc3R7Ym90dG9tOmNhbGMoNzZweCArIGVudihz
YWZlLWFyZWEtaW5zZXQtYm90dG9tKSl9Cn0KQG1lZGlhKHdpZHRoIDw9IDM1MHB4KXsKICAuZmls
ZXMgLnJvdzpub3QoLmhlYWQpe2dyaWQtdGVtcGxhdGUtY29sdW1uczptYXgtY29udGVudCBtaW5t
YXgoMCwxZnIpIHJlcGVhdCg0LDM2cHgpO2dhcDoycHggNHB4O3BhZGRpbmc6MTBweH0KICAucm93
IC5kb3dubG9hZHt3aWR0aDozNnB4O21pbi13aWR0aDozNnB4O2hlaWdodDozNnB4O21pbi1oZWln
aHQ6MzZweH0KICAucm93IC5kb3dubG9hZCBzdmd7d2lkdGg6MTZweDtoZWlnaHQ6MTZweH0KICAu
cm93Pi5zaXple3BhZGRpbmctbGVmdDo0cHh9Cn0KQG1lZGlhKHdpZHRoIDwgNzAwcHgpIGFuZCAo
bWF4LWhlaWdodDo2ODBweCksIChoZWlnaHQgPCA2NTBweCl7CiAgLnRvcGJhcntoZWlnaHQ6NDhw
eH0KICAuYnJhbmQgaW1ne3dpZHRoOjMwcHg7aGVpZ2h0OjMwcHh9CiAgLnJhaWx7aGVpZ2h0OmNh
bGMoNTZweCArIGVudihzYWZlLWFyZWEtaW5zZXQtYm90dG9tKSl9CiAgLm5hdi1pdGVte21pbi1o
ZWlnaHQ6NDZweDtnYXA6MnB4fQogIC50b2FzdHtib3R0b206Y2FsYyg2NHB4ICsgZW52KHNhZmUt
YXJlYS1pbnNldC1ib3R0b20pKX0KICAuc2hlbGx7cGFkZGluZy10b3A6MTBweDtwYWRkaW5nLWJv
dHRvbTpjYWxjKDY2cHggKyBlbnYoc2FmZS1hcmVhLWluc2V0LWJvdHRvbSkpfQogIC5wYWdlLWhl
YWRlcntnYXA6NnB4O21hcmdpbi1ib3R0b206OHB4fQogIGgxe2ZvbnQtc2l6ZToyNHB4fQogIC5j
aGlwe21pbi1oZWlnaHQ6MjZweDtwYWRkaW5nOjAgMTBweH0KICAuZmlsZXMgLnJvdzpub3QoLmhl
YWQpe3BhZGRpbmctYmxvY2s6N3B4O3Jvdy1nYXA6MXB4fQogIC5yb3cgLmZpbGV7Zm9udC1zaXpl
OjE0LjVweDtsaW5lLWhlaWdodDoxLjJ9Cn0KQG1lZGlhKG1heC1oZWlnaHQ6NjIwcHgpewogIC5z
aGVsbHtwYWRkaW5nLWJvdHRvbTpjYWxjKDYwcHggKyBlbnYoc2FmZS1hcmVhLWluc2V0LWJvdHRv
bSkpfQogIC5maWxlcyAucm93Om5vdCguaGVhZCl7cGFkZGluZy1ibG9jazo1cHh9Cn0KQG1lZGlh
KG1pbi13aWR0aDo3MDBweCkgYW5kICg2NTBweCA8PSBoZWlnaHQgPD0gNzIwcHgpewogIC5zaGVs
bHtwYWRkaW5nLXRvcDoxOHB4O3BhZGRpbmctYm90dG9tOjE4cHh9CiAgLnBhZ2UtaGVhZGVye21h
cmdpbi1ib3R0b206MTRweH0KICBoMXtmb250LXNpemU6MzRweH0KICAucm93e21pbi1oZWlnaHQ6
NTZweH0KICAuaGVhZHttaW4taGVpZ2h0OjQwcHh9Cn0KLnN0YXR1cy1jYXJke2JvcmRlcjoxcHgg
c29saWQgdmFyKC0tb3V0bGluZSk7YmFja2dyb3VuZDp2YXIoLS1sb3cpO3BhZGRpbmc6MjRweDti
b3JkZXItcmFkaXVzOjI0cHh9Ci5zdGF0dXMtY2FyZC5va3tiYWNrZ3JvdW5kOnZhcigtLXN1Y2Nl
c3MpO2NvbG9yOnZhcigtLW9uLXN1Y2Nlc3MpfQouc3RhdHVzLWNhcmQuZXJyb3IsLmNoZWNrLmVy
cm9ye2JhY2tncm91bmQ6dmFyKC0tZXJyb3IpO2NvbG9yOnZhcigtLW9uLWVycm9yKX0KLnN0YXR1
cy10aXRsZXtmb250LXNpemU6MjJweDtmb250LXdlaWdodDo2NTA7bWFyZ2luLWJvdHRvbTo4cHh9
Ci5jaGVja3N7ZGlzcGxheTpncmlkO2dyaWQtdGVtcGxhdGUtY29sdW1uczpyZXBlYXQoNCxtaW5t
YXgoMCwxZnIpKTtnYXA6OHB4O21hcmdpbjoxNnB4IDB9Ci5jaGVja3twYWRkaW5nOjhweDtib3Jk
ZXItcmFkaXVzOjEycHg7Zm9udC1zaXplOjE1cHg7YmFja2dyb3VuZDp2YXIoLS1oaWdoKTtjb2xv
cjp2YXIoLS1pbmspfQouY2hlY2sgc21hbGx7ZGlzcGxheTpibG9jaztmb250LXNpemU6MTJweDtv
dmVyZmxvdy13cmFwOmFueXdoZXJlfQouc3RhdHVzLWFjdGlvbnN7ZGlzcGxheTpmbGV4O2FsaWdu
LWl0ZW1zOmNlbnRlcjtnYXA6MTZweH0KLnN1YnNjcmlwdGlvbi1tb2RpZmllZHttYXJnaW46MTBw
eCAwIDA7Zm9udC1zaXplOjEzcHg7Y29sb3I6dmFyKC0tbXV0ZWQpO3RleHQtYWxpZ246cmlnaHR9
CkBtZWRpYShtYXgtd2lkdGg6MTEwMHB4KSwgKGhlaWdodCA8IDY1MHB4KXsuY2hlY2tze2dyaWQt
dGVtcGxhdGUtY29sdW1uczpyZXBlYXQoMixtaW5tYXgoMCwxZnIpKX19CkBtZWRpYSh3aWR0aCA8
IDcwMHB4KSwgKGhlaWdodCA8IDY1MHB4KXsKICAuY2hlY2t7Zm9udC1zaXplOjEzLjVweH0uc3Rh
dHVzLWNhcmR7cGFkZGluZzoxOHB4IDIwcHg7Ym9yZGVyLXJhZGl1czoyMHB4fS5zdGF0dXMtdGl0
bGV7Zm9udC1zaXplOjE5cHh9Cn0KQG1lZGlhKG1heC1oZWlnaHQ6NDgwcHgpewogIC5tb2RhbHtw
YWRkaW5nOjEycHg7Z2FwOjhweH0ubW9kYWwtcXJ7d2lkdGg6bWluKDE2MHB4LDEwMCUpfQp9Cjwv
c3R5bGU+PC9oZWFkPjxib2R5PjxoZWFkZXIgY2xhc3M9InRvcGJhciI+PGEgY2xhc3M9ImJyYW5k
IiBocmVmPSIuLyI+PGltZyBzcmM9ImZhdmljb24uc3ZnIiBhbHQ9IlNpbmctYm94Ij48c3Bhbj5B
R1M8L3NwYW4+PC9hPjxkaXYgY2xhc3M9InRvcGJhci1hY3Rpb25zIj48YnV0dG9uIGNsYXNzPSJ0
aGVtZS10b2dnbGUiIGlkPSJ0aGVtZS10b2dnbGUiIHR5cGU9ImJ1dHRvbiIgYXJpYS1sYWJlbD0i
RGFyayB0aGVtZSIgYXJpYS1wcmVzc2VkPSJmYWxzZSI+PHN2ZyBjbGFzcz0ibW9vbiIgdmlld0Jv
eD0iMCAwIDI0IDI0IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PHBhdGggZD0iTTIwLjggMTNBOSA5IDAg
MCAxIDExIDMuMiA5IDkgMCAxIDAgMjAuOCAxM1oiLz48L3N2Zz48c3ZnIGNsYXNzPSJzdW4iIHZp
ZXdCb3g9IjAgMCAyNCAyNCIgYXJpYS1oaWRkZW49InRydWUiPjxjaXJjbGUgY3g9IjEyIiBjeT0i
MTIiIHI9IjQiLz48cGF0aCBkPSJNMTIgMnYybTAgMTZ2Mk0yIDEyaDJtMTYgMGgyTTUgNWwxLjUg
MS41bTExIDExTDE5IDE5TTUgMTlsMS41LTEuNW0xMS0xMUwxOSA1Ii8+PC9zdmc+PC9idXR0b24+
PC9kaXY+PC9oZWFkZXI+CjxuYXYgY2xhc3M9InJhaWwiIGFyaWEtbGFiZWw9Ik5hdmlnYXRpb24i
PjxhIGNsYXNzPSJuYXYtaXRlbSIgaHJlZj0iI3N0YXR1cyIgZGF0YS12aWV3PSJzdGF0dXMiPjxz
dmcgdmlld0JveD0iMCAwIDI0IDI0IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PGNpcmNsZSBjeD0iMTIi
IGN5PSIxMiIgcj0iOSIvPjxwYXRoIGQ9Im03IDEyIDMgMyA3LTciLz48L3N2Zz48c3BhbiBkYXRh
LWkxOG49InN0YXR1cyI+PC9zcGFuPjwvYT48YSBjbGFzcz0ibmF2LWl0ZW0iIGhyZWY9IiNzdWJz
Y3JpcHRpb25zIiBkYXRhLXZpZXc9InN1YnNjcmlwdGlvbnMiPjxzdmcgdmlld0JveD0iMCAwIDI0
IDI0IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PHBhdGggZD0iTTQgN2g2bDIgMmg4djExSDRaIi8+PC9z
dmc+PHNwYW4gZGF0YS1pMThuPSJzdWJzY3JpcHRpb25zIj48L3NwYW4+PC9hPjxhIGNsYXNzPSJu
YXYtaXRlbSBsaWNlbnNlIiBocmVmPSJodHRwczovL3Jhdy5naXRodWJ1c2VyY29udGVudC5jb20v
RmlhdG5vcm0vQXJnby1TaW5nYm94L3JlZnMvaGVhZHMvbWFpbi9MSUNFTlNFIj48c3ZnIHZpZXdC
b3g9IjAgMCAyNCAyNCIgYXJpYS1oaWRkZW49InRydWUiPjxwYXRoIGQ9Ik02IDE0djhsNi0yIDYg
MnYtOCI+PC9wYXRoPjxjaXJjbGUgY3g9IjEyIiBjeT0iOSIgcj0iOCI+PC9jaXJjbGU+PGNpcmNs
ZSBjeD0iMTIiIGN5PSI5IiByPSIzLjUiIGZpbGw9ImN1cnJlbnRDb2xvciIgc3Ryb2tlPSJub25l
Ij48L2NpcmNsZT48L3N2Zz48c3BhbiBkYXRhLWkxOG49ImxpY2Vuc2UiPjwvc3Bhbj48L2E+PGEg
Y2xhc3M9Im5hdi1pdGVtIiBocmVmPSJodHRwczovL2dpdGh1Yi5jb20vRmlhdG5vcm0vQXJnby1T
aW5nYm94IiB0YXJnZXQ9Il9ibGFuayIgcmVsPSJub29wZW5lciBub3JlZmVycmVyIj48c3ZnIHZp
ZXdCb3g9IjAgMCAyNCAyNCIgYXJpYS1oaWRkZW49InRydWUiPjxwYXRoIGQ9Ik0xNSA0aDV2NU0y
MCA0TDEwIDE0TTE4IDEzdjdINFY2aDciLz48L3N2Zz5HaXRIdWI8L2E+PC9uYXY+CjxkaXYgY2xh
c3M9InNoZWxsIj48bWFpbj48c2VjdGlvbiBjbGFzcz0idmlldyIgaWQ9InN1YnNjcmlwdGlvbnMi
IGhpZGRlbj48aGVhZGVyIGNsYXNzPSJwYWdlLWhlYWRlciI+PGRpdj48cCBjbGFzcz0iZXllYnJv
dyI+QUdTPC9wPjxoMT5TdWJzY3JpcHRpb248L2gxPjwvZGl2PjxzcGFuIGNsYXNzPSJjaGlwIiBk
YXRhLWkxOG49ImNvdW50Ij48L3NwYW4+PC9oZWFkZXI+PGRpdiBjbGFzcz0iZmlsZXMiPjxkaXYg
Y2xhc3M9InJvdyBoZWFkIiBhcmlhLWhpZGRlbj0idHJ1ZSI+PHNwYW4gY2xhc3M9ImhlYWQtZmls
ZSIgZGF0YS1pMThuPSJmaWxlIj48L3NwYW4+PHNwYW4gZGF0YS1pMThuPSJmb3JtYXQiPjwvc3Bh
bj48c3BhbiBkYXRhLWkxOG49ImJ5dGVzIj48L3NwYW4+PHNwYW4gY2xhc3M9ImFjdGlvbi1oZWFk
Ij48c3Bhbj5RUjwvc3Bhbj48c3ZnIHZpZXdCb3g9IjAgMCAyNCAyNCIgYXJpYS1oaWRkZW49InRy
dWUiPjxyZWN0IHg9IjMiIHk9IjMiIHdpZHRoPSI3IiBoZWlnaHQ9IjciIHJ4PSIxIi8+PHJlY3Qg
eD0iMTQiIHk9IjMiIHdpZHRoPSI3IiBoZWlnaHQ9IjciIHJ4PSIxIi8+PHJlY3QgeD0iMyIgeT0i
MTQiIHdpZHRoPSI3IiBoZWlnaHQ9IjciIHJ4PSIxIi8+PHBhdGggZD0iTTE0IDE0aDN2M2gtM3pN
MjAgMTR2LjAxTTE3IDE3aDN2M2gtM3pNMTQgMjBoLjAxIi8+PC9zdmc+PC9zcGFuPjxzcGFuIGNs
YXNzPSJhY3Rpb24taGVhZCI+PHNwYW4gZGF0YS1pMThuPSJjb3B5Ij48L3NwYW4+PHN2ZyB2aWV3
Qm94PSIwIDAgMjQgMjQiIGFyaWEtaGlkZGVuPSJ0cnVlIj48cmVjdCB4PSI4IiB5PSI4IiB3aWR0
aD0iMTIiIGhlaWdodD0iMTMiIHJ4PSIyIi8+PHBhdGggZD0iTTE2IDhWM0gzdjEzaDUiLz48L3N2
Zz48L3NwYW4+PHNwYW4gY2xhc3M9ImFjdGlvbi1oZWFkIj48c3BhbiBkYXRhLWkxOG49Im9wZW5G
aWxlIj48L3NwYW4+PHN2ZyB2aWV3Qm94PSIwIDAgMjQgMjQiIGFyaWEtaGlkZGVuPSJ0cnVlIj48
cGF0aCBkPSJNMTMgMjFINFYzaDlsNSA1djVNMTMgM3Y1aDUiPjwvcGF0aD48cGF0aCBkPSJNMjEg
MTZoLTZ2Nk0xNSAxNmw3IDciPjwvcGF0aD48L3N2Zz48L3NwYW4+PHNwYW4gY2xhc3M9ImFjdGlv
bi1oZWFkIj48c3BhbiBkYXRhLWkxOG49ImRvd25sb2FkIj48L3NwYW4+PHN2ZyB2aWV3Qm94PSIw
IDAgMjQgMjQiIGFyaWEtaGlkZGVuPSJ0cnVlIj48cGF0aCBkPSJNMTIgM3YxMm0tNS01IDUgNSA1
LTVNNSAxN3Y0aDE0di00Ii8+PC9zdmc+PC9zcGFuPjwvZGl2PkBST1dTQDwvZGl2PjxwIGNsYXNz
PSJzdWJzY3JpcHRpb24tbW9kaWZpZWQiIEBNT0RJRklFRF9ISURERU5APk1vZGlmaWVkIMK3IDx0
aW1lPkBNT0RJRklFREA8L3RpbWU+PC9wPjwvc2VjdGlvbj4KPHNlY3Rpb24gY2xhc3M9InZpZXci
IGlkPSJzdGF0dXMiIGhpZGRlbj48aGVhZGVyIGNsYXNzPSJwYWdlLWhlYWRlciI+PGRpdj48cCBj
bGFzcz0iZXllYnJvdyI+QUdTPC9wPjxoMSBkYXRhLWkxOG49InN0YXR1cyI+PC9oMT48L2Rpdj48
L2hlYWRlcj48ZGl2IGNsYXNzPSJzdGF0dXMtY2FyZCIgaWQ9InN0YXR1cy1jYXJkIiByb2xlPSJz
dGF0dXMiIGFyaWEtbGl2ZT0icG9saXRlIj48cCBjbGFzcz0ic3RhdHVzLXRpdGxlIiBpZD0ic3Rh
dHVzLXRpdGxlIj48L3A+PHAgaWQ9InN0YXR1cy1kZXRhaWwiPjwvcD48L2Rpdj48ZGl2IGNsYXNz
PSJjaGVja3MiIGlkPSJjaGVja3MiPjwvZGl2PjxkaXYgY2xhc3M9InN0YXR1cy1hY3Rpb25zIj48
YnV0dG9uIGNsYXNzPSJidXR0b24iIGlkPSJyZWNoZWNrIiBkYXRhLWkxOG49InJlY2hlY2siPjwv
YnV0dG9uPjxzcGFuIGlkPSJjaGVja2VkLWF0Ij48L3NwYW4+PC9kaXY+PC9zZWN0aW9uPgo8bm9z
Y3JpcHQ+SmF2YVNjcmlwdCBpcyByZXF1aXJlZCBmb3Igc3RhdHVzIGNoZWNrcy48L25vc2NyaXB0
PjwvbWFpbj48L2Rpdj4KPGRpYWxvZyBjbGFzcz0ibW9kYWwiIGlkPSJxci1tb2RhbCIgYXJpYS1s
YWJlbGxlZGJ5PSJxci1tb2RhbC10aXRsZSI+CiAgPGgyIGNsYXNzPSJtb2RhbC10aXRsZSIgaWQ9
InFyLW1vZGFsLXRpdGxlIj5RUjwvaDI+CiAgPGRpdiBjbGFzcz0ibW9kYWwtcXIiPjxpbWcgaWQ9
InFyLW1vZGFsLWltZyIgYWx0PSJRUiBDb2RlIj48L2Rpdj4KICA8ZGl2IGNsYXNzPSJtb2RhbC11
cmwiIGlkPSJxci1tb2RhbC11cmwiPjwvZGl2PgogIDxkaXYgY2xhc3M9Im1vZGFsLWFjdGlvbnMi
PgogICAgPGJ1dHRvbiB0eXBlPSJidXR0b24iIGNsYXNzPSJpY29uLWJ0biIgaWQ9InFyLW1vZGFs
LWNvcHkiIHRpdGxlPSJDb3B5IiBhcmlhLWxhYmVsPSJDb3B5Ij48c3ZnIHZpZXdCb3g9IjAgMCAy
NCAyNCIgYXJpYS1oaWRkZW49InRydWUiPjxyZWN0IHg9IjgiIHk9IjgiIHdpZHRoPSIxMiIgaGVp
Z2h0PSIxMyIgcng9IjIiLz48cGF0aCBkPSJNMTYgOFYzSDN2MTNoNSIvPjwvc3ZnPjwvYnV0dG9u
PgogICAgPGZvcm0gbWV0aG9kPSJkaWFsb2ciPjxidXR0b24gY2xhc3M9Imljb24tYnRuIHNlY29u
ZGFyeSIgdGl0bGU9IkNsb3NlIiBhcmlhLWxhYmVsPSJDbG9zZSIgYXV0b2ZvY3VzPjxzdmcgdmll
d0JveD0iMCAwIDI0IDI0IiBhcmlhLWhpZGRlbj0idHJ1ZSI+PHBhdGggZD0ibTYgNiAxMiAxMk0x
OCA2IDYgMTgiLz48L3N2Zz48L2J1dHRvbj48L2Zvcm0+CiAgPC9kaXY+CiAgPHAgaWQ9InFyLWNv
cHktZmVlZGJhY2siIHJvbGU9InN0YXR1cyIgYXJpYS1saXZlPSJwb2xpdGUiIGhpZGRlbj48L3A+
CjwvZGlhbG9nPgo8ZGl2IGlkPSJjb3B5LWZlZWRiYWNrIiBjbGFzcz0idG9hc3QiIHJvbGU9InN0
YXR1cyIgYXJpYS1saXZlPSJwb2xpdGUiIGhpZGRlbj48L2Rpdj4KPHNjcmlwdD4KY29uc3QgbGFu
Zz1kb2N1bWVudC5kb2N1bWVudEVsZW1lbnQubGFuZy5zdGFydHNXaXRoKCdlbicpPydlbic6J3po
JzsKY29uc3Qgd29yZHM9e3poOntzdGF0dXM6J1N0YXR1cycsc3Vic2NyaXB0aW9uczonU3Vicycs
bGljZW5zZTonTGljZW5zZScsY291bnQ6J1ZMRVNTIMK3IFZNZXNzIMK3IFRyb2phbicsZmlsZTon
RmlsZScsZm9ybWF0OidGb3JtYXQnLGJ5dGVzOidTaXplJyxvcGVuRmlsZTonT3BlbicsZG93bmxv
YWQ6J0Rvd25sb2FkJyxjb3B5OidDb3B5Jyxjb3BpZWQ6J0NvcGllZCcsY29weUZhaWxlZDonQ29w
eSBmYWlsZWQnLGRhcmtUaGVtZTonRGFyayB0aGVtZScsbGlnaHRUaGVtZTonTGlnaHQgdGhlbWUn
LGFkYXB0aXZlOidBZGFwdGl2ZScsY2xpZW50OidCeSBjbGllbnQnLGNoZWNraW5nOifmraPlnKjm
o4Dmn6XorqLpmIXkuK3lv4MuLi4nLHJlYWR5OiforqLpmIXkuK3lv4Pov5DooYzmraPluLgnLGZh
aWxlZDon6K6i6ZiF5Lit5b+D5qOA5p+l5aSx6LSlJyxkZXRhaWw6J+W3suajgOafpeiuoumYheaW
h+S7tiwg5YWl5Y+j5ZKM6aG16Z2i6LWE5rqQLicsbGltaXRlZDon5q2k5qOA5p+l56Gu6K6k6K6i
6ZiF5Lit5b+D5Y+v6K6/6ZeuLCDkuI3ku6PooajoioLngrnov57mjqXmtYvor5UuJyxyZWNoZWNr
OidDaGVjayBhZ2FpbicsY2hlY2tlZDonQ2hlY2tlZCBhdCcsbG9hZGluZzon5q2j5Zyo5Yqg6L29
Li4uJ30sZW46e3N0YXR1czonU3RhdHVzJyxzdWJzY3JpcHRpb25zOidTdWJzJyxsaWNlbnNlOidM
aWNlbnNlJyxjb3VudDonVkxFU1MgwrcgVk1lc3MgwrcgVHJvamFuJyxmaWxlOidGaWxlJyxmb3Jt
YXQ6J0Zvcm1hdCcsYnl0ZXM6J1NpemUnLG9wZW5GaWxlOidPcGVuJyxkb3dubG9hZDonRG93bmxv
YWQnLGNvcHk6J0NvcHknLGNvcGllZDonQ29waWVkJyxjb3B5RmFpbGVkOidDb3B5IGZhaWxlZCcs
ZGFya1RoZW1lOidEYXJrIHRoZW1lJyxsaWdodFRoZW1lOidMaWdodCB0aGVtZScsYWRhcHRpdmU6
J0FkYXB0aXZlJyxjbGllbnQ6J0J5IGNsaWVudCcsY2hlY2tpbmc6J0NoZWNraW5nIHRoZSBzdWJz
Y3JpcHRpb24gY2VudGVyLi4uJyxyZWFkeTonU3Vic2NyaXB0aW9uIGNlbnRlciBpcyBydW5uaW5n
IHN1Y2Nlc3NmdWxseScsZmFpbGVkOidTdWJzY3JpcHRpb24gY2VudGVyIGNoZWNrIGZhaWxlZCcs
ZGV0YWlsOidTdWJzY3JpcHRpb24gZmlsZXMsIGVuZHBvaW50cyBhbmQgcGFnZSBhc3NldHMgY2hl
Y2tlZC4nLGxpbWl0ZWQ6J1RoaXMgdmVyaWZpZXMgc3Vic2NyaXB0aW9uIGFjY2Vzcywgbm90IHBy
b3h5IGNvbm5lY3Rpdml0eS4nLHJlY2hlY2s6J0NoZWNrIGFnYWluJyxjaGVja2VkOidDaGVja2Vk
IGF0Jyxsb2FkaW5nOidMb2FkaW5nLi4uJ319Owpjb25zdCB0PXdvcmRzW2xhbmddO2RvY3VtZW50
LnF1ZXJ5U2VsZWN0b3JBbGwoJ1tkYXRhLWJ5dGVzXScpLmZvckVhY2goZT0+e2NvbnN0IG49TnVt
YmVyKGUuZGF0YXNldC5ieXRlcyk7ZS50ZXh0Q29udGVudD1uPj0xMDAwP051bWJlcigobi8xMDAw
KS50b0ZpeGVkKDIpKSsnS0InOm4rJ0InfSk7ZG9jdW1lbnQucXVlcnlTZWxlY3RvckFsbCgnW2Rh
dGEtaTE4bl0nKS5mb3JFYWNoKGU9PmUudGV4dENvbnRlbnQ9dFtlLmRhdGFzZXQuaTE4bl0pO2Rv
Y3VtZW50LnF1ZXJ5U2VsZWN0b3IoJ25hdicpLmFyaWFMYWJlbD1sYW5nPT09J3poJz8n5a+86Iiq
JzonTmF2aWdhdGlvbic7ZG9jdW1lbnQucXVlcnlTZWxlY3RvckFsbCgnW2RhdGEtYWRhcHRpdmVd
JykuZm9yRWFjaChlPT5lLnRleHRDb250ZW50PXRbZS5kYXRhc2V0LmFkYXB0aXZlXSk7ZG9jdW1l
bnQucXVlcnlTZWxlY3RvckFsbCgnYVtkb3dubG9hZF0gc3ZnJykuZm9yRWFjaChlPT5lLnNldEF0
dHJpYnV0ZSgnYXJpYS1oaWRkZW4nLCd0cnVlJykpO2RvY3VtZW50LnF1ZXJ5U2VsZWN0b3JBbGwo
Jy5maWxlLW9wZW4nKS5mb3JFYWNoKGU9PntlLnNldEF0dHJpYnV0ZSgnYXJpYS1sYWJlbCcsdC5v
cGVuRmlsZSsnICcrZS5kYXRhc2V0LmZpbGUpO2UudGl0bGU9dC5vcGVuRmlsZX0pO2RvY3VtZW50
LnF1ZXJ5U2VsZWN0b3JBbGwoJy5maWxlLWRvd25sb2FkJykuZm9yRWFjaChlPT5lLnNldEF0dHJp
YnV0ZSgnYXJpYS1sYWJlbCcsdC5kb3dubG9hZCsnICcrZS5kYXRhc2V0LmZpbGUpKTsKY29uc3Qg
dGhlbWVCdXR0b249ZG9jdW1lbnQuZ2V0RWxlbWVudEJ5SWQoJ3RoZW1lLXRvZ2dsZScpOwpmdW5j
dGlvbiB1cGRhdGVUaGVtZUJ1dHRvbigpe2NvbnN0IGRhcms9ZG9jdW1lbnQuZG9jdW1lbnRFbGVt
ZW50LmRhdGFzZXQudGhlbWU9PT0nZGFyayc7dGhlbWVCdXR0b24uc2V0QXR0cmlidXRlKCdhcmlh
LXByZXNzZWQnLFN0cmluZyhkYXJrKSk7dGhlbWVCdXR0b24uc2V0QXR0cmlidXRlKCdhcmlhLWxh
YmVsJyxkYXJrP3QubGlnaHRUaGVtZTp0LmRhcmtUaGVtZSk7dGhlbWVCdXR0b24udGl0bGU9ZGFy
az90LmxpZ2h0VGhlbWU6dC5kYXJrVGhlbWV9CnVwZGF0ZVRoZW1lQnV0dG9uKCk7dGhlbWVCdXR0
b24uYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCgpPT57Y29uc3QgdGhlbWU9ZG9jdW1lbnQuZG9j
dW1lbnRFbGVtZW50LmRhdGFzZXQudGhlbWU9PT0nZGFyayc/J2xpZ2h0JzonZGFyayc7ZG9jdW1l
bnQuZG9jdW1lbnRFbGVtZW50LmRhdGFzZXQudGhlbWU9dGhlbWU7dHJ5e2xvY2FsU3RvcmFnZS5z
ZXRJdGVtKCdhZ3MtdGhlbWUnLHRoZW1lKX1jYXRjaHt9dXBkYXRlVGhlbWVCdXR0b24oKX0pOwoK
ZnVuY3Rpb24gY29weUZlZWRiYWNrKG1lc3NhZ2UsZXJyb3I9ZmFsc2UsZmVlZGJhY2tJZD0nY29w
eS1mZWVkYmFjaycpe2NvbnN0IHRvYXN0PWRvY3VtZW50LmdldEVsZW1lbnRCeUlkKGZlZWRiYWNr
SWQpO2NsZWFyVGltZW91dChOdW1iZXIodG9hc3QuZGF0YXNldC50aW1lcikpO3RvYXN0LnRleHRD
b250ZW50PW1lc3NhZ2U7dG9hc3QuY2xhc3NMaXN0LnRvZ2dsZSgnZXJyb3InLGVycm9yKTt0b2Fz
dC5oaWRkZW49ZmFsc2U7dG9hc3QuZGF0YXNldC50aW1lcj1zZXRUaW1lb3V0KCgpPT50b2FzdC5o
aWRkZW49dHJ1ZSwyNDAwKX0KYXN5bmMgZnVuY3Rpb24gY29weVN1YnNjcmlwdGlvbihidXR0b24s
IHVybCwgZmlsZSwgZmVlZGJhY2tJZCkgewogIGJ1dHRvbi5kaXNhYmxlZCA9IHRydWU7CiAgdHJ5
IHsKICAgIGlmIChuYXZpZ2F0b3IuY2xpcGJvYXJkICYmIHdpbmRvdy5pc1NlY3VyZUNvbnRleHQp
IHsKICAgICAgYXdhaXQgbmF2aWdhdG9yLmNsaXBib2FyZC53cml0ZVRleHQodXJsKTsKICAgIH0g
ZWxzZSB7CiAgICAgIGNvbnN0IGlucHV0ID0gZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgndGV4dGFy
ZWEnKTsKICAgICAgaW5wdXQudmFsdWUgPSB1cmw7CiAgICAgIGlucHV0LnN0eWxlLmNzc1RleHQg
PSAncG9zaXRpb246Zml4ZWQ7b3BhY2l0eTowO3BvaW50ZXItZXZlbnRzOm5vbmUnOwogICAgICAo
YnV0dG9uLmNsb3Nlc3QoJ2RpYWxvZycpIHx8IGRvY3VtZW50LmJvZHkpLmFwcGVuZChpbnB1dCk7
CiAgICAgIHRyeSB7CiAgICAgICAgaW5wdXQuc2VsZWN0KCk7CiAgICAgICAgaWYgKCFkb2N1bWVu
dC5leGVjQ29tbWFuZCgnY29weScpKSB0aHJvdyBFcnJvcignQ2xpcGJvYXJkIHVuYXZhaWxhYmxl
Jyk7CiAgICAgIH0gZmluYWxseSB7CiAgICAgICAgaW5wdXQucmVtb3ZlKCk7CiAgICAgICAgYnV0
dG9uLmRpc2FibGVkID0gZmFsc2U7CiAgICAgICAgYnV0dG9uLmZvY3VzKCk7CiAgICAgIH0KICAg
IH0KICAgIGNvcHlGZWVkYmFjayh0LmNvcGllZCArICcgwrcgJyArIGZpbGUsIGZhbHNlLCBmZWVk
YmFja0lkKTsKICB9IGNhdGNoIHsKICAgIGNvcHlGZWVkYmFjayh0LmNvcHlGYWlsZWQsIHRydWUs
IGZlZWRiYWNrSWQpOwogIH0gZmluYWxseSB7CiAgICBidXR0b24uZGlzYWJsZWQgPSBmYWxzZTsK
ICB9Cn0KZG9jdW1lbnQucXVlcnlTZWxlY3RvckFsbCgnLmZpbGUtY29weScpLmZvckVhY2goYnV0
dG9uID0+IHsKICBidXR0b24uc2V0QXR0cmlidXRlKCdhcmlhLWxhYmVsJywgdC5jb3B5ICsgJyAn
ICsgYnV0dG9uLmRhdGFzZXQuZmlsZSk7CiAgYnV0dG9uLmFkZEV2ZW50TGlzdGVuZXIoJ2NsaWNr
JywgKCkgPT4gY29weVN1YnNjcmlwdGlvbigKICAgIGJ1dHRvbiwgbmV3IFVSTChidXR0b24uZGF0
YXNldC5maWxlLCBkb2N1bWVudC5iYXNlVVJJKS5ocmVmLCBidXR0b24uZGF0YXNldC5maWxlKSk7
Cn0pOwpjb25zdCBxck1vZGFsID0gZG9jdW1lbnQuZ2V0RWxlbWVudEJ5SWQoJ3FyLW1vZGFsJyk7
CmNvbnN0IHFySW1hZ2UgPSBkb2N1bWVudC5nZXRFbGVtZW50QnlJZCgncXItbW9kYWwtaW1nJyk7
CmxldCBxclVybCwgcXJGaWxlOwpkb2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKCcuZmlsZS1xcicp
LmZvckVhY2goYnV0dG9uID0+IGJ1dHRvbi5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsICgpID0+
IHsKICBxckZpbGUgPSBidXR0b24uZGF0YXNldC5maWxlOwogIHFyVXJsID0gbmV3IFVSTChxckZp
bGUsIGRvY3VtZW50LmJhc2VVUkkpLmhyZWY7CiAgZG9jdW1lbnQuZ2V0RWxlbWVudEJ5SWQoJ3Fy
LW1vZGFsLXRpdGxlJykudGV4dENvbnRlbnQgPSBxckZpbGUudG9VcHBlckNhc2UoKSArICcgUVIn
OwogIGRvY3VtZW50LmdldEVsZW1lbnRCeUlkKCdxci1tb2RhbC11cmwnKS50ZXh0Q29udGVudCA9
IHFyVXJsOwogIHFySW1hZ2Uuc3JjID0gcXJGaWxlICsgJy1xci5zdmcnOwogIHFyTW9kYWwuc2hv
d01vZGFsKCk7Cn0pKTsKZG9jdW1lbnQuZ2V0RWxlbWVudEJ5SWQoJ3FyLW1vZGFsLWNvcHknKS5h
ZGRFdmVudExpc3RlbmVyKCdjbGljaycsIGV2ZW50ID0+IHsKICBjb3B5U3Vic2NyaXB0aW9uKGV2
ZW50LmN1cnJlbnRUYXJnZXQsIHFyVXJsLCBxckZpbGUsICdxci1jb3B5LWZlZWRiYWNrJyk7Cn0p
Owpxck1vZGFsLmFkZEV2ZW50TGlzdGVuZXIoJ2Nsb3NlJywgKCkgPT4gewogIGRvY3VtZW50Lmdl
dEVsZW1lbnRCeUlkKCdxci1jb3B5LWZlZWRiYWNrJykuaGlkZGVuID0gdHJ1ZTsKfSk7CnFyTW9k
YWwuYWRkRXZlbnRMaXN0ZW5lcignY2xpY2snLCBldmVudCA9PiB7CiAgaWYgKGV2ZW50LnRhcmdl
dCAhPT0gcXJNb2RhbCkgcmV0dXJuOwogIGNvbnN0IHtsZWZ0LCByaWdodCwgdG9wLCBib3R0b219
ID0gcXJNb2RhbC5nZXRCb3VuZGluZ0NsaWVudFJlY3QoKTsKICBpZiAoZXZlbnQuY2xpZW50WCA8
IGxlZnQgfHwgZXZlbnQuY2xpZW50WCA+IHJpZ2h0IHx8IGV2ZW50LmNsaWVudFkgPCB0b3AgfHwg
ZXZlbnQuY2xpZW50WSA+IGJvdHRvbSkgcXJNb2RhbC5jbG9zZSgpOwp9KTsKCmxldCBjaGVja1J1
bm5pbmc9ZmFsc2U7CmFzeW5jIGZ1bmN0aW9uIGNoZWNrU3RhdHVzKCl7aWYoY2hlY2tSdW5uaW5n
KXJldHVybjtjaGVja1J1bm5pbmc9dHJ1ZTtkb2N1bWVudC5nZXRFbGVtZW50QnlJZCgncmVjaGVj
aycpLmRpc2FibGVkPXRydWU7Y29uc3QgY2FyZD1kb2N1bWVudC5nZXRFbGVtZW50QnlJZCgnc3Rh
dHVzLWNhcmQnKTtjYXJkLmNsYXNzTmFtZT0nc3RhdHVzLWNhcmQnO2RvY3VtZW50LmdldEVsZW1l
bnRCeUlkKCdzdGF0dXMtdGl0bGUnKS50ZXh0Q29udGVudD10LmNoZWNraW5nO2RvY3VtZW50Lmdl
dEVsZW1lbnRCeUlkKCdzdGF0dXMtZGV0YWlsJykudGV4dENvbnRlbnQ9dC5saW1pdGVkO2NvbnN0
IHByb2Jlcz1bWydyYXcnLCdyYXcnXSxbJ2Jhc2U2NCcsJ2Jhc2U2NCddLFsnY2xhc2gnLCdjbGFz
aCddLFsnc2luZy1ib3gnLCdzaW5nLWJveCddLFsnYXV0bycsJ2F1dG8nXSxbJ0hUTUwnLCdpbmRl
eC5odG1sJ10sWydTVkcnLCdmYXZpY29uLnN2ZyddLFsnUVInLCdhdXRvLXFyLnN2ZyddXTtjb25z
dCByZXN1bHRzPWF3YWl0IFByb21pc2UuYWxsKHByb2Jlcy5tYXAoYXN5bmMoW2xhYmVsLHVybF0p
PT57dHJ5e2NvbnN0IHJlc3BvbnNlPWF3YWl0IGZldGNoKHVybCx7Y2FjaGU6J25vLXN0b3JlJyxz
aWduYWw6QWJvcnRTaWduYWwudGltZW91dCg4MDAwKX0pO2NvbnN0IGJvZHk9YXdhaXQgcmVzcG9u
c2UudGV4dCgpO2lmKCFyZXNwb25zZS5vayl0aHJvdyBFcnJvcignSFRUUCAnK3Jlc3BvbnNlLnN0
YXR1cyk7aWYoIWJvZHkudHJpbSgpKXRocm93IEVycm9yKCdFbXB0eSByZXNwb25zZScpO2lmKHVy
bD09PSdzaW5nLWJveCcpe2NvbnN0IGRhdGE9SlNPTi5wYXJzZShib2R5KTtpZighQXJyYXkuaXNB
cnJheShkYXRhLm91dGJvdW5kcyl8fCFkYXRhLm91dGJvdW5kcy5sZW5ndGgpdGhyb3cgRXJyb3Io
J0ludmFsaWQgb3V0Ym91bmRzJyl9aWYodXJsPT09J3JhdycmJiFib2R5LnRyaW0oKS5zcGxpdCgv
XHI/XG4vKS5ldmVyeShsaW5lPT4vXih2bGVzc3x2bWVzc3x0cm9qYW4pOlwvXC8vLnRlc3QobGlu
ZSkpKXRocm93IEVycm9yKCdJbnZhbGlkIFVSSScpO2lmKHVybD09PSdiYXNlNjQnKXtpZighL14o
dmxlc3N8dm1lc3N8dHJvamFuKTpcL1wvLy50ZXN0KGF0b2IoYm9keS50cmltKCkpKSl0aHJvdyBF
cnJvcignSW52YWxpZCBCYXNlNjQnKX1pZih1cmw9PT0nY2xhc2gnJiYhL15wcm94aWVzOi9tLnRl
c3QoYm9keSkpdGhyb3cgRXJyb3IoJ0ludmFsaWQgWUFNTCcpO2lmKHVybD09PSdhdXRvJyl7bGV0
IHZhbGlkPWZhbHNlO3RyeXt2YWxpZD0vXih2bGVzc3x2bWVzc3x0cm9qYW4pOlwvXC8vLnRlc3Qo
YXRvYihib2R5LnRyaW0oKSkpfWNhdGNoe31pZighdmFsaWQmJiEvXnByb3hpZXM6L20udGVzdChi
b2R5KSl7Y29uc3QgZGF0YT1KU09OLnBhcnNlKGJvZHkpO2lmKCFBcnJheS5pc0FycmF5KGRhdGEu
b3V0Ym91bmRzKXx8IWRhdGEub3V0Ym91bmRzLmxlbmd0aCl0aHJvdyBFcnJvcignSW52YWxpZCBz
dWJzY3JpcHRpb24nKX19aWYodXJsPT09J2luZGV4Lmh0bWwnJiYhYm9keS5pbmNsdWRlcygnZGF0
YS12aWV3PSJzdGF0dXMiJykpdGhyb3cgRXJyb3IoJ0ludmFsaWQgSFRNTCcpO2lmKHVybC5lbmRz
V2l0aCgnLnN2ZycpJiYhYm9keS5pbmNsdWRlcygnPHN2ZycpKXRocm93IEVycm9yKCdTVkcnKTty
ZXR1cm57bGFiZWwsb2s6dHJ1ZX19Y2F0Y2goZXJyb3Ipe3JldHVybntsYWJlbCxvazpmYWxzZSxy
ZWFzb246ZXJyb3IubmFtZT09PSdUaW1lb3V0RXJyb3InPydUaW1lb3V0JzplcnJvci5tZXNzYWdl
fHwnTmV0d29yayBlcnJvcid9fX0pKTtjb25zdCBvaz1yZXN1bHRzLmV2ZXJ5KHI9PnIub2spO2Nh
cmQuY2xhc3NMaXN0LmFkZChvaz8nb2snOidlcnJvcicpO2RvY3VtZW50LmdldEVsZW1lbnRCeUlk
KCdzdGF0dXMtdGl0bGUnKS50ZXh0Q29udGVudD1vaz90LnJlYWR5OnQuZmFpbGVkO2RvY3VtZW50
LmdldEVsZW1lbnRCeUlkKCdzdGF0dXMtZGV0YWlsJykudGV4dENvbnRlbnQ9dC5saW1pdGVkO2Rv
Y3VtZW50LmdldEVsZW1lbnRCeUlkKCdjaGVja3MnKS5yZXBsYWNlQ2hpbGRyZW4oLi4ucmVzdWx0
cy5tYXAocj0+e2NvbnN0IGU9ZG9jdW1lbnQuY3JlYXRlRWxlbWVudCgnZGl2Jyk7ZS5jbGFzc05h
bWU9J2NoZWNrJysoci5vaz8nJzonIGVycm9yJyk7ZS50ZXh0Q29udGVudD0oci5vaz8n4pyTICc6
J+KclyAnKStyLmxhYmVsO2lmKCFyLm9rKXtjb25zdCByZWFzb249ZG9jdW1lbnQuY3JlYXRlRWxl
bWVudCgnc21hbGwnKTtyZWFzb24udGV4dENvbnRlbnQ9ci5yZWFzb247ZS5hcHBlbmQocmVhc29u
KX1yZXR1cm4gZX0pKTtkb2N1bWVudC5nZXRFbGVtZW50QnlJZCgnY2hlY2tlZC1hdCcpLnRleHRD
b250ZW50PXQuY2hlY2tlZCsnIMK3ICcrbmV3IERhdGUoKS50b0xvY2FsZVRpbWVTdHJpbmcobGFu
Zz09PSd6aCc/J3poLUNOJzonZW4tR0InKTtjaGVja1J1bm5pbmc9ZmFsc2U7ZG9jdW1lbnQuZ2V0
RWxlbWVudEJ5SWQoJ3JlY2hlY2snKS5kaXNhYmxlZD1mYWxzZX0KZG9jdW1lbnQuZ2V0RWxlbWVu
dEJ5SWQoJ3JlY2hlY2snKS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsY2hlY2tTdGF0dXMpOwpm
dW5jdGlvbiBuYXZpZ2F0ZSgpe2NvbnN0IG5hbWU9WydzdGF0dXMnXS5pbmNsdWRlcyhsb2NhdGlv
bi5oYXNoLnNsaWNlKDEpKT9sb2NhdGlvbi5oYXNoLnNsaWNlKDEpOidzdWJzY3JpcHRpb25zJztk
b2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKCcudmlldycpLmZvckVhY2goZT0+ZS5oaWRkZW49ZS5p
ZCE9PW5hbWUpO2RvY3VtZW50LnF1ZXJ5U2VsZWN0b3JBbGwoJ1tkYXRhLXZpZXddJykuZm9yRWFj
aChlPT57Y29uc3QgYWN0aXZlPWUuZGF0YXNldC52aWV3PT09bmFtZTtlLmNsYXNzTGlzdC50b2dn
bGUoJ2FjdGl2ZScsYWN0aXZlKTtpZihhY3RpdmUpZS5zZXRBdHRyaWJ1dGUoJ2FyaWEtY3VycmVu
dCcsJ3BhZ2UnKTtlbHNlIGUucmVtb3ZlQXR0cmlidXRlKCdhcmlhLWN1cnJlbnQnKX0pO2lmKG5h
bWU9PT0nc3RhdHVzJyljaGVja1N0YXR1cygpfQpkb2N1bWVudC5xdWVyeVNlbGVjdG9yQWxsKCdb
ZGF0YS12aWV3XScpLmZvckVhY2goZT0+ZS5hZGRFdmVudExpc3RlbmVyKCdjbGljaycsZXZlbnQ9
PntldmVudC5wcmV2ZW50RGVmYXVsdCgpO2xvY2F0aW9uLmhhc2g9ZS5kYXRhc2V0LnZpZXd9KSk7
d2luZG93LmFkZEV2ZW50TGlzdGVuZXIoJ2hhc2hjaGFuZ2UnLG5hdmlnYXRlKTtuYXZpZ2F0ZSgp
Owo8L3NjcmlwdD48L2JvZHk+PC9odG1sPgo=
HTML
  )" || return 1
  modified_hidden=""
  modified="$(LC_ALL=C date -r "$SUB_FILE" '+%d %b %Y %H:%M:%S %Z' 2>/dev/null)" || modified_hidden=hidden
  rows="$(subscription_index_rows)" || return 1
  for language in zh en; do
    UI_LANGUAGE="$language"
    html="${template//@LANG@/$language}"
    html="${html//@UUID@/$UUID}"
    html="${html//@MODIFIED@/$modified}"
    html="${html//@MODIFIED_HIDDEN@/$modified_hidden}"
    html="${html//@ROWS@/$rows}"
    printf '%s\n' "$html" >"$stage/index.$language.html" || return 1
  done
  cp "$stage/index.$selected.html" "$panel_temp" || return 1
  # Exact user-supplied assets/singbox-icon.svg, embedded for single-file installs.
  base64 -d >"$icon_temp" <<'SVG' || return 1
PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjE0OCA5MCA3
MjggODIwIj4KICA8ZGVmcz4KICAgIDxsaW5lYXJHcmFkaWVudCBpZD0iYmcyNSIgeDE9IjAiIHkx
PSIwIiB4Mj0iMCIgeTI9IjEiPgogICAgICA8c3RvcCBvZmZzZXQ9IjAiIHN0b3AtY29sb3I9IiMy
NDJGMzciLz4KICAgICAgPHN0b3Agb2Zmc2V0PSIxIiBzdG9wLWNvbG9yPSIjMEQxMzE3Ii8+CiAg
ICA8L2xpbmVhckdyYWRpZW50PgogICAgPHJhZGlhbEdyYWRpZW50IGlkPSJzcG90MjUiIGN4PSIw
LjUiIGN5PSIwLjUiIHI9IjAuNSI+CiAgICAgIDxzdG9wIG9mZnNldD0iMCIgc3RvcC1jb2xvcj0i
IzQ2NTY1RiIgc3RvcC1vcGFjaXR5PSIwLjQ1Ii8+CiAgICAgIDxzdG9wIG9mZnNldD0iMSIgc3Rv
cC1jb2xvcj0iIzQ2NTY1RiIgc3RvcC1vcGFjaXR5PSIwIi8+CiAgICA8L3JhZGlhbEdyYWRpZW50
PgogICAgPGZpbHRlciBpZD0ic29mdDI1IiB4PSItNDAlIiB5PSItNDAlIiB3aWR0aD0iMTgwJSIg
aGVpZ2h0PSIxODAlIj4KICAgICAgPGZlR2F1c3NpYW5CbHVyIHN0ZERldmlhdGlvbj0iMTgiLz4K
ICAgIDwvZmlsdGVyPgogICAgPGxpbmVhckdyYWRpZW50IGlkPSJ0b3AyNSIgZ3JhZGllbnRVbml0
cz0idXNlclNwYWNlT25Vc2UiIHgxPSIzMzAiIHkxPSIzMjAiIHgyPSI3MDAiIHkyPSI0OTAiPgog
ICAgICA8c3RvcCBvZmZzZXQ9IjAiIHN0b3AtY29sb3I9IiM0NDU4NjMiLz4KICAgICAgPHN0b3Ag
b2Zmc2V0PSIxIiBzdG9wLWNvbG9yPSIjMzk0QzU3Ii8+CiAgICA8L2xpbmVhckdyYWRpZW50Pgog
ICAgPGxpbmVhckdyYWRpZW50IGlkPSJsZWZ0MjUiIGdyYWRpZW50VW5pdHM9InVzZXJTcGFjZU9u
VXNlIiB4MT0iMjY5LjUiIHkxPSI0ODAiIHgyPSI1MTIiIHkyPSI3MjAiPgogICAgICA8c3RvcCBv
ZmZzZXQ9IjAiIHN0b3AtY29sb3I9IiMyNjMyM0EiLz4KICAgICAgPHN0b3Agb2Zmc2V0PSIxIiBz
dG9wLWNvbG9yPSIjMUYyQTMxIi8+CiAgICA8L2xpbmVhckdyYWRpZW50PgogICAgPGxpbmVhckdy
YWRpZW50IGlkPSJyaWdodDI1IiBncmFkaWVudFVuaXRzPSJ1c2VyU3BhY2VPblVzZSIgeDE9IjUx
MiIgeTE9IjY1MCIgeDI9Ijc1NC41IiB5Mj0iNTAwIj4KICAgICAgPHN0b3Agb2Zmc2V0PSIwIiBz
dG9wLWNvbG9yPSIjMzA0MDRBIi8+CiAgICAgIDxzdG9wIG9mZnNldD0iMSIgc3RvcC1jb2xvcj0i
IzM3NDg1NCIvPgogICAgPC9saW5lYXJHcmFkaWVudD4KICAgIDxmaWx0ZXIgaWQ9ImdyYWluMjUi
IHg9IjAiIHk9IjAiIHdpZHRoPSIyODAiIGhlaWdodD0iMjgwIiBmaWx0ZXJVbml0cz0idXNlclNw
YWNlT25Vc2UiPgogICAgICA8ZmVUdXJidWxlbmNlIHR5cGU9ImZyYWN0YWxOb2lzZSIgYmFzZUZy
ZXF1ZW5jeT0iMC4yMiIgbnVtT2N0YXZlcz0iNCIgc2VlZD0iMTciIHJlc3VsdD0ibiIvPgogICAg
ICA8ZmVDb2xvck1hdHJpeCBpbj0ibiIgdHlwZT0ibWF0cml4IiB2YWx1ZXM9IjAgMCAwIDAgMSAg
MCAwIDAgMCAxICAwIDAgMCAwIDEgIDAuNDUgMCAwIDAgLTAuMSIvPgogICAgPC9maWx0ZXI+CiAg
ICA8ZmlsdGVyIGlkPSJncmFpbkQyNSIgeD0iMCIgeT0iMCIgd2lkdGg9IjI4MCIgaGVpZ2h0PSIy
ODAiIGZpbHRlclVuaXRzPSJ1c2VyU3BhY2VPblVzZSI+CiAgICAgIDxmZVR1cmJ1bGVuY2UgdHlw
ZT0iZnJhY3RhbE5vaXNlIiBiYXNlRnJlcXVlbmN5PSIwLjI4IiBudW1PY3RhdmVzPSI0IiBzZWVk
PSI0MSIgcmVzdWx0PSJuIi8+CiAgICAgIDxmZUNvbG9yTWF0cml4IGluPSJuIiB0eXBlPSJtYXRy
aXgiIHZhbHVlcz0iMCAwIDAgMCAwLjAyICAwIDAgMCAwIDAuMDUgIDAgMCAwIDAgMC4wNyAgMC40
NSAwIDAgMCAtMC4xIi8+CiAgICA8L2ZpbHRlcj4KICAgIDxjbGlwUGF0aCBpZD0iY2xpcFRvcEQi
PjxwYXRoIGQ9Ik01MTIgMjYyIDc1NC41IDQwMiA1MTIgNTQyIDI2OS41IDQwMloiLz48L2NsaXBQ
YXRoPgogICAgPGNsaXBQYXRoIGlkPSJjbGlwTGVmdEQiPjxwYXRoIGQ9Ik0yNjkuNSA0MDIgNTEy
IDU0MiA1MTIgODEyIDI2OS41IDY3MloiLz48L2NsaXBQYXRoPgogICAgPGNsaXBQYXRoIGlkPSJj
bGlwUmlnaHREIj48cGF0aCBkPSJNNTEyIDU0MiA3NTQuNSA0MDIgNzU0LjUgNjcyIDUxMiA4MTJa
Ii8+PC9jbGlwUGF0aD4KICA8L2RlZnM+CiAgPGcgdHJhbnNmb3JtPSJ0cmFuc2xhdGUoLTIyNS4y
OCAtMjczLjI4KSBzY2FsZSgxLjQ0KSI+CjwhLS0gZGVlcCBjYXJkYm9hcmQgZmFjZXMgLS0+CiAg
PHBhdGggZD0iTTUxMiAyNjIgNzU0LjUgNDAyIDUxMiA1NDIgMjY5LjUgNDAyWiIgZmlsbD0idXJs
KCN0b3AyNSkiLz4KICA8cGF0aCBkPSJNMjY5LjUgNDAyIDUxMiA1NDIgNTEyIDgxMiAyNjkuNSA2
NzJaIiBmaWxsPSJ1cmwoI2xlZnQyNSkiLz4KICA8cGF0aCBkPSJNNTEyIDU0MiA3NTQuNSA0MDIg
NzU0LjUgNjcyIDUxMiA4MTJaIiBmaWxsPSJ1cmwoI3JpZ2h0MjUpIi8+CgogIDwhLS0gcGFwZXIg
Z3JhaW4sIGZvcmVzaG9ydGVuZWQgcGVyIGZhY2UgLS0+CiAgPGcgY2xpcC1wYXRoPSJ1cmwoI2Ns
aXBUb3BEKSI+PGcgdHJhbnNmb3JtPSJtYXRyaXgoMC44NjYgMC41IDAuODY2IC0wLjUgMjY5LjUg
NDAyKSI+CiAgICA8cmVjdCB3aWR0aD0iMjgwIiBoZWlnaHQ9IjI4MCIgZmlsdGVyPSJ1cmwoI2dy
YWluMjUpIiBvcGFjaXR5PSIwLjMwIi8+CiAgICA8cmVjdCB3aWR0aD0iMjgwIiBoZWlnaHQ9IjI4
MCIgZmlsdGVyPSJ1cmwoI2dyYWluRDI1KSIgb3BhY2l0eT0iMC4zOCIvPgogIDwvZz48L2c+CiAg
PGcgY2xpcC1wYXRoPSJ1cmwoI2NsaXBMZWZ0RCkiPjxnIHRyYW5zZm9ybT0ibWF0cml4KDAuODY2
IDAuNSAwIDAuOTY0MjggMjY5LjUgNDAyKSI+CiAgICA8cmVjdCB3aWR0aD0iMjgwIiBoZWlnaHQ9
IjI4MCIgZmlsdGVyPSJ1cmwoI2dyYWluMjUpIiBvcGFjaXR5PSIwLjIwIi8+CiAgICA8cmVjdCB3
aWR0aD0iMjgwIiBoZWlnaHQ9IjI4MCIgZmlsdGVyPSJ1cmwoI2dyYWluRDI1KSIgb3BhY2l0eT0i
MC4zNCIvPgogIDwvZz48L2c+CiAgPGcgY2xpcC1wYXRoPSJ1cmwoI2NsaXBSaWdodEQpIj48ZyB0
cmFuc2Zvcm09Im1hdHJpeCgwLjg2NiAtMC41IDAgMC45NjQyOCA1MTIgNTQyKSI+CiAgICA8cmVj
dCB3aWR0aD0iMjgwIiBoZWlnaHQ9IjI4MCIgZmlsdGVyPSJ1cmwoI2dyYWluMjUpIiBvcGFjaXR5
PSIwLjI1Ii8+CiAgICA8cmVjdCB3aWR0aD0iMjgwIiBoZWlnaHQ9IjI4MCIgZmlsdGVyPSJ1cmwo
I2dyYWluRDI1KSIgb3BhY2l0eT0iMC4zNCIvPgogIDwvZz48L2c+CgogIDwhLS0gbGlkIGZsYXAg
c2VhbTogdHdvIGxpZCBoYWx2ZXMsIHBhcGVyLWVkZ2UgY2F0Y2hsaWdodCAtLT4KICA8cGF0aCBk
PSJNMzkwLjc1IDQ3MiA2MzMuMjUgMzMyIiBzdHJva2U9IiMxNDFFMjQiIHN0cm9rZS13aWR0aD0i
NCIgZmlsbD0ibm9uZSIgb3BhY2l0eT0iMC45Ii8+CiAgPHBhdGggZD0iTTM5MC43NSA0NzIgNjMz
LjI1IDMzMiIgc3Ryb2tlPSIjNkU4Nzk0IiBzdHJva2Utd2lkdGg9IjIiIGZpbGw9Im5vbmUiIG9w
YWNpdHk9IjAuNyIgdHJhbnNmb3JtPSJ0cmFuc2xhdGUoMCAtMykiLz4KCiAgPCEtLSBzb2Z0IGFt
YmllbnQgb2NjbHVzaW9uIGF0IGp1bmN0aW9ucyAtLT4KICA8cGF0aCBkPSJNMjY5LjUgNDAyIDUx
MiA1NDIiIHN0cm9rZT0iIzBCMTQxQSIgc3Ryb2tlLXdpZHRoPSIxMCIgb3BhY2l0eT0iMC4yOCIg
ZmlsdGVyPSJ1cmwoI3NvZnQyNSkiIGZpbGw9Im5vbmUiLz4KICA8cGF0aCBkPSJNNTEyIDU0MiA3
NTQuNSA0MDIiIHN0cm9rZT0iIzBCMTQxQSIgc3Ryb2tlLXdpZHRoPSIxMCIgb3BhY2l0eT0iMC4y
MiIgZmlsdGVyPSJ1cmwoI3NvZnQyNSkiIGZpbGw9Im5vbmUiLz4KICA8cGF0aCBkPSJNNTEyIDU0
MiA1MTIgODEyIiBzdHJva2U9IiMwNjBEMTEiIHN0cm9rZS13aWR0aD0iOSIgb3BhY2l0eT0iMC4z
MCIgZmlsdGVyPSJ1cmwoI3NvZnQyNSkiIGZpbGw9Im5vbmUiLz4KCiAgPCEtLSBwYXBlci1lZGdl
IGhpZ2hsaWdodHMgb24gdGhlIHRvcCBlZGdlcyAtLT4KICA8cGF0aCBkPSJNNTEyIDI2MiA3NTQu
NSA0MDIiIHN0cm9rZT0iIzY2ODA4RCIgc3Ryb2tlLXdpZHRoPSIyLjUiIGZpbGw9Im5vbmUiLz4K
ICA8cGF0aCBkPSJNNTEyIDI2MiAyNjkuNSA0MDIiIHN0cm9rZT0iIzVBNzM3RiIgc3Ryb2tlLXdp
ZHRoPSIyLjUiIGZpbGw9Im5vbmUiLz4KICA8cGF0aCBkPSJNMjY5LjUgNDAyIDUxMiA1NDIgNzU0
LjUgNDAyIiBzdHJva2U9IiM0RTY3NzMiIHN0cm9rZS13aWR0aD0iMiIgZmlsbD0ibm9uZSIgb3Bh
Y2l0eT0iMC45Ii8+CiAgPHBhdGggZD0iTTUxMiA1NDIgNTEyIDgxMiIgc3Ryb2tlPSIjNDQ1OTYz
IiBzdHJva2Utd2lkdGg9IjIiIGZpbGw9Im5vbmUiIG9wYWNpdHk9IjAuOSIvPgoKICA8IS0tIG9y
aWdpbmFsIHR3by10b25lIHRhcGUsIGFsaWduZWQgdGFpbHMgLS0+CiAgPHBhdGggZD0iTTM1Ni44
IDM1MS42IDM5MC43NSAzMzIgNjMzLjI1IDQ3MiA1OTkuMyA0OTEuNloiIGZpbGw9IiM5OUFBQjUi
Lz4KICA8cGF0aCBkPSJNMzkwLjc1IDMzMiA0MjQuNyAzMTIuNCA2NjcuMiA0NTIuNCA2MzMuMjUg
NDcyWiIgZmlsbD0iI0UxRThFRCIvPgogIDxwYXRoIGQ9Ik01OTkuMyA0OTEuNiA2MzMuMjUgNDcy
IDYzMy4yNSA1OTIgNTk5LjMgNjExLjZaIiBmaWxsPSIjODI5NkExIi8+CiAgPHBhdGggZD0iTTYz
My4yNSA0NzIgNjY3LjIgNDUyLjQgNjY3LjIgNTcyLjQgNjMzLjI1IDU5MloiIGZpbGw9IiNDQ0Q2
REQiLz4KICA8IS0tIHRhcGUgc29mdCBzaGFkb3cgb250byB0aGUgcGFwZXIgLS0+CiAgPHBhdGgg
ZD0iTTM2MCAzNTggNjAyLjUgNDk4IiBzdHJva2U9IiMwMDAwMDAiIG9wYWNpdHk9IjAuMjUiIHN0
cm9rZS13aWR0aD0iNyIgZmlsdGVyPSJ1cmwoI3NvZnQyNSkiIGZpbGw9Im5vbmUiLz4KICA8L2c+
Cjwvc3ZnPgo=
SVG
  chmod 644 "$stage"/* || return 1
  for html in index.zh.html index.en.html favicon.svg index.html; do
    mv -f "$stage/$html" "$SUBSCRIPTION_DIR/$html" || return 1
  done
)

generate_subscription_qr() {
  local route
  for route in raw auto base64 clash sing-box; do
    qrencode -t SVG -o "$SUBSCRIPTION_DIR/subscription.$route.svg" "https://${ARGO_DOMAIN}/${UUID}/$route" || return 1
  done
}

write_nginx_config() (
  local tag protocol path port socks
  ensure_nodes_config
  validate_environment
  validate_nodes_config
  local staged
  staged="$(mktemp "${NGINX_CONFIG}.XXXXXX")" || return 1
  trap 'rm -f -- "$staged"' EXIT
  cat >"$staged" <<EOF || return 1
map \$http_upgrade \$ags_ws_connection {
    default "";
    ~*^websocket$ upgrade;
}

map \$http_user_agent \$ags_subscription_file {
    default ${SUB_BASE64_FILE};
    ~*shadowrocket ${SUBSCRIPTION_DIR}/subscription.shadowrocket;
    ~*(v2rayn|neko|throne|karing|hiddify|streisand|loon|quantumult|surge|egern|v2box|foxray|kitsunebi) ${SUB_BASE64_FILE};
    ~*(clash|mihomo|stash|nyanpasu|surfboard) ${SUB_CLASH_FILE};
    ~*(sing-box|singbox|sfi|sfa|sfm) ${SUB_SING_BOX_FILE};
}

server {
    listen 127.0.0.1:${ORIGIN_PORT};
    server_name ${ARGO_DOMAIN};
    proxy_http_version 1.1;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$ags_ws_connection;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header Host \$host;
    proxy_redirect off;
    proxy_buffering off;
    proxy_read_timeout 1h;
    proxy_send_timeout 1h;

EOF
  while read_node tag protocol path port socks; do
    cat >>"$staged" <<EOF || return 1
    location = ${path} {
        if (\$ags_ws_connection = "") { return 404; }
        proxy_pass http://127.0.0.1:${port};
    }
EOF
  done <"$NODES_CONFIG"
  cat >>"$staged" <<EOF || return 1
    location = /${UUID} {
        return 302 /${UUID}/;
    }
    location = /${UUID}/ {
        alias ${SUBSCRIPTION_DIR}/;
        index index.html;
    }
    location = /${UUID}/index.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.html;
    }
    location = /${UUID}/index.zh.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.zh.html;
    }
    location = /${UUID}/index.en.html {
        default_type text/html;
        alias ${SUBSCRIPTION_DIR}/index.en.html;
    }
    location = /${UUID}/favicon.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/favicon.svg;
    }
    location = /${UUID}/auto-qr.svg {
        default_type image/svg+xml;
        alias ${SUB_AUTO_QR_FILE};
    }
EOF
  local route file media_type
  for route in raw base64 clash sing-box; do
    cat >>"$staged" <<EOF || return 1
    location = /${UUID}/$route-qr.svg {
        default_type image/svg+xml;
        alias ${SUBSCRIPTION_DIR}/subscription.$route.svg;
    }
EOF
  done
  local extension
  while IFS='|' read -r route file media_type; do
    case "$route" in clash) extension=.yaml ;; sing-box) extension=.json ;; raw|base64) extension=.txt ;; auto) extension="" ;; esac
    cat >>"$staged" <<EOF || return 1
    location = /${UUID}/$route {
        default_type $media_type;
        add_header Profile-Title "base64:QXJnby1TaW5nYm94";
        add_header Profile-Update-Interval 24;
        add_header Content-Disposition 'inline; filename="$PROJECT_NAME$extension"';
        add_header Vary User-Agent;
        add_header Cache-Control "private, no-store";
        alias $file;
    }
EOF
  done <<EOF
auto|\$ags_subscription_file|text/plain
raw|${SUB_FILE}|text/plain
base64|${SUB_BASE64_FILE}|text/plain
clash|${SUB_CLASH_FILE}|text/yaml
sing-box|${SUB_SING_BOX_FILE}|text/plain
EOF
  cat >>"$staged" <<EOF || return 1
    location / { return 404; }
}
EOF
  chmod 644 "$staged" && mv -f -- "$staged" "$NGINX_CONFIG" || return 1
  nginx -t
)

write_unit_file() (
  local target="$1" candidate
  candidate="$(mktemp "${target}.XXXXXX")" || return 1
  trap 'rm -f -- "$candidate"' EXIT
  cat >"$candidate" || return 1
  if cmp -s -- "$candidate" "$target"; then
    chmod 600 "$target"
  else
    chmod 600 "$candidate" && mv -f -- "$candidate" "$target"
  fi
)

write_services() {
  write_unit_file "/etc/systemd/system/${CORE_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Singbox Sing-box core
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=${WORK_DIR}
ExecStart=${BIN_DIR}/sing-box run -c ${SING_BOX_CONFIG}
ExecReload=/bin/kill -HUP \$MAINPID
ExecStop=-${LOCAL_SCRIPT} --traffic-collect
Restart=on-failure
RestartSec=10
LimitNOFILE=infinity
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

  write_unit_file "/etc/systemd/system/${ARGO_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Singbox Cloudflare 固定隧道
After=network-online.target nginx.service
Wants=network-online.target

[Service]
Type=simple
ExecStart=${BIN_DIR}/cloudflared tunnel --edge-ip-version auto --no-autoupdate run --token ${ARGO_TOKEN}
Restart=on-failure
RestartSec=5
NoNewPrivileges=true

[Install]
WantedBy=multi-user.target
EOF

  write_unit_file "/etc/systemd/system/${TRAFFIC_SERVICE}.service" <<EOF || return 1
[Unit]
Description=Argo-Singbox 流量统计采集
After=${CORE_SERVICE}.service

[Service]
Type=oneshot
User=root
ExecStart=-${LOCAL_SCRIPT} --traffic-collect
NoNewPrivileges=true
EOF

  write_unit_file "/etc/systemd/system/${TRAFFIC_TIMER}.timer" <<EOF || return 1
[Unit]
Description=Argo-Singbox 流量统计定时器

[Timer]
OnCalendar=minutely
AccuracySec=10s
Persistent=true
Unit=${TRAFFIC_SERVICE}.service

[Install]
WantedBy=timers.target
EOF
}

ensure_traffic_database() {
  command -v sqlite3 >/dev/null 2>&1 || return 1
  ensure_project_layout
  sqlite3 "$TRAFFIC_DB" >/dev/null <<'SQL'
PRAGMA journal_mode=WAL;
PRAGMA synchronous=NORMAL;
CREATE TABLE IF NOT EXISTS meta (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS global_totals (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  uplink INTEGER NOT NULL DEFAULT 0 CHECK (uplink >= 0),
  downlink INTEGER NOT NULL DEFAULT 0 CHECK (downlink >= 0),
  updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS global_baseline (
  id INTEGER PRIMARY KEY CHECK (id = 1),
  process_token TEXT NOT NULL,
  upload_total INTEGER NOT NULL CHECK (upload_total >= 0),
  download_total INTEGER NOT NULL CHECK (download_total >= 0),
  updated_at TEXT NOT NULL
);
INSERT INTO meta(key, value) VALUES('started_at', datetime('now', 'localtime'))
  ON CONFLICT(key) DO NOTHING;
SQL
  chmod 600 "$TRAFFIC_DB"
}

traffic_collect() (
  local pid start_time process_token stats_json actual_binary api_address
  local candidate query_output upload_total download_total seen_candidates=""
  load_env
  traffic_collect_fail() {
    printf '%s\n' "$1" >"$TRAFFIC_ERROR_FILE" 2>/dev/null || true
    chmod 600 "$TRAFFIC_ERROR_FILE" 2>/dev/null || true
    exit 1
  }
  valid_port "$STATS_API_PORT" || traffic_collect_fail "统计 API 端口无效."
  command -v jq >/dev/null 2>&1 || traffic_collect_fail "系统缺少 jq."
  command -v curl >/dev/null 2>&1 || traffic_collect_fail "系统缺少 curl."
  ensure_traffic_database || traffic_collect_fail "无法初始化 SQLite 流量账本."
  exec 9>"${DATA_DIR}/traffic.lock"
  flock -w 10 9 || traffic_collect_fail "流量账本正忙."
  chmod 600 "${DATA_DIR}/traffic.lock"

  pid="$(systemctl show "$CORE_SERVICE" -p MainPID --value 2>/dev/null || true)"
  [[ "$pid" =~ ^[1-9][0-9]*$ && -r "/proc/${pid}/stat" ]] ||
    traffic_collect_fail "Sing-box Core 未运行或无法读取进程信息"
  actual_binary="$(readlink -f "/proc/${pid}/exe" 2>/dev/null || true)"
  actual_binary="${actual_binary% (deleted)}"
  [[ "${actual_binary##*/}" == "sing-box" ]] || traffic_collect_fail "当前运行进程不是 Sing-box."
  start_time="$(awk '{print $22}' "/proc/${pid}/stat" 2>/dev/null || true)"
  [[ "$start_time" =~ ^[0-9]+$ ]] || traffic_collect_fail "无法读取 Sing-box Core 启动标识"
  process_token="${pid}:${start_time}"

  api_address="$(jq -r '.experimental.clash_api.external_controller // empty' "$SING_BOX_CONFIG" 2>/dev/null || true)"
  stats_json=""
  while IFS= read -r candidate; do
    [[ "$candidate" =~ ^127\.0\.0\.1:[1-9][0-9]*$ ]] || continue
    [[ "$seen_candidates" == *"|${candidate}|"* ]] && continue
    seen_candidates+="|${candidate}|"
    if query_output="$(curl -fsS --noproxy '*' --connect-timeout 2 --max-time 10 "http://${candidate}/connections" 2>/dev/null |
      jq --stream -nr '
        reduce inputs as $item ({};
          if ($item | length) == 2 and ($item[0] | length) == 1 and
             ($item[0][0] == "uploadTotal" or $item[0][0] == "downloadTotal")
          then .[$item[0][0]] = $item[1] else . end) |
        select(all(.uploadTotal, .downloadTotal;
          type == "number" and . >= 0 and . <= 9007199254740991 and . == floor)) |
        [.uploadTotal, .downloadTotal] | @tsv' 2>/dev/null)" && [[ -n "$query_output" ]]; then
      stats_json="$query_output"
      break
    fi
  done < <(
    printf '%s\n' "$api_address" "127.0.0.1:${STATS_API_PORT}"
  )
  [[ -n "$stats_json" ]] || traffic_collect_fail "Clash API 无响应, 请检查当前核心配置与监听端口."
  read -r upload_total download_total <<<"$stats_json"
  [[ "$upload_total" =~ ^[0-9]+$ && "$download_total" =~ ^[0-9]+$ ]] ||
    traffic_collect_fail "Clash API 返回了无法解析的全局计数."

  sqlite3 -batch -bail "$TRAFFIC_DB" >/dev/null <<SQL || traffic_collect_fail "写入 SQLite 流量账本失败."
BEGIN IMMEDIATE;
INSERT INTO global_totals(id, uplink, downlink, updated_at)
SELECT current.id,
  current.upload - coalesce(b.upload_total, 0),
  current.download - coalesce(b.download_total, 0),
  datetime('now', 'localtime')
FROM (SELECT 1 AS id, ${upload_total} AS upload, ${download_total} AS download) AS current
LEFT JOIN global_baseline AS b ON b.id = current.id AND b.process_token = '${process_token}'
  AND b.upload_total <= current.upload AND b.download_total <= current.download
WHERE current.id = 1
ON CONFLICT(id) DO UPDATE SET
  uplink = global_totals.uplink + excluded.uplink,
  downlink = global_totals.downlink + excluded.downlink,
  updated_at = excluded.updated_at;
INSERT INTO global_baseline(id, process_token, upload_total, download_total, updated_at)
VALUES(1, '${process_token}', ${upload_total}, ${download_total}, datetime('now', 'localtime'))
ON CONFLICT(id) DO UPDATE SET
  process_token = excluded.process_token,
  upload_total = excluded.upload_total,
  download_total = excluded.download_total,
  updated_at = excluded.updated_at;
INSERT INTO meta(key, value) VALUES('last_collect_at', datetime('now', 'localtime'))
ON CONFLICT(key) DO UPDATE SET value = excluded.value;
COMMIT;
SQL
  rm -f "$TRAFFIC_ERROR_FILE"
)

ensure_traffic_timer_running() {
  traffic_timer_running && return 0
  [[ -f "/etc/systemd/system/${TRAFFIC_SERVICE}.service" &&
    -f "/etc/systemd/system/${TRAFFIC_TIMER}.timer" ]] || return 1
  systemctl daemon-reload >/dev/null 2>&1 &&
    systemctl enable "${TRAFFIC_TIMER}.timer" >/dev/null 2>&1 &&
    systemctl restart "${TRAFFIC_TIMER}.timer" >/dev/null 2>&1 &&
    traffic_timer_running
}

traffic_reset() (
  local clear_baselines=0
  if systemctl is-active --quiet "$CORE_SERVICE"; then
    traffic_collect || die "当前核心的统计计数读取失败, 未重置历史数据."
  else
    clear_baselines=1
  fi
  ensure_traffic_database || die "缺少 SQLite, 无法重置流量统计."
  exec 9>"${DATA_DIR}/traffic.lock"
  flock -w 10 9 || die "流量数据库正忙, 请稍后重试."
  if ((clear_baselines)); then
    sqlite3 "$TRAFFIC_DB" "BEGIN IMMEDIATE; DELETE FROM global_totals; DELETE FROM global_baseline; INSERT INTO meta(key,value) VALUES('reset_at',datetime('now','localtime')) ON CONFLICT(key) DO UPDATE SET value=excluded.value; COMMIT;"
  else
    sqlite3 "$TRAFFIC_DB" "BEGIN IMMEDIATE; DELETE FROM global_totals; INSERT INTO meta(key,value) VALUES('reset_at',datetime('now','localtime')) ON CONFLICT(key) DO UPDATE SET value=excluded.value; COMMIT;"
  fi
)

format_traffic_bytes() {
  local bytes="${1:-0}"
  [[ "$bytes" =~ ^[0-9]+$ ]] || bytes=0
  LC_ALL=C awk -v bytes="$bytes" 'BEGIN {
    split("B KiB MiB GiB TiB PiB EiB", units, " ")
    value = bytes + 0
    unit = 1
    while (unit < 7 && value >= 1024) { value /= 1024; unit++ }
    if (unit == 1) printf "%.0f B", value
    else printf "%.1f %s", value, units[unit]
  }'
}

read_traffic_totals() {
  local values=""
  if command -v sqlite3 >/dev/null 2>&1 && [[ -f "$TRAFFIC_DB" ]]; then
    values="$(sqlite3 -separator '|' "$TRAFFIC_DB" \
      "SELECT uplink,downlink FROM global_totals WHERE id=1;" 2>/dev/null || true)"
  fi
  [[ "$values" =~ ^[0-9]+\|[0-9]+$ ]] || values="0|0"
  printf '%s' "$values"
}

runtime_memory_usage() {
  local unit roots pids pid rss status_key status_value total=0 readable=0 incomplete=0 proc="${PROC_ROOT:-/proc}"
  roots="$({
    printf '%s\n' "$$"
    for unit in nginx "$CORE_SERVICE" "$ARGO_SERVICE" "$TRAFFIC_SERVICE" warp-svc; do
      service_process_ids "$unit"
    done
  } | awk '/^[1-9][0-9]*$/ && !seen[$0]++')"
  # MainPID 回退也覆盖 Nginx worker, 采集器及管理脚本的子进程.
  pids="$(ps -eo pid=,ppid= 2>/dev/null | awk -v roots="$roots" '
    BEGIN {n=split(roots,a,"\n"); for(i=1;i<=n;i++) seen[a[i]]=1}
    {parent[$1]=$2}
    END {
      changed=1
      while(changed) {changed=0; for(p in parent) if(!seen[p] && seen[parent[p]]) {seen[p]=1; changed=1}}
      for(p in seen) if(seen[p] && p ~ /^[1-9][0-9]*$/) print p
    }' | sort -nu)"
  while IFS= read -r pid; do
    [[ -n "$pid" && -d "$proc/$pid" ]] || continue
    rss=""
    if [[ -r "$proc/$pid/status" ]]; then
      while read -r status_key status_value _; do
        [[ "$status_key" == VmRSS: ]] || continue
        rss="$status_value"
        break
      done <"$proc/$pid/status" 2>/dev/null || true
    fi
    if [[ "$rss" =~ ^[0-9]+$ ]]; then
      total=$((total + 10#$rss)); readable=$((readable + 1))
    else incomplete=1; fi
  done <<<"$pids"
  ((readable)) || { ui_printf '未知 · 进程内存不可读'; return; }
  format_traffic_bytes "$((total * 1024))"
  ((incomplete == 0)) || ui_printf ' · 部分进程不可读'
}

runtime_overview() {
  local totals upload download ipv4_details ipv6_details ip country asn isp
  detect_public_ips
  totals="$(read_traffic_totals)"
  IFS='|' read -r upload download <<<"$totals"
  if [[ "${1:-full}" == diagnostic ]]; then subsection "状态报告"; else subsection "运行状态"; fi
  if [[ "${1:-full}" != diagnostic ]]; then
    state_value "Argo Tunnel" "$(service_status "$ARGO_SERVICE")"
    state_value "Sing-box Core" "$(service_status "$CORE_SERVICE")"
    state_value "流量采集" "$(traffic_timer_status)"
    state_value "WARP 分流" "$(warp_status)"
    state_value "h2mux" "$(multiplex_status)"
    state_value "TCP Brutal" "$(tcp_brutal_status)"
  fi
  state_value "节点概览" "$(node_overview)"
  if [[ -n "${ARGO_DOMAIN:-}" ]]; then
    key_value "Argo 域名" "$ARGO_DOMAIN"
    endpoint_value "优选入口" "$SERVER" "$SERVER_PORT"
    key_value "Argo 回源" "127.0.0.1:${ORIGIN_PORT}"
  fi
  ipv4_details="$(public_ipv4_details 2>/dev/null || true)"
  if [[ -n "$ipv4_details" ]]; then
    IFS='|' read -r ip country asn isp <<<"$ipv4_details"
    ip_value "VPS IPv4" "$ip · $country · $asn · $isp"
  else
    ip_value "VPS IPv4" "$(public_ip_missing 4)"
  fi
  ipv6_details="$(public_ipv6_details 2>/dev/null || true)"
  if [[ -n "$ipv6_details" ]]; then
    IFS='|' read -r ip country asn isp <<<"$ipv6_details"
    ip_value "VPS IPv6" "$ip · $country · $asn · $isp"
  else
    ip_value "VPS IPv6" "$(public_ip_missing 6)"
  fi
  key_value "全局流量" "↑ $(format_traffic_bytes "$upload") · ↓ $(format_traffic_bytes "$download")"
  key_value "运行内存" "$(runtime_memory_usage)"
  component_version_value
}

traffic_table_header() {
  printf '  %s' "$C_BRIGHT_CYAN"
  pad_right "$(ui_text '范围')" 12
  printf '  '; pad_left "$(ui_text '上传')" 12
  printf '  '; pad_left "$(ui_text '下载')" 12
  printf '  '; pad_left "$(ui_text '合计')" 12
  printf '%s\n' "$C_RESET"
}

traffic_table_row() {
  local label up down total
  label="$(fit_text "$1" 12)"; up="$(format_traffic_bytes "$2")"
  down="$(format_traffic_bytes "$3")"
  total="$(LC_ALL=C awk -v up="$2" -v down="$3" 'BEGIN {printf "%.0f", up + down}')"
  total="$(format_traffic_bytes "$total")"
  printf '  %s%s%s  %s' "$C_BRIGHT_MAGENTA" "$label" "$C_RESET" "$C_BRIGHT_WHITE"
  pad_left "$up" 12; printf '  '; pad_left "$down" 12; printf '  '; pad_left "$total" 12
  printf '%s\n' "$C_RESET"
}

show_traffic_tables() {
  local values up down
  values="$(read_traffic_totals)"
  IFS='|' read -r up down <<<"$values"
  traffic_table_header
  traffic_table_row "全局流量" "$up" "$down"
}

traffic_statistics_menu() {
  local choice answer collected last_collect reset_at collect_error
  require_root
  [[ -f "$ENV_FILE" && -f "$NODES_CONFIG" ]] || die "${PROJECT_NAME} 尚未安装."
  command -v sqlite3 >/dev/null 2>&1 && command -v jq >/dev/null 2>&1 ||
    die "缺少 jq 或 sqlite3, 请执行项目安装更新依赖."
  ensure_traffic_timer_running || true
  load_env
  validate_nodes_config
  ensure_traffic_database || die "无法初始化流量数据库."
  collected=1
  traffic_collect || collected=0
  last_collect="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='last_collect_at';")"
  reset_at="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='reset_at';")"
  [[ -n "$reset_at" ]] || reset_at="$(sqlite3 "$TRAFFIC_DB" "SELECT value FROM meta WHERE key='started_at';")"
  brand "${PROJECT_NAME} · 流量统计" back
  subsection "统计状态"
  state_value "定时采集" "$(traffic_timer_status)"
  key_value "统计起点" "${reset_at:-未知}"
  key_value "最近采集" "${last_collect:-尚未采集}"
  ((collected)) || yellow "Clash API 暂不可读 · 当前显示 SQLite 累计值"
  if ((!collected)) && [[ -s "$TRAFFIC_ERROR_FILE" ]]; then
    collect_error="$(head -n 1 "$TRAFFIC_ERROR_FILE")"
    key_value "原因" "$collect_error"
  fi
  subsection "全局统计"
  show_traffic_tables
  section "统计操作"
  menu_item 1 "刷新统计"
  menu_item 2 "重置统计"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) traffic_collect && green "流量统计已刷新." ;;
    2)
      read_input "确认重置全部历史流量? [y/N]: " answer
      is_confirmed "$answer" || { yellow "已取消重置 · 统计数据未变更"; return 0; }
      traffic_reset
      green "流量统计已重置"
      ;;
    0) exit 0 ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

# Keep the generic URI for clients without a protocol-specific encoding.
write_client_links() {
  local uri_server="$1"
  local tag protocol path port socks raw auth cipher rocket=""
  while read_node tag protocol path port socks; do
    IFS= read -r raw <&3 || return 1
    tag="$(uri_encode "$tag")" || return 1
    case "$protocol" in
      vless|vmess)
        cipher=auto
        [[ "$protocol" != vmess ]] || cipher=aes-128-gcm
        auth="$(printf '%s:%s@%s:%s' "$cipher" "$UUID" "$uri_server" "$SERVER_PORT" | base64 -w0)" || return 1
        rocket+="$protocol://$auth?remarks=$tag&obfsParam=$ARGO_DOMAIN&path=$path?ed=2560&obfs=websocket&tls=1&peer=$ARGO_DOMAIN&mux=$MULTIPLEX_ENABLED&alterId=0" ;;
      trojan)
        rocket+="trojan://$UUID@$uri_server:$SERVER_PORT?peer=$ARGO_DOMAIN&mux=$MULTIPLEX_ENABLED&plugin=obfs-local;obfs=websocket;obfs-host=$ARGO_DOMAIN;obfs-uri=$path?ed=2560#$tag" ;;
      *) rocket+="$raw" ;;
    esac
    rocket+=$'\n'
  done <"$NODES_CONFIG" 3<"$NODES_FILE"
  printf '%s' "$rocket" | base64 -w0 >"$SUBSCRIPTION_DIR/subscription.shadowrocket" || return 1
}

generate_nodes() (
  local vmess_json vmess_link tag protocol path port socks encoded_path encoded_tag safe_tag vmess_path first uri_server
  local node_udp node_network node_clash_multiplex
  local clash_early_data clash_multiplex sing_box_early_data sing_box_multiplex brutal_value
  ensure_nodes_config || return 1
  validate_environment || return 1
  validate_nodes_config || return 1
  detect_tcp_brutal
  brutal_value="$(tcp_brutal_config_value)"
  # Keep the current files readable until all new formats are complete.
  local published="$SUBSCRIPTION_DIR" links="$NODES_FILE" count=0
  umask 077
  local build_dir
  build_dir="$(mktemp -d "$published/.build.XXXXXX")" || return 1
  trap 'rm -rf -- "$build_dir"' EXIT
  SUBSCRIPTION_DIR="$build_dir"
  NODES_FILE="$SUBSCRIPTION_DIR/.nodes"
  SUB_FILE="$SUBSCRIPTION_DIR/subscription.txt"
  SUB_BASE64_FILE="$SUBSCRIPTION_DIR/subscription.base64"
  SUB_CLASH_FILE="$SUBSCRIPTION_DIR/subscription.clash.yaml"
  SUB_SING_BOX_FILE="$SUBSCRIPTION_DIR/subscription.sing-box.json"
  uri_server="$SERVER"
  [[ "$uri_server" == *:* ]] && uri_server="[${uri_server}]"
  clash_early_data=', max-early-data: 2560, early-data-header-name: Sec-WebSocket-Protocol'
  if [[ "$MULTIPLEX_ENABLED" == "1" ]]; then
    clash_multiplex=", smux: {enabled: true, protocol: h2mux, max-streams: ${MULTIPLEX_MAX_STREAMS}, statistic: true, only-tcp: false, padding: true, brutal-opts: {enabled: ${brutal_value}, up: ${BRUTAL_UP_MBPS}, down: ${BRUTAL_DOWN_MBPS}}}"
    sing_box_multiplex="\"multiplex\":{\"enabled\":true,\"protocol\":\"h2mux\",\"max_streams\":${MULTIPLEX_MAX_STREAMS},\"padding\":true,\"brutal\":{\"enabled\":${brutal_value},\"up_mbps\":${BRUTAL_UP_MBPS},\"down_mbps\":${BRUTAL_DOWN_MBPS}}}"
  else
    clash_multiplex=', smux: {enabled: false}'
    sing_box_multiplex='"multiplex":{"enabled":false}'
  fi
  sing_box_early_data=',"max_early_data":2560,"early_data_header_name":"Sec-WebSocket-Protocol"'
  : >"$NODES_FILE"
  while read_node tag protocol path port socks; do
    ((++count))
    encoded_path="%2F${path#/}"
    encoded_tag="$(uri_encode "$tag")"
    safe_tag="$(json_escape "$tag")"
    vmess_path="$path"
    case "$protocol" in
      vless) printf 'vless://%s@%s:%s?encryption=none&security=tls&sni=%s&fp=%s&insecure=0&allowInsecure=0&type=ws&host=%s&path=%s#%s\n' \
        "$UUID" "$uri_server" "$SERVER_PORT" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$ARGO_DOMAIN" "${encoded_path}%3Fed%3D2560" "$encoded_tag" >>"$NODES_FILE" ;;
      trojan) printf 'trojan://%s@%s:%s?security=tls&sni=%s&fp=%s&insecure=0&allowInsecure=0&type=ws&host=%s&path=%s#%s\n' \
        "$UUID" "$uri_server" "$SERVER_PORT" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$ARGO_DOMAIN" "${encoded_path}%3Fed%3D2560" "$encoded_tag" >>"$NODES_FILE" ;;
      vmess)
        vmess_path+="?ed=2560"
        vmess_json="{\"v\":\"2\",\"ps\":\"${safe_tag}\",\"add\":\"${SERVER}\",\"port\":\"${SERVER_PORT}\",\"id\":\"${UUID}\",\"aid\":\"0\",\"scy\":\"aes-128-gcm\",\"net\":\"ws\",\"type\":\"none\",\"host\":\"${ARGO_DOMAIN}\",\"path\":\"${vmess_path}\",\"tls\":\"tls\",\"sni\":\"${ARGO_DOMAIN}\",\"alpn\":\"\",\"fp\":\"${CLIENT_FINGERPRINT}\"}"
        vmess_link="$(printf '%s' "$vmess_json" | base64 -w 0)"
        printf 'vmess://%s\n' "$vmess_link" >>"$NODES_FILE" ;;
    esac
  done <"$NODES_CONFIG"
  ((count > 0)) && [[ "$(wc -l <"$NODES_FILE")" == "$count" ]] || return 1
  chmod 600 "$NODES_FILE" || return 1
  install -m 644 "$NODES_FILE" "$SUB_FILE" || return 1
  base64 -w 0 "$NODES_FILE" >"$SUB_BASE64_FILE" || return 1
  write_client_links "$uri_server" || return 1
  generate_subscription_qr || return 1
  local ipv6=true strategy=prefer_ipv4
  case "${OUTBOUND_IP_FAMILY:-auto}" in
    ipv4) ipv6=false; strategy=ipv4_only ;;
    ipv6) strategy=prefer_ipv6 ;;
  esac
  # An IPv6 entry still needs transport even when client DNS suppresses AAAA.
  local transport_ipv6=$ipv6
  [[ "$SERVER" != *:* ]] || transport_ipv6=true
  cat >"$SUB_CLASH_FILE" <<EOF || return 1
mixed-port: 7890
allow-lan: false
mode: rule
ipv6: $transport_ipv6
tun:
  enable: false
  auto-route: true
  auto-detect-interface: true
  strict-route: true
  dns-hijack: [any:53, tcp://any:53]
dns:
  enable: true
  ipv6: $ipv6
  respect-rules: true
  enhanced-mode: fake-ip
  fake-ip-range6: fc00::/18
  fake-ip-filter: ["+.lan", "+.local", "localhost", "rule-set:ads"]
  default-nameserver: ["https://223.5.5.5/dns-query"]
  proxy-server-nameserver: &domestic ["https://1.12.12.12/dns-query#DIRECT", "https://223.5.5.5/dns-query#DIRECT"]
  direct-nameserver: *domestic
  nameserver-policy:
    "rule-set:ads": "rcode://success"
    "rule-set:cn": *domestic
  nameserver: ["https://8.8.8.8/dns-query#PROXY", "https://1.1.1.1/dns-query#PROXY"]
proxies:
EOF
  while read_node tag protocol path port socks; do
    safe_tag="$(json_escape "$tag")"
    node_udp=true; node_clash_multiplex="$clash_multiplex"
    if [[ "$socks" == http://* ]]; then
      node_udp=false
      node_clash_multiplex="${clash_multiplex/only-tcp: false/only-tcp: true}"
    fi
    case "$protocol" in
      vless) printf '  - {name: "%s", type: vless, server: "%s", port: %s, uuid: %s, encryption: none, udp: %s, tls: true, servername: %s, alpn: [http/1.1], skip-cert-verify: false, client-fingerprint: %s, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}%s}\n' \
        "$safe_tag" "$SERVER" "$SERVER_PORT" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" "$node_clash_multiplex" ;;
      vmess) printf '  - {name: "%s", type: vmess, server: "%s", port: %s, uuid: %s, alterId: 0, cipher: aes-128-gcm, udp: %s, tls: true, servername: %s, alpn: [http/1.1], skip-cert-verify: false, client-fingerprint: %s, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}%s}\n' \
        "$safe_tag" "$SERVER" "$SERVER_PORT" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" "$node_clash_multiplex" ;;
      trojan) printf '  - {name: "%s", type: trojan, server: "%s", port: %s, password: %s, udp: %s, tls: true, sni: %s, alpn: [http/1.1], skip-cert-verify: false, client-fingerprint: %s, network: ws, ws-opts: {path: "%s", headers: {Host: %s}%s}%s}\n' \
        "$safe_tag" "$SERVER" "$SERVER_PORT" "$UUID" "$node_udp" "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$clash_early_data" "$node_clash_multiplex" ;;
    esac
  done <"$NODES_CONFIG" >>"$SUB_CLASH_FILE"
  printf 'proxy-groups:\n  - name: PROXY\n    type: select\n    proxies:\n' >>"$SUB_CLASH_FILE"
  while read_node tag protocol path port socks; do
    printf '      - "%s"\n' "$(json_escape "$tag")"
  done <"$NODES_CONFIG" >>"$SUB_CLASH_FILE"
  cat >>"$SUB_CLASH_FILE" <<EOF || return 1
rule-providers:
  ads: {type: http, behavior: domain, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geosite/category-ads-all.mrs}
  cn: {type: http, behavior: domain, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geosite/cn.mrs}
  cnip: {type: http, behavior: ipcidr, format: mrs, interval: 86400, url: https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@meta/geo/geoip/cn.mrs}
rules:
  - DOMAIN-SUFFIX,lan,DIRECT
  - DOMAIN-SUFFIX,local,DIRECT
  - DOMAIN,localhost,DIRECT
  - RULE-SET,ads,REJECT
  - RULE-SET,cn,DIRECT
  - IP-CIDR,0.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,169.254.0.0/16,DIRECT,no-resolve
  - IP-CIDR6,::1/128,DIRECT,no-resolve
  - IP-CIDR6,fc00::/7,DIRECT,no-resolve
  - IP-CIDR6,fe80::/10,DIRECT,no-resolve
  - RULE-SET,cnip,DIRECT,no-resolve
  - MATCH,PROXY
EOF

  [[ "$(grep -c '^  - {name:' "$SUB_CLASH_FILE")" == "$count" ]] || return 1
  printf '{"outbounds":[' >"$SUB_SING_BOX_FILE"
  first=1
  while read_node tag protocol path port socks; do
    safe_tag="$(json_escape "$tag")"
    node_network=""
    [[ "$socks" != http://* ]] || node_network=',"network":"tcp"'
    ((first)) || printf ',' >>"$SUB_SING_BOX_FILE"; first=0
    case "$protocol" in
      *)
        printf '{"type":"%s","tag":"%s","server":"%s","server_port":%s,' \
          "$protocol" "$safe_tag" "$SERVER" "$SERVER_PORT" >>"$SUB_SING_BOX_FILE"
        case "$protocol" in
          trojan) printf '"password":"%s",' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
          vmess) printf '"uuid":"%s","security":"aes-128-gcm","alter_id":0,' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
          vless) printf '"uuid":"%s","flow":"",' "$UUID" >>"$SUB_SING_BOX_FILE" ;;
        esac
        printf '"tls":{"enabled":true,"server_name":"%s","insecure":false,"alpn":["http/1.1"],"utls":{"enabled":true,"fingerprint":"%s"}},"transport":{"type":"ws","path":"%s","headers":{"Host":"%s"}%s},' \
          "$ARGO_DOMAIN" "$CLIENT_FINGERPRINT" "$path" "$ARGO_DOMAIN" "$sing_box_early_data" >>"$SUB_SING_BOX_FILE"
        printf '%s%s}' "$sing_box_multiplex" "$node_network" >>"$SUB_SING_BOX_FILE"
        ;;
    esac
  done <"$NODES_CONFIG"
  printf ']}\n' >>"$SUB_SING_BOX_FILE"
  local pretty_temp
  pretty_temp="$SUBSCRIPTION_DIR/.client.json"
  if ! jq --indent 2 --argjson expected "$count" --arg strategy "$strategy" '
    if (.outbounds | length) != $expected then error("Incomplete subscription") else . end |
    .outbounds as $nodes | ($nodes | map(.tag)) as $tags |
    {
      log: {level: "warn", timestamp: true},
      ntp: {enabled: true, server: "time.cloudflare.com", server_port: 123, interval: "30m", domain_resolver: "local"},
      experimental: {cache_file: {enabled: true}},
      dns: {
        servers: [
          {type: "local", tag: "lan"},
          {type: "https", tag: "local", server: "223.5.5.5", path: "/dns-query"},
          {type: "https", tag: "remote", server: "1.1.1.1", path: "/dns-query", detour: "PROXY"},
          {type: "fakeip", tag: "fake", inet4_range: "198.18.0.0/15", inet6_range: "fc00::/18"}
        ],
        rules: [
          {rule_set: "ads", action: "reject"},
          {domain_suffix: ["local", "lan", "localhost"], action: "route", server: "lan"},
          {rule_set: "cn", action: "route", server: "local"},
          {query_type: ["A", "AAAA"], action: "route", server: "fake"}
        ],
        final: "remote", strategy: $strategy
      },
      inbounds: [{type: "tun", tag: "tun-in", address: (["172.19.0.1/30"] + (if $strategy == "ipv4_only" then [] else ["fdfe:dcba:9876::1/126"] end)), mtu: 1500, auto_route: true, strict_route: true, stack: "mixed"}],
      outbounds: ($nodes + [
        {type: "selector", tag: "PROXY", outbounds: (["AUTO"] + $tags + ["DIRECT"]), default: $tags[0], interrupt_exist_connections: true},
        {type: "urltest", tag: "AUTO", outbounds: $tags, url: "https://www.gstatic.com/generate_204", interval: "3m", tolerance: 50},
        {type: "direct", tag: "DIRECT"}
      ]),
      route: {
        auto_detect_interface: true, default_domain_resolver: "local",
        rule_set: ([
          ["ads", "geosite/category-ads-all"], ["cn", "geosite/cn"], ["cnip", "geoip/cn"]
        ] | map({type: "remote", tag: .[0], format: "binary", update_interval: "1d",
          url: ("https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/" + .[1] + ".srs")})),
        rules: [
          {port: 53, action: "hijack-dns"},
          {action: "sniff"},
          {protocol: "dns", action: "hijack-dns"},
          {rule_set: "ads", action: "reject"},
          {domain_suffix: ["local", "lan", "localhost"], action: "route", outbound: "DIRECT"},
          {rule_set: "cn", action: "route", outbound: "DIRECT"},
          {ip_is_private: true, action: "route", outbound: "DIRECT"},
          {rule_set: "cnip", action: "route", outbound: "DIRECT"}
        ], final: "PROXY"
      }
    }
  ' "$SUB_SING_BOX_FILE" >"$pretty_temp"; then
    rm -f "$pretty_temp"
    return 1
  fi
  mv -f "$pretty_temp" "$SUB_SING_BOX_FILE" || return 1
  chmod 644 "$SUBSCRIPTION_DIR"/subscription.* || return 1
  write_subscription_panel || return 1
  mv -fT -- "$NODES_FILE" "$links" || return 1
  mv -f -- "$SUBSCRIPTION_DIR"/* "$published/"
)

create_local_command() {
  local source_script="${1:-$0}"
  install -m 755 "$source_script" "${LOCAL_SCRIPT}.new"
  mv -f "${LOCAL_SCRIPT}.new" "$LOCAL_SCRIPT"
  ln -sfn "$LOCAL_SCRIPT" "/usr/local/bin/${COMMAND_NAME}"
  ln -sfn "$LOCAL_SCRIPT" "/usr/local/bin/${COMMAND_NAME_UPPER}"

}

sync_argo_domain() {
  local logged_domain active_since
  local journal_args=(-u "$ARGO_SERVICE" -n 200 --no-pager -o cat)
  active_since="$(systemctl show "$ARGO_SERVICE" -p ActiveEnterTimestamp --value 2>/dev/null || true)"
  [[ -z "$active_since" ]] || journal_args+=(--since "$active_since")
  while IFS= read -r logged_domain; do
    [[ -z "$logged_domain" || "$logged_domain" == "$ARGO_DOMAIN" ]] && continue
    yellow "隧道日志包含其他域名: ${logged_domain}; 保留配置域名 ${ARGO_DOMAIN}, 请核对 Public Hostname 回源映射."
  done < <(journalctl "${journal_args[@]}" 2>/dev/null |
    sed -n 's/.*"hostname"[^A-Za-z0-9.-]*\([A-Za-z0-9.-]\+\).*/\1/p' | sort -u)
}

core_listeners_ready() {
  local pid ports
  pid="$(systemctl show "$CORE_SERVICE" -p MainPID --value 2>/dev/null)" || return 1
  [[ "$pid" =~ ^[1-9][0-9]*$ && -s "$NODES_CONFIG" ]] || return 1
  if [[ -n "${rollback_ports:-}" ]]; then
    ports="$rollback_ports"
  else
    ports="$(awk -F'|' '{print $4+0}' "$NODES_CONFIG")" || return 1
    ports="$((10#$STATS_API_PORT))"$'\n'"$ports"
  fi
  # A Type=simple service can become active before it opens its listeners.
  ss -Hltnp | awk -v pid="pid=${pid}," -v ports="$ports" '
    BEGIN { split(ports, lines, "\n"); for (i in lines) remaining[lines[i]]=1 }
    index($0,pid) { count=split($4,address,":"); delete remaining[address[count]] }
    END { exit(length(remaining) != 0) }
  '
}

service_ready() {
  local service="$1" active_since
  systemctl is-active --quiet "$service" || return 1
  case "$service" in
    "$CORE_SERVICE") core_listeners_ready ;;
    "$ARGO_SERVICE")
      active_since="$(systemctl show "$service" -p ActiveEnterTimestamp --value 2>/dev/null)" || return 1
      [[ -n "$active_since" ]] && journalctl -u "$service" --since "$active_since" -n 50 --no-pager -o cat 2>/dev/null |
        grep -F 'Registered tunnel connection' >/dev/null ;;
    *) return 0 ;;
  esac
}

wait_for_services() {
  local attempt service ready
  local services=("$@")
  ((${#services[@]})) || services=(nginx "$CORE_SERVICE" "$ARGO_SERVICE")
  for attempt in {1..20}; do
    ready=1
    for service in "${services[@]}"; do
      service_ready "$service" || ready=0
    done
    [[ "$ready" -eq 1 ]] && return 0
    sleep 1
  done
  return 1
}

report_runtime_config_failure() {
  local service
  for service in "$@"; do
    service_ready "$service" && continue
    if systemctl is-active --quiet "$service"; then
      red "${service}: 重启后尚未就绪."
    else
      red "${service}: 重启后未运行."
    fi
    systemctl --no-pager --full status "$service" 2>&1 | plain_safe_journal || true
    journalctl -u "$service" -n 20 --no-pager -o cat 2>/dev/null |
      plain_safe_journal || true
  done
}

health_check() {
  local failed=0 local_failed=0 ws_failed=0 ws_unknown=0 public_code public_headers curl_status port path tag protocol socks mode="${1:-full}"
  local bad_ports="" port_errors=0
  WS_HEALTH_WARNINGS=0
  HEALTH_CHECK_ERRORS=0
  ensure_nodes_config
  if [[ "$mode" == "ws" ]]; then
    section "传输检查"
  else
    [[ "$mode" == diagnostic ]] || section "运行检查"
    for service in nginx "$CORE_SERVICE" "$ARGO_SERVICE"; do
      if systemctl is-active --quiet "$service"; then
        green "$(service_label "$service") 运行正常."
      else
        red "$(service_label "$service") 未运行."
        if [[ "$mode" != diagnostic ]]; then
          systemctl --no-pager --full status "$service" 2>&1 | plain_safe_journal || true
          journalctl -u "$service" -n 20 --no-pager -o cat 2>/dev/null |
            plain_safe_journal || true
        fi
        failed=1
        ((HEALTH_CHECK_ERRORS+=1))
      fi
    done
    if traffic_timer_running; then
      green "流量统计定时器运行正常."
    else
      red "流量统计定时器未运行."
      failed=1
      ((HEALTH_CHECK_ERRORS+=1))
    fi
    if (traffic_collect); then
      green "Clash API 全局流量统计已通过."
    else
      red "Clash API 全局流量统计无效."
      failed=1
      ((HEALTH_CHECK_ERRORS+=1))
    fi
  fi

  while read -r port; do
    if ! ss -lntH "sport = :${port}" 2>/dev/null | grep -q .; then
      ((local_failed+=1))
      bad_ports+="${bad_ports:+ · }${port}"
      [[ "$mode" == ws || "$mode" == diagnostic ]] || red "本地端口 ${port} 未监听."
      failed=1
    fi
  done < <(printf '%s\n' "$ORIGIN_PORT" "$STATS_API_PORT"; cut -d'|' -f4 "$NODES_CONFIG")
  if [[ "$mode" == "ws" ]]; then
    if ((local_failed)); then state_value "本地端口" "未运行 · ${local_failed} 个未监听"; else state_value "本地端口" "已通过"; fi
  else
    if ((local_failed)); then red "端口检测失败 · 未监听: ${bad_ports}"
    else green "端口检测: 本地端口监听正常."; fi
  fi

  while read_node tag protocol path port socks; do
    curl_status=0
    public_headers="$(curl -sS --noproxy '*' --http1.1 --connect-timeout 5 --max-time 8 -D - -o /dev/null \
      --connect-to "${ARGO_DOMAIN}:${SERVER_PORT}:${SERVER}:${SERVER_PORT}" \
      -H "Connection: Upgrade" -H "Upgrade: websocket" \
      -H "Sec-WebSocket-Version: 13" \
      -H "Sec-WebSocket-Key: SGVsbG9Xb3JsZDEyMzQ1Ng==" \
      "https://${ARGO_DOMAIN}:${SERVER_PORT}${path}" 2>/dev/null)" || curl_status=$?
    public_code="$(awk '/^HTTP/{code=$2} END{print code}' <<<"$public_headers")"
    if grep -qi '^cf-mitigated: *challenge' <<<"$public_headers"; then
      ((ws_failed+=1))
      [[ "$mode" == ws ]] || red "${path}: Cloudflare 人机挑战(HTTP ${public_code:-403})"
      failed=1
    elif [[ "$curl_status" == 60 || "$curl_status" == 51 ]]; then
      ((ws_failed+=1))
      [[ "$mode" == ws ]] || red "${path}: TLS 证书验证失败"
      failed=1
    elif [[ "$public_code" == "101" && ( "$curl_status" == 0 || "$curl_status" == 28 ) ]]; then
      [[ "$mode" == ws ]] || green "${path} WS and TLS 握手正常."
    elif [[ "$curl_status" -eq 28 ]]; then
      ((ws_unknown+=1))
      [[ "$mode" == ws ]] || yellow "${path}: 公网传输探测超时, 未确认连通性; 请用客户端实测."
    else
      ((ws_failed+=1))
      [[ "$mode" == ws ]] || red "${path}: 公网传输探测失败(HTTP ${public_code:-000})"
      failed=1
    fi
  done <"$NODES_CONFIG"
  port_errors="$local_failed"
  if [[ "$mode" == diagnostic ]] && ((local_failed)); then port_errors=1; fi
  HEALTH_CHECK_ERRORS=$((HEALTH_CHECK_ERRORS + port_errors + ws_failed))
  WS_HEALTH_WARNINGS="$ws_unknown"
  if [[ "$mode" == "ws" ]]; then
    if ((ws_failed)); then state_value "公网 WS" "失败 · ${ws_failed} 项异常"; fi
    if ((ws_unknown)); then state_value "公网 WS" "需注意 · ${ws_unknown} 项探测超时"; fi
    if ((ws_failed == 0 && ws_unknown == 0)); then state_value "公网 WS" "已通过"; fi
  elif [[ "$failed" -ne 0 ]]; then
    yellow "请确认 Public Hostname 指向 http://localhost:${ORIGIN_PORT}, 并跳过全部代理路径的 Challenge/WAF."
  fi

  return "$failed"
}

ensure_uuid() {
  [[ -n "${UUID:-}" ]] || UUID="$(cat /proc/sys/kernel/random/uuid 2>/dev/null || true)"
  [[ -n "${UUID:-}" ]] || UUID="$(openssl rand -hex 16 | sed 's/^\(........\)\(....\)\(....\)\(....\)\(............\)$/\1-\2-\3-\4-\5/')"
}

prompt_install_values() {
  local value endpoint page_mode="cancel"
  [[ -n "$ARGO_TOKEN$ARGO_DOMAIN" ]] && page_mode="default"
  brand "${PROJECT_NAME} · 安装配置" "$page_mode"
  subsection "配置输入"
  if [[ -n "$ARGO_TOKEN" ]]; then
    read_input "Argo Token [已配置]: " value
  else
    read_input "Argo Token [必填]: " value
  fi
  value="${value:-$ARGO_TOKEN}"
  valid_argo_token "$value" || die "Argo Token 无效 · Token 格式检查未通过"
  ARGO_TOKEN="$value"
  if [[ -n "$ARGO_DOMAIN" ]]; then
    read_input "Argo 域名 [${ARGO_DOMAIN}]: " value
  else
    read_input "Argo 域名 [必填]: " value
  fi
  ARGO_DOMAIN="${value:-$ARGO_DOMAIN}"
  [[ -n "$ARGO_DOMAIN" ]] || die "Argo 域名无效 · 请输入有效域名"
  ensure_uuid
  read_input "UUID [${UUID}]: " value
  UUID="${value:-$UUID}"
  [[ "${UUID,,}" =~ ^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$ ]] ||
    die "UUID 无效 · 请输入标准 8-4-4-4-12 UUID"
  read_input "优选入口 [${SERVER}:${SERVER_PORT}]: " endpoint
  endpoint="${endpoint:-${SERVER}:${SERVER_PORT}}"
  parse_endpoint "$endpoint"
  valid_domain "$ARGO_DOMAIN" || die "Argo 域名无效 · 请输入有效域名"
  read_input "Argo 回源端口 [${ORIGIN_PORT}]: " value
  value="${value:-$ORIGIN_PORT}"
  valid_port "$value" || die "Argo 回源端口无效 · 端口范围必须为 1-65535"
  ORIGIN_PORT="$((10#$value))"
  validate_environment || die "安装配置无效."
}

parse_endpoint() {
  local endpoint="$1" host port
  endpoint="${endpoint//[[:space:]]/}"
  if [[ "$endpoint" =~ ^\[([0-9A-Fa-f:]+)\](:([0-9]+))?$ ]]; then
    host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[3]:-$DEFAULT_SERVER_PORT}"
  elif [[ "$endpoint" =~ ^([^:]+):([0-9]+)$ ]]; then
    host="${BASH_REMATCH[1]}"; port="${BASH_REMATCH[2]}"
  elif [[ "$endpoint" != *:* || "$endpoint" =~ ^[0-9A-Fa-f:]+$ ]]; then
    host="$endpoint"; port="$DEFAULT_SERVER_PORT"
  else
    die "优选入口无效 · 可输入域名/IP, 省略端口时使用 443"
  fi
  valid_endpoint_host "$host" || die "优选入口无效 · 可输入域名/IP, 省略端口时使用 443"
  valid_port "$port" || die "优选入口端口无效 · 端口范围必须为 1-65535"
  SERVER="$host"
  SERVER_PORT="$((10#$port))"
}

reload_origin() {
  local attempt
  if systemctl is-active --quiet nginx; then
    systemctl reload nginx || return 1
  else
    systemctl start nginx || return 1
  fi
  for attempt in {1..20}; do
    curl -fsS --noproxy '*' --head --max-time 1 -o /dev/null \
      -H "Host: ${ARGO_DOMAIN}" "http://127.0.0.1:$((10#$ORIGIN_PORT))/${UUID}/raw" >/dev/null 2>&1 && return 0
    sleep 0.25
  done
  red "Nginx 回源尚未提供当前订阅."
  return 1
}

assert_service_names_available() {
  local unit marker
  for unit in "$CORE_SERVICE" "$ARGO_SERVICE"; do
    marker="/etc/systemd/system/${unit}.service"
    if [[ -e "$marker" ]] && ! grep -Eq "^Description=${PROJECT_NAME} " "$marker"; then
      die "检测到非本项目服务 ${unit}.service, 安装已停止, 未覆盖现有服务."
    fi
  done
  for unit in sing-box cloudflared; do
    if systemctl is-active --quiet "$unit"; then
      die "检测到现有 ${unit}.service, 安装已停止."
    fi
  done
}

assert_command_names_available() {
  local command_path target command
  for command in "$COMMAND_NAME" "$COMMAND_NAME_UPPER"; do
    command_path="/usr/local/bin/${command}"
    [[ -e "$command_path" || -L "$command_path" ]] || continue
    [[ -L "$command_path" ]] ||
      die "检测到非项目命令 ${command_path}, 拒绝覆盖."
    target="$(readlink -f "$command_path" 2>/dev/null || true)"
    case "$target" in
      "$LOCAL_SCRIPT") ;;
      *) die "检测到未知命令链接 ${command_path}, 拒绝覆盖." ;;
    esac
  done
}

wait_for_node_ports_free() {
  local attempt port busy
  for attempt in {1..10}; do
    busy=0
    while IFS='|' read -r _ _ _ port _; do
      ss -lntH "sport = :${port}" 2>/dev/null | grep -q . && busy=1
    done <"$NODES_CONFIG"
    ((busy == 0)) && return 0
    sleep 1
  done
  return 1
}

report_node_port_owners() {
  local port
  while IFS='|' read -r _ _ _ port _; do
    ss -lntpH "sport = :${port}" 2>/dev/null || true
  done <"$NODES_CONFIG"
}

show_install_nodes() {
  show_subscription_nodes install
}

install_project() {
  local install_mode="${1:-local}" import_file="${2:-}" installer_source latest_installer
  local work_backup="" core_stage argo_stage file
  require_root
  assert_command_names_available
  control_panel
  subsection "安装准备"
  menu_hint "输入 0 可取消本次安装."
  if [[ "$install_mode" == "online" ]]; then
    latest_installer="$(mktemp)"
    info "正在获取最新安装脚本..."
    fetch_latest_installer "$latest_installer"
    if ! cmp -s "$latest_installer" "$0"; then

      install -d -m 755 "$WORK_DIR"
      create_local_command "$latest_installer"
      rm -f "$latest_installer"
      green "脚本已更新, 正在使用新版继续安装."
      exec bash "$LOCAL_SCRIPT" -i --online-refreshed
    fi
    rm -f "$latest_installer"
    green "当前脚本已是最新版本."
  elif [[ "$install_mode" != "local" ]]; then
    die "未知安装模式: ${install_mode}"
  fi


  load_env
  local previous_origin=0
  if valid_port "$ORIGIN_PORT"; then previous_origin=$((10#$ORIGIN_PORT)); fi
  if [[ -n "$import_file" ]]; then
    load_config_file "$import_file"
    ensure_uuid
    validate_environment
  else
    prompt_install_values
  fi
  if [[ -f "$NODES_CONFIG" ]]; then
    validate_nodes_config
    if ((10#$ORIGIN_PORT != previous_origin)); then
      local origin_listeners
      origin_listeners="$(ss -lntH "sport = :$((10#$ORIGIN_PORT))")" ||
        die "无法检查监听端口 ${ORIGIN_PORT}."
      [[ -z "$origin_listeners" ]] || die "端口 ${ORIGIN_PORT} 已被占用, 请释放该端口或更改回源端口."
    fi
  else
    local last_node_port=$((10#$ORIGIN_PORT + 3))
    ((last_node_port <= 65535)) || die "端口过大, 无法为全部节点顺延监听端口."
    ((10#$STATS_API_PORT < 10#$ORIGIN_PORT || 10#$STATS_API_PORT > last_node_port)) ||
      die "顺延后的节点端口会占用流量统计 API 端口 ${STATS_API_PORT}."
    if [[ "$WARP_ENABLED" == 1 ]]; then
      ((10#$WARP_PROXY_PORT < 10#$ORIGIN_PORT || 10#$WARP_PROXY_PORT > last_node_port)) ||
        die "顺延后的节点端口会占用 WARP SOCKS5 端口 ${WARP_PROXY_PORT}."
    fi
  fi
  detect_arch
  printf '\n'
  install_dependencies
  if [[ ! -f "$NODES_CONFIG" ]]; then
    local listen_port listeners
    for listen_port in "$STATS_API_PORT" "$ORIGIN_PORT" "$((10#$ORIGIN_PORT + 1))" "$((10#$ORIGIN_PORT + 2))" "$((10#$ORIGIN_PORT + 3))"; do
      listeners="$(ss -lntH "sport = :$((10#$listen_port))")" ||
        die "无法检查监听端口 ${listen_port}."
      [[ -z "$listeners" ]] || die "配置所需的本地端口已被占用: ${listen_port}"
    done
  fi
  ensure_project_layout
  ensure_nodes_config
  validate_nodes_config
  ensure_warp_geosite_files
  configure_warp_proxy auto
  assert_service_names_available
  install -d -m 755 "$WORK_DIR" "$BIN_DIR"
  ensure_project_layout
  install -d -m 700 "$BACKUP_DIR"
  for file in "$ENV_FILE" "$NODES_CONFIG" "$SING_BOX_CONFIG" "$NGINX_CONFIG" \
    "$LOCAL_SCRIPT"; do
    if [[ -f "$file" ]]; then
      if [[ -z "$work_backup" ]]; then
        work_backup="${BACKUP_DIR}/config-previous"
        rm -rf "$work_backup"
        install -d -m 700 "$work_backup"
      fi
      cp -a "$file" "$work_backup/"
    fi
  done
  installer_source="$(mktemp)"
  install -m 755 "$0" "$installer_source"
  core_stage="$(mktemp)"; argo_stage="$(mktemp)"
  stage_sing_box "" "$core_stage"
  stage_cloudflared "" "$argo_stage"
  install -m 755 "$core_stage" "${BIN_DIR}/sing-box.new"
  install -m 755 "$argo_stage" "${BIN_DIR}/cloudflared.new"
  mv -f "${BIN_DIR}/sing-box.new" "${BIN_DIR}/sing-box"
  mv -f "${BIN_DIR}/cloudflared.new" "${BIN_DIR}/cloudflared"
  rm -f "$core_stage" "$argo_stage"
  printf 'project=%s\nversion=%s\n' "$PROJECT_NAME" "$VERSION" >"$MANAGED_FILE"
  save_env
  write_sing_box_config
  generate_nodes
  write_nginx_config
  write_services
  create_local_command "$installer_source"
  rm -f "$installer_source"
  systemctl daemon-reload
  systemctl enable nginx "$CORE_SERVICE" "$ARGO_SERVICE" "${TRAFFIC_TIMER}.timer"
  systemctl stop "$CORE_SERVICE" 2>/dev/null || true
  if ! wait_for_node_ports_free; then
    report_node_port_owners >&2
    die "节点端口仍被未知进程占用.为避免终止第三方服务, 安装已停止."
  fi
  reload_origin
  systemctl restart "$CORE_SERVICE" "$ARGO_SERVICE" "${TRAFFIC_TIMER}.timer"
  if ! wait_for_services; then
    yellow "服务尚未全部启动, 请运行诊断."
  fi
  sync_argo_domain
  if health_check; then
    save_last_good || yellow "未能保存上次有效配置"
    green "${PROJECT_NAME} 安装完成, 服务检查通过."
  else
    yellow "安装已完成, 但服务检查未全部通过; 请修复后再使用节点."
  fi
  runtime_overview
  key_value "节点文件" "$NODES_FILE"
  key_value "管理命令" "${COMMAND_NAME} / ${COMMAND_NAME_UPPER}"
  if ((10#$ORIGIN_PORT != previous_origin)); then
    yellow "请同步确认 Cloudflare Public Hostname Service 为 http://127.0.0.1:${ORIGIN_PORT}"
  fi
  show_install_nodes
}

install_menu() {
  local choice
  brand "${PROJECT_NAME} · 项目安装" back
  subsection "安装方式"
  menu_item 1 "本地安装"
  menu_item 2 "在线安装"
  menu_hint "在线安装会先获取并校验最新版本脚本, 再替换本地脚本."
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) install_project local ;;
    2) install_project online ;;
    0) exit 0 ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

config_transaction_files() {
  printf '%s|600\n' "$ENV_FILE" "$NODES_CONFIG" "$NODES_FILE"
  runtime_config_files
  printf '%s|644\n' "$SUB_FILE" "$SUB_BASE64_FILE" "$SUBSCRIPTION_DIR"/subscription.shadowrocket "$SUB_CLASH_FILE" "$SUB_SING_BOX_FILE" "$SUB_AUTO_QR_FILE" \
    "$SUBSCRIPTION_DIR"/subscription.{raw,base64,clash,sing-box}.svg \
    "${SUBSCRIPTION_DIR}/index.html" "${SUBSCRIPTION_DIR}/favicon.svg" \
    "${SUBSCRIPTION_DIR}/index.zh.html" "${SUBSCRIPTION_DIR}/index.en.html"
}

runtime_config_files() {
  printf '%s|600\n' "$SING_BOX_CONFIG" \
    "/etc/systemd/system/${CORE_SERVICE}.service" "/etc/systemd/system/${ARGO_SERVICE}.service" \
    "/etc/systemd/system/${TRAFFIC_SERVICE}.service" "/etc/systemd/system/${TRAFFIC_TIMER}.timer"
  printf '%s|644\n' "$NGINX_CONFIG"
}

restore_subscription_file() {
  local previous="$1" target="$2" tmp
  cmp -s -- "$previous" "$target" && return 0
  tmp="$(mktemp "$SUBSCRIPTION_DIR/.restore.XXXXXX")" || return 1
  if install -m 644 "$previous" "$tmp" && mv -fT -- "$tmp" "$target"; then return 0; fi
  rm -f -- "$tmp"
  return 1
}

release_config_lock() {
  [[ -n "${CONFIG_LOCK_FD:-}" ]] || return 0
  exec {CONFIG_LOCK_FD}>&-
  unset CONFIG_LOCK_FD
}

begin_config_change() {
  local file mode
  [[ -z "${CONFIG_SNAPSHOT:-}" ]] || die "另一个配置操作正在运行."
  exec {CONFIG_LOCK_FD}>"$DATA_DIR/config.lock" || die "无法打开配置锁."
  flock -n "$CONFIG_LOCK_FD" || die "另一个配置操作正在运行."
  CONFIG_SNAPSHOT="$(mktemp -d)" || die "无法创建配置快照."
  while IFS='|' read -r file mode; do
    [[ -e "$file" ]] || continue
    if [[ ! -f "$file" || -L "$file" ]] || ! cp -a -- "$file" "$CONFIG_SNAPSHOT/"; then
      cancel_config_change
      die "无法创建配置快照."
    fi
  done < <(config_transaction_files)
}

restore_config_snapshot() {
  local snapshot="$1" file mode name failed=0
  while IFS='|' read -r file mode; do
    name="${file##*/}"
    if [[ -f "$snapshot/$name" ]]; then
      if [[ "$file" == "$SUBSCRIPTION_DIR/"* ]]; then
        restore_subscription_file "$snapshot/$name" "$file" || failed=1
        continue
      fi
      if [[ "$file" == /etc/systemd/system/* ]] && cmp -s -- "$snapshot/$name" "$file"; then continue; fi
      install -m "$mode" "$snapshot/$name" "$file" || failed=1
    else
      rm -f -- "$file" || failed=1
    fi
  done < <(config_transaction_files)
  return "$failed"
}

config_maintenance() {
  local file
  ui_page "${PROJECT_NAME} · 配置维护" main
  menu_item 1 "重载配置"
  menu_item 2 "导入配置"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "
  case "$REPLY" in
    1) reapply_config ;;
    2)
      ui_page "${PROJECT_NAME} · 配置导入" none
      read_input "配置文件绝对路径: " file
      [[ -n "$file" ]] || die "配置文件路径不能为空."
      [[ "$file" == /* ]] || die "配置文件必须使用绝对路径."
      import_configuration "$file"
      ;;
    0) exit 0 ;;
    *) die "无效选项: ${REPLY}(请输入 0, 1 或 2)" ;;
  esac
}

reapply_config() {
  local manual_apply=1 previous_ports_list previous_core_ports old_proxy
  require_root
  [[ -f "$ENV_FILE" && -f "$NODES_CONFIG" && -s "$SING_BOX_CONFIG" && -s "$NGINX_CONFIG" ]] ||
    die "${PROJECT_NAME} 尚未安装."
  load_env || return 1
  validate_environment || return 1
  validate_nodes_config || return 1
  # Manual edits are candidates. Only generated files describe prior listeners.
  previous_ports_list="$(jq -er '.inbounds[].listen_port, (.experimental.clash_api.external_controller | split(":")[-1])' "$SING_BOX_CONFIG")" || return 1
  previous_core_ports="$previous_ports_list"
  previous_ports_list+=$'\n'"$(sed -nE 's/^ +listen 127\.0\.0\.1:([0-9]+);.*/\1/p' "$NGINX_CONFIG")"
  old_proxy="$(jq -r '.outbounds[] | select(.tag == "warp") | .server_port' "$SING_BOX_CONFIG")" || return 1
  begin_config_change
  apply_runtime_config "配置已生效" auto
}

check_changed_listeners() {
  local snapshot="$1" port previous current listeners
  local -A previous_ports=()
  [[ "$WARP_ENABLED" != 1 ]] || check_warp_proxy_port || return 1
  if [[ "${manual_apply:-0}" == 1 ]]; then
    previous="$previous_ports_list"
  else
    previous="$(
      ENV_FILE="$snapshot/${ENV_FILE##*/}"
      load_env
      printf '%s\n' "$ORIGIN_PORT" "$STATS_API_PORT"
      if [[ -f "$snapshot/${NODES_CONFIG##*/}" ]]; then
        awk -F'|' '{print $4+0}' "$snapshot/${NODES_CONFIG##*/}"
      fi
    )" || return 1
  fi
  while IFS= read -r port; do
    [[ -z "$port" ]] || valid_port "$port" || return 1
    [[ -z "$port" ]] || previous_ports["$((10#$port))"]=1
  done <<<"$previous"
  current="$(awk -F'|' '{print $4+0}' "$NODES_CONFIG")" || return 1
  while IFS= read -r port; do
    [[ ! -v 'previous_ports[$port]' ]] || continue
    listeners="$(ss -lntH "sport = :${port}")" ||
      { red "无法检查监听端口 ${port}."; return 1; }
    [[ -z "$listeners" ]] || { red "配置所需的本地端口已被占用: ${port}"; return 1; }
  done < <(printf '%s\n' "$((10#$ORIGIN_PORT))" "$((10#$STATS_API_PORT))" "$current")
}

save_last_good() {
  local tmp
  tmp="$(mktemp "$DATA_DIR/.last-good.XXXXXX")" || return 1
  if tar -C "$CONFIG_DIR" -cf "$tmp" "${ENV_FILE##*/}" nodes.conf &&
    mv -fT "$tmp" "$DATA_DIR/last-good.tar"; then
    return 0
  fi
  rm -f -- "$tmp"
  return 1
}

apply_runtime_config() {
  local snapshot="${CONFIG_SNAPSHOT:-}"
  local success_message="${1:-配置已生效}" warp_mode="${2:-}"
  local old_warp_port="" warp_touched=0
  local file previous applied=0 restore_failed=0
  local units_changed=0 core_changed=0 argo_changed=0 nginx_changed=0 timer_changed=0
  local nginx_touched=0 timer_touched=0
  local -a restarted=()
  [[ -n "$snapshot" && -d "$snapshot" ]] || die "缺少配置事务快照."
  [[ "${UI_AFTER_INPUT:-0}" != 1 ]] || after_menu_selection
  info "应用配置"
  if [[ "${manual_apply:-0}" == 1 ]]; then
    old_warp_port="$old_proxy"
  elif [[ -n "$warp_mode" ]]; then
    old_warp_port="$(
      ENV_FILE="$snapshot/${ENV_FILE##*/}"
      load_env
      if [[ "$WARP_ENABLED" == 1 ]] && warp_proxy_listening; then printf '%s' "$WARP_PROXY_PORT"; fi
    )"
  fi
  # Keep fatal validation exits inside the transaction so rollback still runs.
  if (write_sing_box_config && check_changed_listeners "$snapshot" && save_env && generate_nodes && write_nginx_config && write_services); then
    applied=1
    while IFS='|' read -r file _; do
      previous="$snapshot/${file##*/}"
      [[ -e "$file" || -e "$previous" ]] || continue
      cmp -s -- "$file" "$previous" && continue
      case "$file" in
        "$SING_BOX_CONFIG") core_changed=1 ;;
        "$NGINX_CONFIG") nginx_changed=1 ;;
        */"$CORE_SERVICE.service") units_changed=1; core_changed=1 ;;
        */"$ARGO_SERVICE.service") units_changed=1; argo_changed=1 ;;
        */"$TRAFFIC_TIMER.timer") units_changed=1; timer_changed=1 ;;
        */"$TRAFFIC_SERVICE.service") units_changed=1 ;;
      esac
    done < <(runtime_config_files)
    if [[ -n "$warp_mode" && "$WARP_ENABLED" == 1 ]] && ! warp_proxy_listening; then
      warp_touched=1
      (configure_warp_proxy "$warp_mode") || applied=0
    fi
    if ((applied && units_changed)); then systemctl daemon-reload || applied=0; fi
    if ((applied && core_changed)); then
      restarted+=("$CORE_SERVICE")
      systemctl restart "$CORE_SERVICE" && wait_for_services "$CORE_SERVICE" || applied=0
    fi
    if ((applied && nginx_changed)); then
      nginx_touched=1
      reload_origin || applied=0
    fi
    if ((applied && argo_changed)); then
      restarted+=("$ARGO_SERVICE")
      systemctl restart "$ARGO_SERVICE" && wait_for_services "$ARGO_SERVICE" || applied=0
    fi
    if ((applied && timer_changed)); then
      timer_touched=1
      systemctl try-restart "${TRAFFIC_TIMER}.timer" || applied=0
    fi
  fi
  if ((applied)); then
    cleanup_config_snapshot
    unset CONFIG_SNAPSHOT
    save_last_good || yellow "未能保存上次有效配置"
    release_config_lock
    green "$success_message"
    return 0
  fi
  if [[ "${manual_apply:-0}" == 1 ]]; then
    red "配置验证失败 · 正在恢复运行文件"
  else
    red "配置验证失败 · 正在恢复修改前配置"
  fi
  if ((${#restarted[@]})); then report_runtime_config_failure "${restarted[@]}"; fi
  if ! restore_config_snapshot "$snapshot"; then
    unset CONFIG_SNAPSHOT
    die "配置恢复失败, 请保留快照并手工恢复: ${snapshot}"
  fi
  cleanup_config_snapshot
  unset CONFIG_SNAPSHOT
  if [[ "${manual_apply:-0}" == 1 ]]; then
    local rollback_ports="$previous_core_ports"
  else
    load_env
  fi
  if ((warp_touched)) && [[ -n "$old_warp_port" ]]; then
    (WARP_ENABLED=1 WARP_PROXY_PORT="$old_warp_port"; configure_warp_proxy auto) || restore_failed=1
  fi
  if ((units_changed)); then systemctl daemon-reload || restore_failed=1; fi
  if ((${#restarted[@]})); then
    systemctl restart "${restarted[@]}" && wait_for_services "${restarted[@]}" || restore_failed=1
  fi
  if ((nginx_touched)); then reload_origin || restore_failed=1; fi
  if ((timer_touched)); then systemctl try-restart "${TRAFFIC_TIMER}.timer" || restore_failed=1; fi
  if ((restore_failed)); then
    die "已恢复原配置, 服务未能恢复运行."
  fi
  [[ "${manual_apply:-0}" != 1 ]] || die "配置未生效 · 已恢复运行文件, 请检查手动修改."
  die "配置未生效 · 已恢复修改前配置"
}

import_configuration() {
  local file="$1"
  require_root
  [[ -f "$ENV_FILE" ]] || { install_project local "$file"; return; }
  load_env
  ensure_nodes_config
  load_config_file "$file"
  validate_environment
  begin_config_change
  apply_runtime_config "配置导入已完成" auto
}

list_node_profiles() {
  local tag protocol path port socks direct_ip outbound mode
  local tag_width=13 protocol_width=8 path_width=14 width tag_rule path_rule outbound_width=18 outbound_rule index=0
  local -a outbounds=()
  detect_public_ips
  direct_ip="$(public_node_egress_ip)"
  while read_node tag protocol path port socks; do
    width="$(display_width "$tag")"; ((width <= tag_width)) || tag_width="$width"
    width="$(display_width "$path")"; ((width <= path_width)) || path_width="$width"
    outbound="$(node_outbound_value "$socks" "$direct_ip")"
    printf -v outbound '%-6s · %s' "${outbound%% · *}" "${outbound#* · }"
    outbounds+=("$outbound")
    width="$(display_width "$outbound")"; ((width <= outbound_width)) || outbound_width="$width"
  done <"$NODES_CONFIG"
  UI_TIGHT_SECTION=1
  subsection "节点列表"
  printf '%s%s' "$C_BOLD" "$C_BRIGHT_CYAN"
  pad_right "$(ui_text '标签')" "$tag_width"; printf '  '; pad_right "$(ui_text '协议')" "$protocol_width"; printf '  '; pad_right "$(ui_text '传输路径')" "$path_width"
  printf '  '; pad_right "$(ui_text '端口')" 5; printf '  '; pad_right "$(ui_text 出站)" "$outbound_width"; printf '  WARP%s\n' "$C_RESET"
  printf -v tag_rule '%*s' "$tag_width" ''
  printf -v path_rule '%*s' "$path_width" ''
  printf -v outbound_rule '%*s' "$outbound_width" ''
  printf '%s%s  --------  %s  -----  %s  ------%s\n' "$C_DIM" "${tag_rule// /-}" "${path_rule// /-}" "${outbound_rule// /-}" "$C_RESET"
  while read_node tag protocol path port socks mode; do
    printf '%s' "$C_BRIGHT_WHITE"; pad_right "$tag" "$tag_width"; printf '%s  %s' "$C_RESET" "$C_BRIGHT_BLUE"
    pad_right "$(protocol_label "$protocol")" "$protocol_width"; printf '%s  %s' "$C_RESET" "$C_BRIGHT_WHITE"; pad_right "$path" "$path_width"
    printf '%s  %s' "$C_RESET" "$C_BRIGHT_MAGENTA"; pad_right "$port" 5; printf '%s  %s' "$C_RESET" "$C_BRIGHT_MAGENTA"
    pad_right "${outbounds[index]}" "$outbound_width"
    index=$((index + 1))
    printf '%s  %s\n' "$C_RESET" "${mode^}"
  done <"$NODES_CONFIG"
}

# An empty old tag appends a row. An empty replacement removes it.
write_node_change() {
  local wanted="$1" replacement="$2" candidate
  candidate="$(mktemp "${NODES_CONFIG}.XXXXXX")" || return 1
  if ! NODE_WANTED="$wanted" NODE_ROW="$replacement" awk -F'|' '
    BEGIN { wanted=ENVIRON["NODE_WANTED"]; row=ENVIRON["NODE_ROW"] }
    ("x" $1) == ("x" wanted) { found=1; if (length(row)) print row; next }
    { print }
    END { if (!length(wanted)) print row; else if (!found) exit 1 }
  ' "$NODES_CONFIG" >"$candidate" || ! (NODES_CONFIG="$candidate"; validate_nodes_config); then
    rm -f -- "$candidate"
    return 1
  fi
  begin_config_change
  if ! mv -f -- "$candidate" "$NODES_CONFIG"; then
    rm -f -- "$candidate"
    die "无法写入节点配置."
  fi
}

add_node_profile() {
  local tag protocol path port socks default_port
  brand "${PROJECT_NAME} · 添加节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  default_port="$(next_node_port)"
  section "节点参数"
  read_input "节点标签: " tag
  valid_node_tag "$tag" || die "节点标签无效: 不能为空, 首尾不能留空, 且不能包含 | 或控制字符."
  ! AGS_TAG="$tag" awk -F'|' 'BEGIN {tag=ENVIRON["AGS_TAG"]} $1 == tag {found=1} END {exit !found}' "$NODES_CONFIG" || die "节点标签已存在: ${tag}"
  read_input "节点协议 [VLESS/VMess/Trojan]: " protocol
  protocol="${protocol,,}"
  [[ "$protocol" =~ ^(vless|vmess|trojan)$ ]] || die "节点协议无效 · 仅支持 VLESS / VMess / Trojan"
  read_input "传输路径 [/path]: " path
  valid_path "$path" || die "WS 路径无效 · 必须以 / 开头"
  ! awk -F'|' -v path="$path" '$3 == path {found=1} END {exit !found}' "$NODES_CONFIG" || die "WS 路径冲突 · ${path} 已被其他节点使用"
  read_input "监听端口 [${default_port}]: " port
  port="${port:-$default_port}"
  port="$(normalize_port "$port")" || die "本地端口无效 · 端口范围必须为 1-65535"
  ((10#$port != 10#$ORIGIN_PORT)) || die "本地端口冲突 · ${port} 被 Argo 回源占用"
  ((10#$port != 10#$STATS_API_PORT)) || die "本地端口冲突 · ${port} 被 Clash API 占用"
  { [[ "$WARP_ENABLED" != "1" ]] || ((10#$port != 10#$WARP_PROXY_PORT)); } ||
    die "本地端口冲突 · ${port} 被 WARP SOCKS5 占用"
  ! awk -F'|' -v port="$port" '$4 == port {found=1} END {exit !found}' "$NODES_CONFIG" || die "本地端口冲突 · ${port} 已被占用"
  menu_hint "[HTTP] http://user:pass@host:port"
  menu_hint "[SOCKS5] socks5://user:pass@host:port"
  read_input "节点代理 [默认直连]: " socks
  [[ "${socks,,}" != direct ]] || socks=""
  is_direct_outbound "$socks" || valid_node_proxy "$socks" || die "节点代理无效 · 使用 http://user:pass@host:port 或 socks5://user:pass@host:port, 或留空使用 direct"
  if is_direct_outbound "$socks"; then
    select_node_egress "$socks" || return 0
    socks="$NODE_EGRESS"
  fi
  write_node_change "" "$tag|$protocol|$path|$port|$socks|global|||" || return 1
  apply_runtime_config "节点已添加: ${tag}"
}

change_origin_port() {
  local value temp next_port
  brand "${PROJECT_NAME} · Argo 回源" default
  subsection "当前配置"
  key_value "回源地址" "127.0.0.1:${ORIGIN_PORT}"
  section "修改配置"
  begin_config_change
  read_input "Argo Tunnel 回源端口 [${ORIGIN_PORT}]: " value
  value="${value:-$ORIGIN_PORT}"
  valid_port "$value" || die "Argo 回源端口无效 · 端口范围必须为 1-65535"
  ((10#$value != 10#$STATS_API_PORT)) || die "Argo 回源端口冲突 · ${value} 被 Clash API 占用"
  next_port="$((10#$value + 1))"
  ((next_port + $(wc -l <"$NODES_CONFIG") - 1 <= 65535)) ||
    die "端口过大, 无法为全部节点顺延监听端口."
  ! ((10#$STATS_API_PORT >= next_port && 10#$STATS_API_PORT < next_port + $(wc -l <"$NODES_CONFIG"))) ||
    die "顺延后的节点端口会占用流量统计 API 端口 ${STATS_API_PORT}."
  if [[ "$WARP_ENABLED" == "1" ]]; then
    ((10#$WARP_PROXY_PORT != 10#$value)) ||
      die "Argo 回源端口会占用 WARP SOCKS5 端口 ${WARP_PROXY_PORT}."
    ! ((10#$WARP_PROXY_PORT >= next_port && 10#$WARP_PROXY_PORT < next_port + $(wc -l <"$NODES_CONFIG"))) ||
      die "顺延后的节点端口会占用 WARP SOCKS5 端口 ${WARP_PROXY_PORT}."
  fi
  temp="$(mktemp)"
  awk -F'|' -v OFS='|' -v port="$next_port" '{$4=port++; print}' "$NODES_CONFIG" >"$temp"
  install -m 600 "$temp" "$NODES_CONFIG"
  rm -f "$temp"
  ORIGIN_PORT="$value"
  apply_runtime_config
  green "Argo 回源已更新: 127.0.0.1:${ORIGIN_PORT}"
  yellow "请同步确认 Cloudflare Public Hostname Service 为 http://localhost:${ORIGIN_PORT}"
}

delete_node_profile() {
  local tag answer
  brand "${PROJECT_NAME} · 删除节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "删除操作"
  [[ "$(wc -l <"$NODES_CONFIG")" -gt 1 ]] || die "至少必须保留一个节点."
  read_input "节点标签: " tag
  AGS_WANTED="$tag" awk -F'|' 'BEGIN {wanted=ENVIRON["AGS_WANTED"]} $1 == wanted {found=1} END {exit !found}' "$NODES_CONFIG" || die "未找到节点: ${tag}"
  read_input "确认删除节点 ${tag}? [y/N]: " answer
  is_confirmed "$answer" || { yellow "已取消删除 · 配置未变更"; return 0; }
  write_node_change "$tag" "" || return 1
  apply_runtime_config "节点已删除: ${tag}"
}

edit_node_profile() {
  local mode domains sites family
  local wanted tag protocol path port socks new_tag new_protocol new_path new_port new_socks
  brand "${PROJECT_NAME} · 修改节点" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "选择节点"
  tag=""
  read_input "节点标签: " wanted
  while read_node tag protocol path port socks mode domains sites family; do
    [[ "$tag" == "$wanted" ]] && break
  done <"$NODES_CONFIG"
  [[ "${tag:-}" == "$wanted" ]] || die "未找到节点: ${wanted}"
  section "新的节点参数"
  read_input "节点标签 [${tag}]: " new_tag
  new_tag="${new_tag:-$tag}"
  valid_node_tag "$new_tag" || die "节点标签无效: 不能为空, 首尾不能留空, 且不能包含 | 或控制字符."
  ! AGS_WANTED="$wanted" AGS_VALUE="$new_tag" awk -F'|' 'BEGIN {wanted=ENVIRON["AGS_WANTED"]; value=ENVIRON["AGS_VALUE"]} $1 != wanted && $1 == value {found=1} END {exit !found}' "$NODES_CONFIG" || die "节点标签已存在: ${new_tag}"
  tag="$new_tag"
  read_input "节点协议 [$(protocol_label "$protocol")]: " new_protocol
  new_protocol="${new_protocol:-$protocol}"; new_protocol="${new_protocol,,}"
  [[ "$new_protocol" =~ ^(vless|vmess|trojan)$ ]] || die "节点协议无效 · 仅支持 VLESS / VMess / Trojan"
  protocol="$new_protocol"
  read_input "传输路径 [${path}]: " new_path
  new_path="${new_path:-$path}"
  valid_path "$new_path" || die "WS 路径无效 · 必须以 / 开头"
  ! AGS_WANTED="$wanted" awk -F'|' -v value="$new_path" 'BEGIN {wanted=ENVIRON["AGS_WANTED"]} $1 != wanted && $3 == value {found=1} END {exit !found}' "$NODES_CONFIG" || die "WS 路径冲突 · ${new_path} 已被其他节点使用"
  path="$new_path"
  read_input "监听端口 [${port}]: " new_port
  new_port="${new_port:-$port}"
  new_port="$(normalize_port "$new_port")" || die "本地端口无效 · 端口范围必须为 1-65535"
  ((10#$new_port != 10#$ORIGIN_PORT)) || die "本地端口冲突 · ${new_port} 被 Argo 回源占用"
  ((10#$new_port != 10#$STATS_API_PORT)) || die "本地端口冲突 · ${new_port} 被 Clash API 占用"
  { [[ "$WARP_ENABLED" != "1" ]] || ((10#$new_port != 10#$WARP_PROXY_PORT)); } ||
    die "本地端口冲突 · ${new_port} 被 WARP SOCKS5 占用"
  ! AGS_WANTED="$wanted" awk -F'|' -v value="$new_port" 'BEGIN {wanted=ENVIRON["AGS_WANTED"]} $1 != wanted && $4 == value {found=1} END {exit !found}' "$NODES_CONFIG" || die "本地端口冲突 · ${new_port} 已被占用"
  port="$new_port"
  menu_hint "[HTTP] http://user:pass@host:port"
  menu_hint "[SOCKS5] socks5://user:pass@host:port"
  menu_hint "Direct · 恢复直连"
  local proxy_type=Direct
  case "$socks" in
    http://*) proxy_type=HTTP ;;
    socks5://*) proxy_type=SOCKS5 ;;
  esac
  read_input "节点代理 [已配置 $proxy_type]: " new_socks
  [[ "${new_socks,,}" == direct ]] && new_socks="" || new_socks="${new_socks:-$socks}"
  is_direct_outbound "$new_socks" || valid_node_proxy "$new_socks" || die "节点代理无效 · 使用 http://user:pass@host:port 或 socks5://user:pass@host:port, 或输入 Direct"
  if is_direct_outbound "$new_socks"; then
    select_node_egress "$new_socks" || return 0
    new_socks="$NODE_EGRESS"
  fi
  socks="$new_socks"
  write_node_change "$wanted" "$tag|$protocol|$path|$port|$socks|$mode|$domains|$sites|$family" || return 1
  apply_runtime_config "节点已修改: ${tag}"
}

is_warp_keyword() {
  [[ "${1,,}" =~ ^[[:space:]]*$2[[:space:]]*$ ]]
}

edit_warp_rules() {
  local name title label add_prompt delete_prompt normalizer missing empty input normalized current result rule
  local -a rules
  case "$1" in
    domains)
      title="WARP 域名"; name="域名规则"; label="域名"
      add_prompt="新增域名 [逗号分隔]: "; delete_prompt="要删除的域名: "
      normalizer=normalize_warp_domains
      missing="当前没有 WARP 域名."; empty="新增域名不能为空."
      ;;
    geosites)
      title="WARP geosite"; name="geosite 规则"; label="分类"
      add_prompt="新增分类 [逗号分隔: google,openai]: "; delete_prompt="要删除的分类: "
      normalizer=normalize_warp_geosites
      missing="当前没有 geosite 分类."; empty="geosite 分类不能为空."
      ;;
  esac
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  local -n configured="$2"
  current="$("$normalizer" "$configured")" || return 1
  brand "${PROJECT_NAME} · $title" default
  subsection "当前规则"
  key_value "$name" "${current:-无}"
  section "规则操作"
  menu_item 1 "添加${label}"
  menu_item 2 "删除${label}"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "
  case "$REPLY" in
    1)
      if [[ "$1" == geosites ]]; then
        menu_hint_link "geosite url" "https://github.com/SagerNet/sing-geosite/tree/rule-set"
      fi
      read_input "$add_prompt" input || return 1
      normalized="$("$normalizer" "$input")" || return 1
      [[ -n "$normalized" ]] || die "$empty"
      result="$("$normalizer" "${current},${normalized}")" || return 1
      ;;
    2)
      [[ -n "$current" ]] || die "$missing"
      read_input "$delete_prompt" input || return 1
      normalized="$("$normalizer" "$input")" || return 1
      [[ -n "$normalized" ]] || die "${label}不能为空."
      [[ "$normalized" != *,* ]] || die "每次只能删除一个${label}."
      [[ ",$current," == *",$normalized,"* ]] || die "未找到${label}: ${normalized}"
      result=""
      IFS=',' read -ra rules <<<"$current"
      for rule in "${rules[@]}"; do
        [[ "$rule" == "$normalized" ]] || result+="${result:+,}${rule}"
      done
      ;;
    0) exit 0 ;;
    *) die "无效选项: ${REPLY:-空}(请输入 0, 1 或 2)" ;;
  esac
  configured="$result"
}

configure_warp_rules() {
  local -n global_rules="$2"
  local edited_rules="$global_rules"
  edit_warp_rules "$1" edited_rules || return 1
  [[ "$edited_rules" != "$global_rules" ]] || return 0
  begin_config_change
  global_rules="$edited_rules"
  apply_runtime_config
}

select_warp_egress() {
  local -n selected_family="$1"
  if [[ -n "${2:-}" ]]; then
    after_menu_selection
    brand "WARP 出口" default "$2"
  else
    brand "${PROJECT_NAME} · WARP 出口" default
  fi
  key_value "当前出口" "warp-${selected_family/ipv/IPv}"
  section "出口选择"
  menu_item 1 "warp-IPv4"
  menu_item 2 "warp-IPv6"
  menu_item 0 "退出脚本"
  ui_line
  read_input "请选择 [默认]: " REPLY || exit 0
  if [[ "$REPLY" =~ ^[0-9]+$ ]]; then after_menu_selection; fi
  case "$REPLY" in
    "") ;;
    1) selected_family=ipv4 ;;
    2) selected_family=ipv6 ;;
    *) die "WARP 出口选项无效." ;;
  esac
}

configure_warp_egress() {
  local family="$WARP_IP_FAMILY"
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  select_warp_egress family || return 1
  [[ -n "$REPLY" ]] || return 0
  begin_config_change
  WARP_IP_FAMILY="$family"
  apply_runtime_config "WARP 出口已更新"
}

configure_client_fingerprint() {
  local choice fingerprint
  brand "${PROJECT_NAME} · 客户端指纹" default
  key_value "当前指纹" "$CLIENT_FINGERPRINT"
  section "指纹选择"
  menu_item 1 "chrome (默认)"
  menu_item 2 "firefox"
  menu_item 0 "退出脚本"
  ui_line
  read_input "请选择 [默认]: " choice
  [[ -n "$choice" ]] || return 0
  if [[ "$choice" =~ ^[0-9]+$ ]]; then after_menu_selection; fi
  case "$choice" in
    1) fingerprint=chrome ;;
    2) fingerprint=firefox ;;
    *) die "客户端指纹选项无效." ;;
  esac
  begin_config_change
  CLIENT_FINGERPRINT="$fingerprint"
  apply_runtime_config "客户端指纹已更新"
}

read_warp_egress() {
  local -n configured_family="$1"
  local input
  read_input "WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-${WARP_IP_FAMILY/ipv/IPv}]: " input || return 1
  case "${input,,}" in
    "") configured_family="$WARP_IP_FAMILY" ;;
    warp-ipv4) configured_family=ipv4 ;;
    warp-ipv6) configured_family=ipv6 ;;
    *) die "WARP 出口选项无效." ;;
  esac
}

edit_node_rules() {
  local normalize="$1" current="$2" input="$3" item rule
  local -a edits
  IFS=',' read -ra edits <<<"$input"
  for item in "${edits[@]}"; do
    item="${item//[[:space:]]/}"
    [[ -n "$item" ]] || continue
    rule="$("$normalize" "${item#[+-]}")" || return 1
    [[ -n "$rule" ]] || return 1
    if [[ "$item" == -* ]]; then
      current=",$current,"
      current="${current/,$rule,/,}"
      current="${current#,}"
      current="${current%,}"
    elif [[ ",$current," != *",$rule,"* ]]; then
      current+="${current:+,}$rule"
    fi
  done
  printf '%s\n' "$current"
}

edit_node_warp() {
  local wanted tag protocol path port socks mode domains sites family node_policy
  [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
  brand "${PROJECT_NAME} · 节点 WARP" default
  validate_environment
  validate_nodes_config
  list_node_profiles
  section "选择节点"
  read_input "节点标签: " wanted
  [[ -n "$wanted" ]] || die "节点标签不能为空."
  while read_node tag protocol path port socks mode domains sites family <&3; do
    [[ "$tag" == "$wanted" ]] || continue
    subsection "当前配置"
    key_value "WARP 分流" "${mode^}"
    if [[ "$mode" == custom ]]; then
      key_value "域名规则" "${domains:-无}"
      key_value "geosite 规则" "${sites:-无}"
      key_value "WARP 出口" "${family/warp:ipv/warp-IPv}"
    fi
    select_node_warp "$family" "$domains" "$sites" "$mode" || return 0
    [[ "$node_policy" != "$mode|$domains|$sites|$family" ]] || return 0
    write_node_change "$wanted" "$tag|$protocol|$path|$port|$socks|$node_policy" || return 1
    apply_runtime_config "节点已修改: ${tag}"
    return
  done 3<"$NODES_CONFIG"
  die "未找到节点: ${wanted}"
}

select_node_warp() {
  local family="${1:-}" domains="${2:-}" sites="${3:-}" mode="${4:-global}" choice input
  section "WARP 分流"
  menu_hint "Global · 跟随全局"
  menu_hint "Custom · 独立设置"
  menu_hint "Off    · 跳过 WARP"
  read_input "分流模式 [${mode^}]: " choice || return 1
  choice="${choice:-$mode}"
  case "${choice,,}" in
    global) node_policy="global|||" ;;
    custom)
      family="${family#warp:}"
      family="${family:-ipv4}"
      menu_hint "逗号分隔, + 添加, - 删除, 省略符号则添加."
      menu_hint "All 匹配全部目标, None 清空当前项."
      read_input "域名规则 [${domains:-无}]: " input || return 1
      if is_warp_keyword "$input" all; then domains=all; sites=""
      elif is_warp_keyword "$input" none; then domains=""
      else domains="$(edit_node_rules normalize_warp_domains "$domains" "$input")" || die "节点 WARP 配置无效."; fi
      if [[ "$domains" != all ]]; then
        menu_hint "geosite · https://xtls.github.io/en/tools/geofileviewer.html"
        read_input "geosite 规则 [${sites:-无}]: " input || return 1
        if is_warp_keyword "$input" none; then sites=""
        else sites="$(edit_node_rules normalize_warp_geosites "$sites" "$input")" || die "节点 WARP 配置无效."; fi
      fi
      read_input "WARP 出口 [warp-IPv4 / warp-IPv6; 默认 warp-IP${family#ip}]: " input || return 1
      case "${input,,}" in
        "") ;;
        warp-ipv4|warp-ipv6) family="${input,,}"; family="${family#warp-}" ;;
        *) die "WARP 出口选项无效." ;;
      esac
      node_policy="$(normalize_node_warp_rule "$family" "$domains" "$sites")" || die "节点 WARP 配置无效."
      ;;
    off) node_policy="off|||" ;;
    *) die "分流模式无效." ;;
  esac
}

configure_warp() {
  local default_port choice port targets geosites answer family
  brand "${PROJECT_NAME} · WARP 分流" back
  subsection "当前状态"
  state_value "WARP" "$(warp_status)"
  key_value "SOCKS5" "127.0.0.1:${WARP_PROXY_PORT}"
  key_value "域名规则" "${WARP_DOMAINS:-无}"
  key_value "geosite 规则" "${WARP_GEOSITES:-无}"
  key_value "WARP 出口" "warp-${WARP_IP_FAMILY/ipv/IPv}"
  subsection "WARP 开关"
  menu_item 1 "启用 WARP"
  menu_item 2 "停用 WARP"
  section "分流规则"
  menu_item 3 "域名规则"
  menu_item 4 "geosite 规则"
  section "出口选择"
  menu_item 5 "WARP 出口"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
      1)
        brand "${PROJECT_NAME} · WARP 配置" default
        subsection "当前配置"
        state_value "WARP" "$(warp_status)"
        key_value "SOCKS5 端口" "$WARP_PROXY_PORT"
        key_value "域名规则" "${WARP_DOMAINS:-无}"
        key_value "geosite 规则" "${WARP_GEOSITES:-无}"
        key_value "WARP 出口" "warp-${WARP_IP_FAMILY/ipv/IPv}"
        section "修改配置"
        default_port="$(peer_warp_port)" || return 1
        default_port="${default_port:-$WARP_PROXY_PORT}"
        read_input "WARP 本地 SOCKS5 端口 [${default_port}]: " port
        port="${port:-$default_port}"
        port="$(normalize_port "$port")" || die "WARP 代理端口无效."
        ((10#$port != 10#$ORIGIN_PORT)) || die "WARP 代理端口不能占用 Argo 回源端口 ${ORIGIN_PORT}."
        ((10#$port != 10#$STATS_API_PORT)) || die "WARP 代理端口不能占用流量统计 API 端口 ${STATS_API_PORT}."
        ! awk -F'|' -v port="$port" '$4 == port {found=1} END {exit !found}' "$NODES_CONFIG" ||
          die "WARP 代理端口不能占用节点监听端口 ${port}."
        menu_hint "逗号分隔"
        read_input "域名规则 [默认]: " targets
        targets="${targets:-$WARP_DOMAINS}"
        targets="$(normalize_warp_domains "$targets")"
        menu_hint_link "geosite url" "https://github.com/SagerNet/sing-geosite/tree/rule-set"
        read_input "geosite 规则 [默认]: " geosites
        geosites="$(normalize_warp_geosites "${geosites:-$WARP_GEOSITES}")"
        read_warp_egress family || return 0
        confirm_warp_install || return 1
        begin_config_change
        WARP_ENABLED=1; WARP_PROXY_PORT="$port"; WARP_DOMAINS="$targets"; WARP_GEOSITES="$geosites"
        WARP_IP_FAMILY="$family"
        apply_runtime_config "配置已生效" auto
        ;;
      2)
        [[ "$WARP_ENABLED" == 1 ]] || die "请先启用 WARP 分流."
        read_input "确认停用 WARP 分流? [y/N]: " answer
        is_confirmed "$answer" || { yellow "已取消修改 · 配置未变更"; return 0; }
        begin_config_change
        WARP_ENABLED=0
        apply_runtime_config "WARP 分流已停用"
        ;;
      3) configure_warp_rules domains WARP_DOMAINS ;;
      4) configure_warp_rules geosites WARP_GEOSITES ;;
      5) configure_warp_egress ;;
      0) exit 0 ;;
      *) die "无效选项: ${choice:-空}(请输入 0 到 5)" ;;
  esac
}

install_tcp_brutal_module() {
  local answer installer module_archive actual_sha supported=0 packages
  tcp_brutal_preflight && supported=1
  brand "${PROJECT_NAME} · TCP Brutal 安装" default
  subsection "内核预检"
  key_value "当前内核" "${TCP_BRUTAL_CHECKED_KERNEL:-未知}"
  if ((supported)); then
    green "当前内核支持安装 TCP Brutal DKMS 模块."
    key_value "内核头文件" "$TCP_BRUTAL_HEADERS_STATE"
    [[ -z "$TCP_BRUTAL_SUPPORT_WARNING" ]] || yellow "$TCP_BRUTAL_SUPPORT_WARNING"
  else
    red "$TCP_BRUTAL_SUPPORT_ERROR"
    if [[ "$TCP_BRUTAL_REMEDIATION" == "debian-kernel-upgrade" ]]; then
      guide_tcp_brutal_debian_kernel
    else
      menu_hint "当前环境无法安全安装 TCP Brutal, 未执行任何变更."
    fi
    return 0
  fi
  detect_tcp_brutal
  if [[ "$IS_BRUTAL" == "true" ]]; then
    state_value "模块状态" "已加载 · 将检查更新"
  else
    state_value "模块状态" "未安装或未加载"
  fi
  section "安装说明"
  menu_hint "来源: apernet/tcp-brutal 官方 DKMS 安装器"
  menu_hint "将安装 DKMS, 当前内核头文件并配置开机加载."
  read_input "确认安装或更新 TCP Brutal? [y/N]: " answer
  is_confirmed "$answer" || { yellow "已取消 TCP Brutal 安装."; return 0; }

  info "正在刷新 APT 并复核当前内核的官方安装条件..."
  apt-get update || die "APT 软件包索引更新失败, 无法复核 TCP Brutal 安装条件."
  if ! tcp_brutal_preflight; then
    red "$TCP_BRUTAL_SUPPORT_ERROR"
    if [[ "$TCP_BRUTAL_REMEDIATION" == "debian-kernel-upgrade" ]]; then
      guide_tcp_brutal_debian_kernel 1
      return 0
    fi
    die "APT 刷新后当前内核仍不满足 TCP Brutal 安装条件."
  fi
  packages=(curl ca-certificates kmod dkms)
  DEBIAN_FRONTEND=noninteractive apt-get install -y "${packages[@]}" ||
    die "TCP Brutal 安装依赖准备失败."
  if [[ -n "$TCP_BRUTAL_HEADERS_PACKAGE" ]] &&
    ! DEBIAN_FRONTEND=noninteractive apt-get install -y "$TCP_BRUTAL_HEADERS_PACKAGE"; then
    red "当前运行内核的精确头文件安装失败: ${TCP_BRUTAL_HEADERS_PACKAGE}"
    if tcp_brutal_debian_system && tcp_brutal_debian_meta_packages >/dev/null; then
      guide_tcp_brutal_debian_kernel 1
      return 0
    fi
    die "无法安装当前内核的精确头文件, 未继续安装 TCP Brutal."
  fi
  tcp_brutal_headers_directory_exists "$TCP_BRUTAL_CHECKED_KERNEL" ||
    die "当前运行内核的匹配头文件安装后仍不可用: /lib/modules/${TCP_BRUTAL_CHECKED_KERNEL}/build"
  installer="$(mktemp)"
  download "https://raw.githubusercontent.com/${TCP_BRUTAL_REPO}/${TCP_BRUTAL_INSTALLER_REV}/scripts/install_dkms.sh" "$installer"
  actual_sha="$(sha256sum "$installer" | awk '{print $1}')"
  if [[ "$actual_sha" != "$TCP_BRUTAL_INSTALLER_SHA256" ]]; then
    rm -f "$installer"
    die "TCP Brutal 官方安装器 SHA256 校验失败."
  fi
  bash -n "$installer" || { rm -f "$installer"; die "TCP Brutal 官方安装器语法检查失败."; }
  chmod 700 "$installer"
  module_archive="$(mktemp --suffix=.tar.gz)"
  download "https://github.com/${TCP_BRUTAL_REPO}/releases/download/v${TCP_BRUTAL_VERSION}/tcp-brutal.dkms.tar.gz" "$module_archive"
  actual_sha="$(sha256sum "$module_archive" | awk '{print $1}')"
  if [[ "$actual_sha" != "$TCP_BRUTAL_DKMS_SHA256" ]]; then
    rm -f "$installer" "$module_archive"
    die "TCP Brutal DKMS 模块包 SHA256 校验失败."
  fi
  tar -tzf "$module_archive" >/dev/null || {
    rm -f "$installer" "$module_archive"
    die "TCP Brutal DKMS 模块包结构无效."
  }
  info "正在安装已固定并校验的 TCP Brutal v${TCP_BRUTAL_VERSION}..."
  # The pinned installer exits when tput cannot initialize its color sequences.
  if ! TERM=xterm bash "$installer" install --local "$module_archive" 2>&1 | plain_safe_journal; then
    rm -f "$installer" "$module_archive"
    die "TCP Brutal 官方安装器执行失败."
  fi
  rm -f "$installer" "$module_archive"
  detect_tcp_brutal
  [[ "$IS_BRUTAL" == "true" ]] || die "TCP Brutal 已安装但 brutal 模块未能加载."

  begin_config_change
  MULTIPLEX_ENABLED=1
  TCP_BRUTAL_ENABLED=1
  apply_runtime_config
  green "TCP Brutal 已安装并加载, 服务端与订阅配置已同步."
}

configure_transport_optimization() {
  local choice value new_up new_down answer
  brand "${PROJECT_NAME} · 传输优化" back
  subsection "当前状态"
  state_value "h2mux" "$(multiplex_status)"
  state_value "TCP Brutal" "$(tcp_brutal_status)"
  key_value "上传带宽" "${BRUTAL_UP_MBPS} Mbps"
  key_value "下载带宽" "${BRUTAL_DOWN_MBPS} Mbps"
  section "TCP Brutal"
  menu_item 1 "安装 / 更新 TCP Brutal"
  menu_item 2 "启用 TCP Brutal"
  menu_item 3 "停用 TCP Brutal"
  menu_item 4 "设置 Brutal 带宽"
  section "h2mux"
  menu_item 5 "启用 h2mux"
  menu_item 6 "停用 h2mux"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
      1) install_tcp_brutal_module ;;
      2)
        detect_tcp_brutal
        if [[ "$IS_BRUTAL" != "true" ]]; then
          die "服务器尚未加载 brutal 模块, 请先执行 '安装 / 更新 TCP Brutal'."
        fi
        begin_config_change
        MULTIPLEX_ENABLED=1
        TCP_BRUTAL_ENABLED=1
        apply_runtime_config
        green "TCP Brutal 已启用; h2mux 与 padding 已同步启用."
        ;;
      3)
        read_input "确认停用 TCP Brutal?模块将保留.[y/N]: " answer
        is_confirmed "$answer" || { yellow "已取消停用 · TCP Brutal 配置未变更"; return 0; }
        begin_config_change
        TCP_BRUTAL_ENABLED=0
        apply_runtime_config
        green "TCP Brutal 已停用; 内核模块仍保留."
        ;;
      5)
        begin_config_change
        MULTIPLEX_ENABLED=1
        apply_runtime_config
        green "h2mux 与 padding 已启用."
        ;;
      6)
        read_input "确认停用 h2mux?TCP Brutal 也会同时停用.[y/N]: " answer
        is_confirmed "$answer" || { yellow "已取消停用 · h2mux 与 TCP Brutal 配置未变更"; return 0; }
        begin_config_change
        MULTIPLEX_ENABLED=0
        TCP_BRUTAL_ENABLED=0
        apply_runtime_config
        green "h2mux, padding 与 TCP Brutal 已停用."
        ;;
      4)
        read_input "上传带宽 Mbps [${BRUTAL_UP_MBPS}]: " value
        new_up="${value:-$BRUTAL_UP_MBPS}"
        valid_bandwidth_mbps "$new_up" || die "上传带宽无效, 请输入 1 到 100000 的整数."
        read_input "下载带宽 Mbps [${BRUTAL_DOWN_MBPS}]: " value
        new_down="${value:-$BRUTAL_DOWN_MBPS}"
        valid_bandwidth_mbps "$new_down" || die "下载带宽无效, 请输入 1 到 100000 的整数."
        begin_config_change
        BRUTAL_UP_MBPS="$new_up"
        BRUTAL_DOWN_MBPS="$new_down"
        apply_runtime_config
        ;;
      0) exit 0 ;;
      *) die "传输优化选项无效 · 请输入 0 到 6" ;;
  esac
}

configure_node_egress() {
  local ipv4_details ipv6_details ipv4_ip ipv6_ip choice selected_family
  local old_family="${OUTBOUND_IP_FAMILY:-auto}"
  detect_public_ips
  ipv4_details="$(public_ipv4_details 2>/dev/null || true)"
  ipv6_details="$(public_ipv6_details 2>/dev/null || true)"
  [[ -n "$ipv4_details" ]] && IFS='|' read -r ipv4_ip _ _ _ <<<"$ipv4_details"
  [[ -n "$ipv6_details" ]] && IFS='|' read -r ipv6_ip _ _ _ <<<"$ipv6_details"

  brand "${PROJECT_NAME} · 节点落地 IP" back
  subsection "公网出口检测"
  ip_value "VPS IPv4" "${ipv4_ip:-$(public_ip_missing 4)}"
  ip_value "VPS IPv6" "${ipv6_ip:-$(public_ip_missing 6)}"
  if [[ -n "$ipv4_details" && -n "$ipv6_details" ]]; then
    section "选择 direct 出站地址族"
    case "$old_family" in
      auto) selected_family="IPv4(默认)" ;;
      ipv4) selected_family="IPv4" ;;
      ipv6) selected_family="IPv6" ;;
    esac
    state_value "当前落地 IP" "$selected_family"
    menu_item 1 "IPv4 直连出站"
    menu_item 2 "IPv6 直连出站"
    menu_item 0 "退出脚本"
    ui_line
    read_choice "请选择节点落地 IP: "; choice="$REPLY"
    case "$choice" in
      1) selected_family=ipv4 ;;
      2) selected_family=ipv6 ;;
      0) exit 0 ;;
      *) die "无效选项(请输入 0, 1 或 2)" ;;
    esac
    if [[ "$old_family" == "$selected_family" ]]; then
      yellow "节点落地 IP 未变更 · 当前为 ${selected_family^^} 直连出站"
      return 0
    fi
  elif [[ -n "$ipv4_details" ]]; then
    selected_family=ipv4
    state_value "可用落地 IP" "仅检测到 IPv4 · 自动使用 IPv4"
    [[ "$old_family" == ipv6 ]] && yellow "IPv6 出口不可用 · 已改用 IPv4 直连"
  elif [[ -n "$ipv6_details" ]]; then
    selected_family=ipv6
    state_value "可用落地 IP" "仅检测到 IPv6 · 自动使用 IPv6"
    [[ "$old_family" == ipv4 ]] && yellow "IPv4 出口不可用 · 已改用 IPv6 直连"
  else
    state_value "公网出口" "公网 IP 查询失败 · 无法确认 IPv4/IPv6"
    menu_hint "探测未成功, 配置未变更."
    return 0
  fi

  [[ "$old_family" == "$selected_family" ]] && return 0
  begin_config_change
  OUTBOUND_IP_FAMILY="$selected_family"
  apply_runtime_config "节点 direct 出站已切换为 ${selected_family^^}"
}


manage_config() {
  local choice value endpoint
  require_root
  load_env
  [[ -f "$ENV_FILE" ]] || die "${PROJECT_NAME} 尚未安装."
  ensure_nodes_config
  brand "${PROJECT_NAME} · 配置中心" back
  subsection "Argo Tunnel"
  menu_item 1 "Token 与域名"
  menu_item 2 "优选入口"
  menu_item 3 "回源端口"
  menu_item 4 "全局 UUID"
  section "节点管理"
  menu_item 5 "节点列表"
  menu_item 6 "添加节点"
  menu_item 7 "修改节点"
  menu_item 8 "删除节点"
  menu_item 9 "节点 WARP"
  section "路由分流"
  menu_item 10 "WARP 分流"
  section "传输优化"
  menu_item 11 "h2mux / TCP Brutal"
  section "网络出站"
  menu_item 12 "节点落地 IP"
  menu_item 13 "客户端指纹"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
      1)
        brand "${PROJECT_NAME} · Token / 域名" default
        subsection "当前配置"
        key_value "Argo 域名" "$ARGO_DOMAIN"
        state_value "Token 状态" "$([[ -n "$ARGO_TOKEN" ]] && ui_printf '已配置' || ui_printf '未配置')"
        section "修改配置"
        begin_config_change
        read_input "Argo Token [$([[ -n "$ARGO_TOKEN" ]] && printf '已配置' || printf '必填')]: " value
        ARGO_TOKEN="${value:-$ARGO_TOKEN}"
        read_input "Argo 域名 [${ARGO_DOMAIN}]: " value
        ARGO_DOMAIN="${value:-$ARGO_DOMAIN}"
        valid_argo_token "$ARGO_TOKEN" || die "Argo Token 无效 · Token 格式检查未通过"
        valid_domain "$ARGO_DOMAIN" || die "Argo 域名无效 · 请输入有效域名"
        apply_runtime_config
        ;;
      2)
        brand "${PROJECT_NAME} · 优选入口" default
        subsection "当前配置"
        endpoint_value "当前入口" "$SERVER" "$SERVER_PORT"
        section "修改配置"
        begin_config_change
        read_input "优选入口 [${SERVER}:${SERVER_PORT}]: " endpoint
        endpoint="${endpoint:-${SERVER}:${SERVER_PORT}}"
        parse_endpoint "$endpoint"
        apply_runtime_config
        ;;
      3) change_origin_port ;;
      4)
        brand "${PROJECT_NAME} · 全局 UUID" default
        subsection "当前配置"
        key_value "全局 UUID" "$UUID"
        section "修改配置"
        begin_config_change
        read_input "全局 UUID [${UUID}]: " value
        value="${value:-$UUID}"
        valid_uuid "$value" || die "UUID 无效 · 请输入标准 8-4-4-4-12 UUID"
        UUID="$value"
        apply_runtime_config
        ;;
      5) validate_environment && validate_nodes_config && list_node_profiles ;;
      6) add_node_profile ;;
      7) edit_node_profile ;;
      8) delete_node_profile ;;
      9) edit_node_warp ;;
      10) configure_warp ;;
      11) configure_transport_optimization ;;
      12) configure_node_egress ;;
      13) configure_client_fingerprint ;;
      0) exit 0 ;;
      *) die "无效选项: ${choice:-空}(请输入 0 到 13)" ;;
  esac
}

backup_project() {
  local output="${1:-}" backup_dir temp_archive stage manifest_dir
  require_root
  [[ -f "$MANAGED_FILE" ]] || die "缺少项目所有权标记, 拒绝备份."
  [[ -f "$NODES_CONFIG" ]] || die "节点配置不存在: ${NODES_CONFIG}"
  load_env
  brand "${PROJECT_NAME} · 备份节点配置" default
  subsection "备份配置"
  key_value "节点配置" "$NODES_CONFIG"
  key_value "默认目录" "$BACKUP_DIR"
  validate_nodes_config
  if [[ -z "$output" ]]; then
    read_input "备份位置 [dir/.tar.gz | ${BACKUP_DIR}]: " output
    output="${output:-$BACKUP_DIR}"
  fi
  if [[ "$output" != *.tar.gz ]]; then
    backup_dir="${output%/}"
    [[ -n "$backup_dir" ]] || backup_dir="/"
    [[ "$backup_dir" == /* ]] || die "备份文件夹必须使用绝对路径."
    [[ "$backup_dir" != "$WORK_DIR" ]] || die "备份不能直接保存到项目根目录."
    if [[ "$backup_dir" == "$WORK_DIR/"* && "$backup_dir" != "$BACKUP_DIR" ]]; then
      die "项目目录内仅允许使用默认备份目录 ${BACKUP_DIR}."
    fi
    install -d -m 700 "$backup_dir"
    output="${backup_dir}/argo-singbox-nodes-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
  fi
  [[ "$output" == /* ]] || die "备份路径必须使用绝对路径."
  [[ "$output" != "$WORK_DIR" ]] || die "备份不能直接保存到项目根目录."
  if [[ "$output" == "$WORK_DIR/"* && "$output" != "$BACKUP_DIR/"* ]]; then
    die "项目目录内仅允许使用默认备份目录 ${BACKUP_DIR}."
  fi
  install -d -m 700 "$(dirname "$output")"
  [[ "$output" == *.tar.gz ]] || die "备份文件必须以 .tar.gz 结尾."
  stage="$(mktemp -d)"
  manifest_dir="${stage}/argo-singbox-nodes-backup"
  install -d -m 700 "$manifest_dir"
  install -m 600 "$NODES_CONFIG" "${manifest_dir}/nodes.conf"
  {
    printf 'type=nodes\n'
    printf 'project=%s\n' "$PROJECT_NAME"
    printf 'version=%s\n' "$VERSION"
    printf 'created_at=%s\n' "$(date -Iseconds)"
    printf 'source=%s\n' "$NODES_CONFIG"
  } >"${manifest_dir}/manifest"
  chmod 600 "${manifest_dir}/manifest"
  temp_archive="$(mktemp --suffix=.tar.gz)"
  info "正在创建节点配置备份..."
  if ! tar -C "$stage" -czf "$temp_archive" "argo-singbox-nodes-backup"; then
    rm -rf "$stage"
    rm -f "$temp_archive"
    die "备份归档创建失败."
  fi
  rm -rf "$stage"
  mv -f "$temp_archive" "$output"
  chmod 600 "$output"
  printf '\n'
  green "节点配置备份完成: ${output}"
}

validate_backup_archive() {
  local archive="$1" members details
  gzip -t "$archive" 2>/dev/null || die "备份归档 gzip 校验失败."
  members="$(tar -tzf "$archive" 2>/dev/null)" || die "无法读取备份归档目录."
  [[ -n "$members" ]] || die "备份归档为空."
  if grep -E '(^|/)\.\.(/|$)|^/' <<<"$members" | grep -q .; then
    die "备份归档包含越界路径, 拒绝恢复."
  fi
  details="$(tar -tvzf "$archive" 2>/dev/null)" || die "无法读取备份归档目录."
  if awk 'substr($1,1,1) !~ /^[-d]$/ {bad=1} END {exit !bad}' <<<"$details"; then
    die "备份归档包含符号链接或其他特殊文件, 拒绝恢复."
  fi
  if ! grep -Eq '^argo-singbox-nodes-backup/nodes\.conf$' <<<"$members"; then
    die "备份归档不包含可恢复的节点配置 nodes.conf."
  fi
}

restore_project() (
  local archive="${1:-}" stage archive_copy latest nodes_source candidate=""
  require_root
  brand "${PROJECT_NAME} · 恢复节点配置" default
  subsection "恢复来源"
  key_value "默认目录" "$BACKUP_DIR"
  if [[ -z "$archive" ]]; then
    read_input "备份来源 [file/dir | ${BACKUP_DIR}]: " archive
    archive="${archive:-$BACKUP_DIR}"
  fi
  if [[ -d "$archive" ]]; then
    latest="$(find "$archive" -maxdepth 1 -type f -name 'argo-singbox-nodes-backup-*.tar.gz' \
      -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -n1 | cut -d' ' -f2-)"
    [[ -n "$latest" ]] || die "备份目录中没有可恢复的归档: ${archive}"
    archive="$latest"
    info "使用最新备份: ${archive}"
  fi
  [[ -f "$archive" ]] || die "备份文件不存在: ${archive}"
  [[ -f "$MANAGED_FILE" ]] || die "当前 ${WORK_DIR} 缺少项目所有权标记, 拒绝恢复节点配置."
  load_env
  stage="$(mktemp -d)" || die "无法创建临时恢复目录."
  trap 'rm -f -- "$candidate"; rm -rf -- "$stage"' EXIT
  archive_copy="$stage/backup.tar.gz"
  cp -- "$archive" "$archive_copy" || die "无法读取备份归档."
  info "正在校验备份归档..."
  validate_backup_archive "$archive_copy"
  mkdir -- "$stage/extracted" || die "无法创建临时恢复目录."
  tar --no-same-owner --no-same-permissions -xzf "$archive_copy" -C "$stage/extracted" ||
    die "无法解压备份归档."
  nodes_source="$stage/extracted/argo-singbox-nodes-backup/nodes.conf"
  [[ -f "$nodes_source" ]] || die "备份结构中缺少 nodes.conf."
  (NODES_CONFIG="$nodes_source"; validate_nodes_config) || die "备份节点配置无效."
  begin_config_change
  info "正在恢复节点配置..."
  if ! candidate="$(mktemp "${NODES_CONFIG}.XXXXXX")" ||
    ! install -m 600 "$nodes_source" "$candidate" ||
    ! mv -f -- "$candidate" "$NODES_CONFIG"; then
    cancel_config_change
    die "无法写入恢复后的节点配置."
  fi
  apply_runtime_config || return 1
  printf '\n'
  green "节点配置恢复完成: ${archive}"
)

backup_restore_menu() {
  local choice
  require_root
  brand "${PROJECT_NAME} · 备份恢复" back
  subsection "当前配置"
  key_value "节点配置" "$NODES_CONFIG"
  key_value "默认目录" "$BACKUP_DIR"
  subsection "备份操作"
  menu_item 1 "创建备份"
  menu_item 2 "恢复配置"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) backup_project ;;
    2) restore_project ;;
    0) exit 0 ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1 或 2)" ;;
  esac
}

# Preserve all current-core diagnostics; strip child ANSI when output is plain.
plain_safe_journal() {
  if [[ -t 1 && -n "$C_RESET" ]]; then
    cat
  else
    LC_ALL=C sed -E $'s/\033\\[[0-?]*[ -/]*[@-~]//g'
  fi
}

check_last_good() {
  local archive="$DATA_DIR/last-good.tar" file changed=0
  [[ -f "$archive" ]] || return 0
  for file in "$ENV_FILE" "$NODES_CONFIG"; do
    if ! tar -xOf "$archive" "${file##*/}" 2>/dev/null | cmp -s - "$file"; then
      state_value "${file##*/}" "与快照不符或快照不可读"
      changed=1
    fi
  done
  return "$changed"
}

doctor() {
  local failed=0 error_count=0 token_in_unit=0 warp_target directory mode warnings=0
  require_root
  load_env
  ensure_nodes_config
  brand "${PROJECT_NAME} · 运行诊断"
  runtime_overview diagnostic
  key_value "节点文件" "$NODES_FILE"
  key_value "管理命令" "${COMMAND_NAME} / ${COMMAND_NAME_UPPER}"
  section "配置检查"
  check_last_good || ((warnings+=1))
  if (validate_nodes_config) && valid_uuid "$UUID" && valid_argo_token "$ARGO_TOKEN" &&
    [[ -n "$ARGO_DOMAIN" ]]; then
    state_value "AGS 配置" "已通过"
  else
    state_value "AGS 配置" "失败 · 字段或节点无效"
    failed=1; ((error_count+=1))
  fi
  if nginx -t >/dev/null 2>&1; then state_value "Nginx 配置" "已通过"; else state_value "Nginx 配置" "失败"; failed=1; ((error_count+=1)); fi
  if core_check >/dev/null 2>&1; then state_value "Sing-box 配置" "已通过"; else state_value "Sing-box 配置" "失败"; failed=1; ((error_count+=1)); fi
  [[ -f "/etc/systemd/system/${ARGO_SERVICE}.service" ]] &&
    grep -Fq -- "--token ${ARGO_TOKEN}" "/etc/systemd/system/${ARGO_SERVICE}.service" && token_in_unit=1
  if ((token_in_unit)); then state_value "Argo Token" "已通过 · 服务文件一致"; else state_value "Argo Token" "失败 · 服务文件未同步"; failed=1; ((error_count+=1)); fi
  if [[ "$WARP_ENABLED" != 1 ]]; then
    state_value "WARP" "未启用 · 可选功能"
  elif ! warp_proxy_listening; then
    state_value "WARP" "失败 · 服务或端口异常"
    failed=1; ((error_count+=1))
  else
    state_value "WARP" "已通过 · 127.0.0.1:${WARP_PROXY_PORT}"
    warp_target="${WARP_DOMAINS%%,*}"
    if [[ -z "$warp_target" ]]; then
      state_value "WARP 规则" "已配置 · warp-${WARP_IP_FAMILY/ipv/IPv} · geosite ${WARP_GEOSITES}"
    elif curl -fsS --socks5-hostname "127.0.0.1:${WARP_PROXY_PORT}" --connect-timeout 5 \
      --max-time 10 -o /dev/null "https://${warp_target}"; then
      state_value "WARP 目标" "已通过 · warp-${WARP_IP_FAMILY/ipv/IPv} · ${warp_target}"
    else
      state_value "WARP 目标" "失败 · ${warp_target} 不可达"
      failed=1; ((error_count+=1))
    fi
  fi
  state_value "h2mux" "$(multiplex_status)"
  detect_tcp_brutal
  if [[ "$TCP_BRUTAL_ENABLED" != "1" ]]; then
    state_value "TCP Brutal" "未启用 · 配置关闭"
  elif [[ "$MULTIPLEX_ENABLED" != "1" ]]; then
    state_value "TCP Brutal" "未启用 · h2mux 已关闭"
  elif [[ "$IS_BRUTAL" == "true" ]]; then
    state_value "TCP Brutal" "已通过 · 模块已加载"
  else
    state_value "TCP Brutal" "不可用 · 缺少 brutal 内核模块"
    ((warnings+=1))
  fi
  for directory in "$CONFIG_DIR" "$DATA_DIR" "$SUBSCRIPTION_DIR"; do
    mode="$(stat -c '%a' "$directory" 2>/dev/null || true)"
    case "$directory:$mode" in
      "$CONFIG_DIR:700") state_value "config 权限" "已通过 · 700" ;;
      "$DATA_DIR:700") state_value "data 权限" "已通过 · 700" ;;
      "$SUBSCRIPTION_DIR:755") state_value "subscriptions 权限" "已通过 · 755" ;;
      *) state_value "$(basename "$directory") 权限" "失败 · 当前 ${mode:-不存在}"; failed=1; ((error_count+=1)) ;;
    esac
  done
  section "服务状态"
  if ! health_check diagnostic; then failed=1; fi
  error_count=$((error_count + HEALTH_CHECK_ERRORS))
  warnings=$((warnings + WS_HEALTH_WARNINGS))
  section "诊断结果"
  if ((failed)); then
    red "诊断完成 · ${error_count} 个错误 · ${warnings} 个提醒"
  elif ((warnings)); then
    yellow "诊断完成 · 0 个错误 · ${warnings} 个提醒"
  else
    green "诊断完成 · 0 个错误 · 0 个提醒"
  fi
  return "$failed"
}

show_nodes() {
  load_env
  [[ -f "$NODES_FILE" ]] || die "节点文件不存在, 请先安装."
  validate_environment || return 1
  validate_nodes_config
  brand "${PROJECT_NAME} · 节点订阅"
  show_subscription_nodes
}

show_subscription_nodes() {
  local node tag protocol index=0 auto_url
  auto_url="https://${ARGO_DOMAIN}/${UUID}/auto"
  if [[ "${1:-page}" == install ]]; then
    UI_TIGHT_SECTION=0 UI_LAST_WAS_LINE=0
  else
    UI_TIGHT_SECTION=1
  fi
  subsection "订阅链接"
  link_value "订阅面板" "https://${ARGO_DOMAIN}/${UUID}/"
  link_value "节点链接格式" "https://${ARGO_DOMAIN}/${UUID}/raw"
  link_value "自适应订阅" "$auto_url"
  link_value "Base64 订阅" "https://${ARGO_DOMAIN}/${UUID}/base64"
  link_value "Clash/Mihomo 订阅" "https://${ARGO_DOMAIN}/${UUID}/clash"
  link_value "Sing-box 订阅" "https://${ARGO_DOMAIN}/${UUID}/sing-box"
  if command -v qrencode >/dev/null 2>&1; then
    section "自适应 QR"
    if [[ -t 1 && -z "${NO_COLOR:-}" && "${TERM:-dumb}" != dumb ]]; then
      qrencode -t ANSIUTF8 "$auto_url"
    else
      qrencode -t UTF8 "$auto_url"
    fi
  fi
  section "原始节点"
  while read_node tag protocol; do
    IFS= read -r node <&3 || break
    ((index+=1))
    ((index > 1)) && printf '\n'
    printf '%s%s[%02d]%s %s%s%s %s· %s%s%s\n' \
      "$C_BOLD" "$C_BRIGHT_CYAN" "$index" "$C_RESET" "$C_BRIGHT_MAGENTA" "$tag" "$C_RESET" \
      "$C_BRIGHT_BLUE" "$C_BRIGHT_GREEN" "$(node_type_label "$protocol")" "$C_RESET"
    printf '%s%s%s\n' "$C_BRIGHT_WHITE" "$node" "$C_RESET"
  done <"$NODES_CONFIG" 3<"$NODES_FILE"
}

toggle_service() {
  local service="$1" label="$2"
  require_root
  systemctl list-unit-files "${service}.service" --no-legend 2>/dev/null | grep -q "^${service}.service" ||
    die "${label} 尚未安装."
  brand "${PROJECT_NAME} · ${label}"
  subsection "服务状态"
  state_value "$label" "$(service_status "$service")"
  if systemctl is-active --quiet "$service"; then
    info "正在停止 ${label}"
    systemctl disable --now "$service"
    green "${label} 已停止"
  else
    info "正在启动 ${label}"
    systemctl enable --now "$service"
    green "${label} 已启动"
  fi
}

manage_services() {
  local choice traffic_status
  require_root
  load_env
  brand "${PROJECT_NAME} · 服务管理" back
  subsection "项目服务"
  state_value "Argo Tunnel" "$(service_status "$ARGO_SERVICE")"
  state_value "Sing-box Core" "$(service_status "$CORE_SERVICE")"
  if systemctl list-unit-files "${TRAFFIC_TIMER}.timer" --no-legend 2>/dev/null | grep -q "^${TRAFFIC_TIMER}.timer"; then
    traffic_status="$(traffic_timer_status)"
  else
    traffic_status="未安装"
  fi
  state_value "流量采集" "$traffic_status"
  section "基础服务"
  state_value "Nginx" "$(service_status nginx)"
  section "服务操作"
  menu_item 1 "Argo Tunnel 启停"
  menu_item 2 "Sing-box Core 启停"
  menu_item 3 "重启核心服务"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) toggle_service "$ARGO_SERVICE" "Argo Tunnel" ;;
    2) toggle_service "$CORE_SERVICE" "Sing-box Core" ;;
    3) restart_services ;;
    0) exit 0 ;;
    *) die "无效选项: ${choice:-空}(请输入 0, 1, 2 或 3)" ;;
  esac
}

sync_versions() {
  local old_argo old_core new_argo new_core wanted_core wanted_argo core_target
  local core_stage="" staged_config="" argo_stage="" backup_stamp answer update_core=0 update_argo=0
  local services=()
  require_root
  [[ -f "$ENV_FILE" ]] || die "${PROJECT_NAME} 尚未安装."
  load_env
  ensure_nodes_config
  validate_nodes_config
  [[ -f "/etc/systemd/system/${ARGO_SERVICE}.service" && -f "/etc/systemd/system/${CORE_SERVICE}.service" ]] ||
    die "Argo Tunnel 或 Sing-box Core 服务文件不存在 · 请先执行安装"
  brand "${PROJECT_NAME} · 组件更新" back
  detect_arch
  old_argo="$(local_cloudflared_version || true)"
  old_core="$(local_core_version || true)"
  wanted_core="$(get_sing_box_version)"
  wanted_argo="$(get_cloudflared_version)"
  new_core="$wanted_core"
  new_argo="$wanted_argo"
  section "Argo Tunnel(cloudflared)"
  key_value "当前版本" "${old_argo:-未安装}"
  key_value "目标版本" "${new_argo:-未知}"
  if [[ "$old_argo" != "$new_argo" ]]; then
    read_input "确认更新 cloudflared? [y/N]: " answer
    is_confirmed "$answer" && update_argo=1
  else
    green "cloudflared 已是目标版本."
  fi
  section "Sing-box 核心"
  key_value "当前版本" "${old_core:-未安装}"
  key_value "目标版本" "${new_core:-未知}"
  if [[ "$old_core" != "$new_core" ]]; then
    read_input "确认更新 Sing-box? [y/N]: " answer
    is_confirmed "$answer" && update_core=1
  else
    green "Sing-box 已是目标版本."
  fi
  if [[ "$old_core" == "$new_core" && "$old_argo" == "$new_argo" ]]; then
    return 0
  fi
  if ((update_core == 0 && update_argo == 0)); then
    yellow "未选择需要更新的组件."
    return 0
  fi
  if ((update_core)); then
    core_stage="$(mktemp)"
    staged_config="$(mktemp)"
    stage_sing_box "$wanted_core" "$core_stage"
    write_sing_box_config "$staged_config" "$core_stage"
  fi
  if ((update_argo)); then
    argo_stage="$(mktemp)"
    stage_cloudflared "$wanted_argo" "$argo_stage"
  fi
  backup_stamp="${BACKUP_DIR}/core-$(date +%Y%m%d-%H%M%S)"
  install -d -m 700 "$backup_stamp"
  core_target="${BIN_DIR}/sing-box"
  if ((update_core)); then
    cp -a "$core_target" "$backup_stamp/"
    cp -a "$SING_BOX_CONFIG" "$backup_stamp/"
  fi
  ((update_argo)) && cp -a "$BIN_DIR/cloudflared" "$backup_stamp/"
  if ((update_core)); then
    install -m 755 "$core_stage" "${core_target}.new"
    mv -f "${core_target}.new" "$core_target"
    install -m 600 "$staged_config" "${SING_BOX_CONFIG}.new"
    mv -f "${SING_BOX_CONFIG}.new" "$SING_BOX_CONFIG"
    services+=("$CORE_SERVICE")
  fi
  if ((update_argo)); then
    install -m 755 "$argo_stage" "${BIN_DIR}/cloudflared.new"
    mv -f "${BIN_DIR}/cloudflared.new" "$BIN_DIR/cloudflared"
    services+=("$ARGO_SERVICE")
  fi
  rm -f "$core_stage" "$staged_config" "$argo_stage"
  if systemctl restart "${services[@]}" &&
    wait_for_services && core_check; then
    if ((update_core)); then
      ensure_traffic_database || yellow "官方核心已更新, 但全局流量账本未能初始化."
    fi
    rm -rf "$backup_stamp"
    printf '\n'
    ((update_argo)) && green "cloudflared 已更新: ${old_argo:-无} → ${new_argo}"
    ((update_core)) && green "Sing-box 已更新: ${old_core:-无} → ${new_core}"
    return 0
  else
    red "更新后验证失败, 正在自动回滚."
    if ((update_core)); then
      install -m 755 "$backup_stamp/$(basename "$core_target")" "$core_target"
      install -m 600 "$backup_stamp/$(basename "$SING_BOX_CONFIG")" "$SING_BOX_CONFIG"
    fi
    ((update_argo)) && install -m 755 "$backup_stamp/cloudflared" "$BIN_DIR/cloudflared"
    systemctl restart "${services[@]}" || true
    wait_for_services || true
    die "组件已回滚到更新前版本, 请查看 journalctl."
  fi
}

manage_bbr() (
  local answer script
  require_root
  command -v curl >/dev/null 2>&1 || die "缺少 curl, 无法启动 BBR/内核管理脚本."
  brand "${PROJECT_NAME} · 系统工具" default
  section "第三方工具"
  link_value "Linux-NetSpeed" "https://github.com/ylx2016/Linux-NetSpeed"
  section "风险提示"
  yellow "第三方脚本不属于 ${PROJECT_NAME}"
  yellow "可能修改 Linux 内核, 网络参数或系统磁盘"
  read_input "确认启动第三方系统脚本? [y/N]: " answer
  is_confirmed "$answer" || { yellow "已取消启动 · 系统未变更"; return 0; }
  info "启动第三方系统脚本"
  script="$(mktemp)" || return 1
  trap 'rm -f -- "$script"' EXIT
  curl -fsSL --retry 3 --connect-timeout 10 --max-time 90 \
    https://raw.githubusercontent.com/ylx2016/Linux-NetSpeed/master/tcp.sh -o "$script" ||
    die "第三方系统脚本下载失败."
  bash "$script"
)

restart_services() {
  require_root
  load_env
  brand "${PROJECT_NAME} · 核心服务重启"
  subsection "重启范围"
  key_value "重启服务" "Nginx · Sing-box Core · Argo Tunnel"
  info "正在重启核心服务"
  systemctl daemon-reload
  reload_origin
  systemctl restart "$CORE_SERVICE" "$ARGO_SERVICE"
  green "核心服务已重启"
}

purge_installed_packages() {
  local package installed=()
  for package in "$@"; do
    dpkg-query -W -f='${Status}' "$package" 2>/dev/null |
      grep -q '^install ok installed$' && installed+=("$package")
  done
  ((${#installed[@]} > 0)) || return 0
  apt-get purge -y "${installed[@]}"
}

uninstall_project() {
  local command_link target answer resolved_work_dir remove_nginx=0 remove_warp=0 remove_tools=0
  require_root
  [[ -f "$MANAGED_FILE" ]] || die "缺少项目所有权标记, 拒绝自动卸载; 请人工核对 ${WORK_DIR}."
  resolved_work_dir="$(readlink -f "$WORK_DIR" 2>/dev/null || true)"
  [[ "$resolved_work_dir" == "$WORK_DIR" ]] ||
    die "项目目录解析结果异常, 拒绝递归删除: ${WORK_DIR}"
  brand "${PROJECT_NAME} · 项目卸载" cancel
  section "将删除"
  menu_hint "${PROJECT_NAME} 服务"
  menu_hint "Sing-box / cloudflared 项目文件"
  menu_hint "Nginx 项目配置"
  menu_hint "项目配置与统计数据"
  section "默认保留"
  menu_hint "系统 Nginx"
  menu_hint "Cloudflare WARP"
  menu_hint "第三方 BBR / 内核配置"
  printf '\n'
  read_input "输入 REMOVE 确认卸载: " answer
  [[ "$answer" == "REMOVE" ]] || { yellow "已取消卸载 · 项目未变更"; return 0; }
  if [[ -e "${PEER_ENV_FILE%/config/*}/managed" || -e "$PEER_ENV_FILE" || -e /etc/nginx/conf.d/argo-xray.conf ]]; then
    info "检测到另一项目, 保留共享的 Nginx, WARP 和通用工具."
  else
    if command -v nginx >/dev/null 2>&1 ||
      dpkg-query -W -f='${Status}' nginx 2>/dev/null | grep -q 'install ok installed'; then
      read_input "确认同时卸载 Nginx?可能被其他网站使用 [y/N]: " answer
      is_confirmed "$answer" && remove_nginx=1
    fi
    if command -v warp-cli >/dev/null 2>&1 ||
      dpkg-query -W -f='${Status}' cloudflare-warp 2>/dev/null | grep -q 'install ok installed' ||
      [[ -e /etc/apt/sources.list.d/cloudflare-client.list ||
        -e /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg ]]; then
      read_input "确认同时卸载 Cloudflare WARP 客户端, 注册与软件源? [y/N]: " answer
      is_confirmed "$answer" && remove_warp=1
    fi
    read_input "确认同时卸载 curl 等通用工具?可能被其他程序使用 [y/N]: " answer
    is_confirmed "$answer" && remove_tools=1
  fi

  systemctl disable --now "${TRAFFIC_TIMER}.timer" "$TRAFFIC_SERVICE" "$CORE_SERVICE" "$ARGO_SERVICE" 2>/dev/null || true
  rm -f "/etc/systemd/system/${CORE_SERVICE}.service" "/etc/systemd/system/${ARGO_SERVICE}.service" \
    "/etc/systemd/system/${TRAFFIC_SERVICE}.service" "/etc/systemd/system/${TRAFFIC_TIMER}.timer"

  rm -f "$NGINX_CONFIG" "$NODES_FILE"
  for command_link in "/usr/local/bin/${COMMAND_NAME}" "/usr/local/bin/${COMMAND_NAME_UPPER}"; do
    [[ -L "$command_link" ]] || continue
    target="$(readlink -f "$command_link" 2>/dev/null || true)"
    [[ "$target" == "$LOCAL_SCRIPT" ]] && rm -f "$command_link"
  done

  rm -rf "$resolved_work_dir"

  if ((remove_warp)); then
    warp-cli --accept-tos disconnect >/dev/null 2>&1 || true
    warp-cli --accept-tos registration delete >/dev/null 2>&1 || true
    systemctl disable --now warp-svc 2>/dev/null || true
    purge_installed_packages cloudflare-warp >/dev/null 2>&1 ||
      yellow "cloudflare-warp 软件包卸载失败, 请手工检查."
    rm -f /etc/apt/sources.list.d/cloudflare-client.list \
      /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg
  fi
  if ((remove_nginx)); then
    systemctl disable --now nginx 2>/dev/null || true
    purge_installed_packages nginx nginx-common nginx-core nginx-full nginx-light >/dev/null 2>&1 ||
      yellow "Nginx 软件包卸载失败, 请手工检查."
  else
    systemctl reload nginx 2>/dev/null || true
  fi
  if ((remove_tools)); then
    purge_installed_packages curl ca-certificates openssl tar unzip qrencode jq sqlite3 gnupg >/dev/null 2>&1 ||
      yellow "部分通用工具卸载失败, 请手工检查."
  fi
  systemctl daemon-reload
  green "${PROJECT_NAME} 已卸载"
  exit 0
}

load_language() {
  local stored
  if [[ -r "${CONFIG_DIR}/language" ]]; then
    IFS= read -r stored <"${CONFIG_DIR}/language" || true
    stored="${stored%$'\r'}"
    case "${stored:-}" in en|zh) UI_LANGUAGE="$stored" ;; esac
  fi
  case "$UI_LANGUAGE" in en|zh) ;; *) UI_LANGUAGE=zh ;; esac
}
configure_language() {
  local choice temp
  require_root
  brand "${PROJECT_NAME} · 语言设置" default
  menu_item 1 "English"
  menu_item 2 "简体中文(默认)"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in 1) UI_LANGUAGE=en ;; 2) UI_LANGUAGE=zh ;; 0) exit 0 ;; *) die "无效选项" ;; esac
  install -d -m 700 "$CONFIG_DIR"
  temp="$(mktemp "${CONFIG_DIR}/language.XXXXXX")"
  printf '%s\n' "$UI_LANGUAGE" >"$temp"
  chmod 600 "$temp"; mv -f "$temp" "${CONFIG_DIR}/language"
  if [[ -f "$ENV_FILE" && -f "$SUB_FILE" && -d "$SUBSCRIPTION_DIR" ]]; then
    load_env
    write_subscription_panel
  fi
  green "语言设置已保存"
}
record_script_run() {
  local response mode="${1:-hit}" value_pattern
  ((SCRIPT_RUNS_REQUESTED == 0)) || return 0
  SCRIPT_RUNS_REQUESTED=1
  command -v curl >/dev/null 2>&1 || return 0
  # /hit 有副作用: 限时单次请求, 不重试, 避免响应丢失后重复计数.
  if response="$(curl -fsS --connect-timeout 2 --max-time 3 \
    "${SCRIPT_STATS_URL}/${mode}/${SCRIPT_STATS_NAMESPACE}/${SCRIPT_STATS_KEY}" 2>/dev/null)"; then
    value_pattern='^[[:space:]]*\{[[:space:]]*"value"[[:space:]]*:[[:space:]]*(0|[1-9][0-9]*)[[:space:]]*\}[[:space:]]*$'
    [[ "$response" =~ $value_pattern ]] && SCRIPT_RUNS_TOTAL="${BASH_REMATCH[1]}"
  fi
  return 0
}
show_script_runs() {
  local UI_LABEL_WIDTH=12
  [[ "${SHOW_SCRIPT_RUNS:-1}" == 1 ]] || return 0
  ((SCRIPT_RUNS_REQUESTED == 1 && SCRIPT_RUNS_SHOWN == 0)) || return 0
  SCRIPT_RUNS_SHOWN=1
  if [[ -n "$SCRIPT_RUNS_TOTAL" ]]; then
    key_value "脚本统计" "Executed ${SCRIPT_RUNS_TOTAL} times"
  else
    key_value "脚本统计" "Unavailable"
  fi
}

menu() {
  local choice
  load_language
  load_env
  control_panel
  runtime_overview
  ui_line
  brand "${PROJECT_NAME} · 控制中心" main
  UI_TIGHT_SECTION=1
  section "常用操作"
  menu_item 1 "节点订阅" "${COMMAND_NAME} -n"
  menu_item 2 "配置中心" "${COMMAND_NAME} -c"
  menu_item 3 "服务管理" "${COMMAND_NAME} -a"
  section "运行观测"
  menu_item 4 "流量统计" "${COMMAND_NAME} -t"
  menu_item 5 "运行诊断" "${COMMAND_NAME} -x"
  section "系统维护"
  menu_item 6 "组件更新" "${COMMAND_NAME} -v"
  menu_item 7 "备份恢复" "${COMMAND_NAME} -k"
  menu_item 8 "系统工具" "${COMMAND_NAME} -b"
  section "项目管理"
  menu_item 9 "项目安装" "${COMMAND_NAME} -i"
  menu_item 10 "项目卸载" "${COMMAND_NAME} -u"
  menu_item 11 "语言设置" "${COMMAND_NAME} -l"
  menu_item 12 "配置维护" "${COMMAND_NAME} -r"
  menu_item 0 "退出脚本"
  ui_line
  read_choice "请选择: "; choice="$REPLY"
  case "$choice" in
    1) show_nodes ;;
    2) manage_config ;;
    3) manage_services ;;
    4) traffic_statistics_menu ;;
    5) doctor ;;
    6) sync_versions ;;
    7) backup_restore_menu ;;
    8) manage_bbr ;;
    9) install_menu ;;
    10) uninstall_project ;;
    11) configure_language ;;
    12) config_maintenance ;;
    0) exit 0 ;;
    *) die "无效选项: ${choice:-空}(请输入 0 到 12)" ;;
  esac
  return 0
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  case "${1:-}" in
    -[RLNACTXIFVKBU]) option="${1,,}"; shift; set -- "$option" "$@" ;;
  esac
  load_language
  case "${1:-}" in
    ""|-r|-l|-n|-a|-c|-t|-x|-i|-f|-v|-k|-b|-u) ui_clear_screen ;;
  esac
  SHOW_SCRIPT_RUNS=1
  case "${1:-}" in -r|-l|-n|-a|-c|-t|-x|-f|-v|-k|-b|-u) SHOW_SCRIPT_RUNS=0 ;; esac
  case "${1:-}" in
    --traffic-collect) ;;
    -i) if [[ "${2:-}" == --online-refreshed ]]; then record_script_run get; else record_script_run; fi ;;
    ""|-r|-l|-n|-a|-c|-t|-x|-f|-v|-k|-b) record_script_run ;;
    *) ;;
  esac
  trap 'cleanup_config_snapshot; printf "\n"' EXIT
  case "${1:-}" in
    -r) config_maintenance ;;
    -l) configure_language ;;
    -n) show_nodes ;;
    -a) manage_services ;;
    -c) manage_config ;;
    -t) traffic_statistics_menu ;;
    -x) doctor ;;
    -i)
      if [[ "${2:-}" == "--online-refreshed" ]]; then
        install_project local
      elif [[ "${2:-}" == -[fF] && -n "${3:-}" && -z "${4:-}" ]]; then
        install_project local "$3"
      elif [[ -n "${2:-}" ]]; then
        die "未知安装参数: ${2}"
      else
        install_menu
      fi
      ;;
    -f)
      [[ -n "${2:-}" && -z "${3:-}" ]] || die "用法: ${COMMAND_NAME} -f /path/to/argo-singbox.env"
      import_configuration "$2"
      ;;
    -v) sync_versions ;;
    -k)
      [[ -z "${2:-}" ]] || die "-k 仅打开节点备份与恢复菜单, 不接受文件路径参数."
      backup_restore_menu
      ;;
    -b) manage_bbr ;;
    -u) uninstall_project ;;
    --traffic-collect) traffic_collect ;;
    "") menu ;;
    *) die "未知参数.可用参数: -r, -n, -a, -c, -t, -x, -i, -f, -v, -k, -b, -u, -l." ;;
  esac
fi
