# AGENTS.md

## 项目与入口

- 仓库为 `Fiatnorm/Argo-Singbox`。入口是 `argo-singbox.sh`，安装后的管理命令为 `ags` / `AGS`。“AGS”用于命令和紧凑 UI。
- Debian / Ubuntu 使用 systemd。只使用官方 `SagerNet/sing-box` 稳定版核心与官方 cloudflared。Nginx 提供回源与订阅，WARP 是可选组件。
- 工作目录固定为 `/etc/argo-singbox`，主配置和核心配置分别为 `config/argo-singbox.env`、`config/sing-box.json`。Nginx 配置为 `/etc/nginx/conf.d/argo-singbox.conf`，服务名为 `argo-singbox-core`、`argo-singbox-tunnel`、`argo-singbox-traffic`。
- `assets/` 保存订阅面板源文件，`scripts/embed-panel.py` 同步 HTML 到安装脚本，`tests/` 保存验证工具，`.github/workflows/mirror.yml` 维护 GitLab 镜像。安装和管理命令见 [README.md](README.md)。
- `reference/sba/` 为未纳入 Git 的只读参考树。仅在明确要求更新参考版本时修改。

## 行为合同

- 服务端仅生成 VLESS、VMess、Trojan WS。统一消费五字段 `标签|协议|路径|端口|节点出站`，修改前先验证现有 `nodes.conf`。端口十进制规范化后判重，节点端口不得与其他节点、Argo 回源、Clash API 或启用中的 WARP SOCKS5 冲突。统一转义标签，保留 `PROXY`、`AUTO`、`DIRECT` 为客户端组名。
- 节点出站支持直连、`direct:ipv4/ipv6` 和可认证的 `http://`、`socks5://` URL。旧 `host:port:user:pass` 格式已停用。WARP 域名/geosite 规则优先，再按节点选择 HTTP/SOCKS5 或 direct。HTTP 回落在 WARP 命中规则之后拒绝 UDP，并在 Clash/Mihomo 和 Sing-box 订阅标记 TCP 限制。WARP 地址族只影响命中域名的解析，默认 IPv4。直连自动优先可用 IPv4，仅有 IPv6 时使用 IPv6，双栈允许用户固定族。两类设置独立于订阅优选入口。
- 公网信息分别用 IPv4、IPv6 强制访问 GeoJS `https://get.geojs.io/v1/ip/geo.json`。优选入口省略端口时使用 `443`。Sing-box 配置使用 `domain_resolver`。
- 保留原始、Base64、Clash/Mihomo、Sing-box 及自适应订阅。指纹选项是 `chrome`（默认）与 `firefox`，同步至 URI 和结构化订阅。Sing-box 客户端订阅包含 TUN、DNS、路由、PROXY / AUTO / DIRECT 和内置 NTP。NTP 直接拨号，避免经空的 DIRECT 出站绕行。
- 三类 WS 默认启用多路复用和 padding。关闭 h2mux 时同步关闭 TCP Brutal，后者只在模块可用且开关开启时启用。服务端与两类结构化订阅同步开关、带宽。
- TCP Brutal 预检须覆盖 Linux 4.9 下限、WSL/容器、当前模块目录、`CONFIG_MODULES`、APT、DKMS 和精确的 `linux-headers-$(uname -r)`。精确头文件不可取得时中止当前安装，Debian 可在说明磁盘、服务、重启和 SSH 影响后分别确认安装发行版内核及立即重启，默认均拒绝。进入新内核后重新安装。官方 DKMS 安装器与模块包分别固定版本和 SHA256，以本地包安装，模块加载成功后才重新生成配置。
- 流量只读取 Clash API `/connections` 顶层 `uploadTotal` / `downloadTotal`。SQLite 只保留全局累计和进程基线，覆盖每分钟采集、停止前最终采集、重启及计数回退、重置后建立新基线。
- 保留安装、更新、诊断、备份恢复和卸载。恢复使用当前节点归档格式。旧项目命名空间、平面目录、服务与历史归档需要人工处理，禁止自动接管或清理 `/etc/afs` 等外部位置。
- UI 行为以 [TERMINAL_UI_DESIGN.md](TERMINAL_UI_DESIGN.md) 为准。语言独立保存在 `config/language`，由 `ags -l` 或控制中心 11 设置，配置导入不得覆盖。

- 公开单字母参数及安装时的配置文件选项支持大小写，示例为 `ags -x`、`AGS -X` 和 `AGS -I -F 文件`。WARP SOCKS5 默认端口为 `40000`，同机启用时共享官方监听。

## 实现与发布

- 公开下载和在线安装使用 GitHub 的 `main` 分支，R2Gate 仅用于测试分发。
- 保持 `set -Eeuo pipefail`、LF、变量引用与 `mktemp`。配置文件权限为 `600`，`config/`、`data/` 为 `700`，`subscriptions/` 为 `755`。本地与导入配置均走字段白名单，禁止 source 外部配置。配置事务验证生成结果并在失败时恢复配置及面板资源。继续严格校验凭据、域名、端口、节点及备份归档。
- 下载保留超时、重试、反代和适用的发布资产 SHA256 校验。官方 Sing-box 要验证版本及 `with_clash_api`。用 jq 1.7 可解析的表达式，括起对象值中的数组加法。Cloudflare WARP 通过 APT 安装时使用 `--no-install-recommends`。
- 包含 Argo Tunnel 的服务就绪检查须确认本次启动的注册日志。日志中的其他 hostname 只提示用户核对映射，禁止自动改写域名。
- 测试版和正式版统一使用 `YYYY.MM.DD.NN`，当天从 `.01` 起共用同一递增序号。正式版本通过推送 GitHub 的 `main` 分支发布；发布流程不创建 GitHub Release 或版本标签，仓库 About 的 Website 字段留空。修改脚本时同步 `VERSION`、README、终端设计稿和 `argo-singbox.sh.sha256`。提交、推送、建仓、发布需明确授权。

## 验证

最低检查从仓库根目录执行，所有 shell smoke 包含备份恢复、服务就绪、配置导入与生成、全局流量、安装边界、TCP Brutal 和终端交互。

```bash
(
  set -e
  bash -n argo-singbox.sh
  for test in tests/*-smoke.sh tests/client-warp-regression.sh; do
    bash "$test"
  done
  sha256sum -c argo-singbox.sh.sha256
  git diff --check
  if LC_ALL=C grep -n $'\r' argo-singbox.sh; then exit 1; fi
)
```

- 生成检查覆盖三种 WS、JSON、订阅、WARP 域名/geosite、h2mux 与 TCP Brutal。UI 检查覆盖双语、64 列及非 TTY、`TERM=dumb`、`NO_COLOR` 无 ANSI。TCP Brutal 应覆盖完整预检与 Debian 两次确认。
- 有官方测试二进制时，设 `SING_BOX_TEST_BINARY` 和仓库外的 `AGS_TEST_OUTPUT_DIR`，执行 `bash tests/client-warp-regression.sh`，再运行 `python tests/client-warp-runtime.py "$SING_BOX_TEST_BINARY" "$AGS_TEST_OUTPUT_DIR"`，验证回环认证、TCP/UDP 和 WARP 目标地址族。浏览器回归入口为 `tests/subscription-browser-smoke.js`。
- `tests/live-vps-runtime.py`、`tests/live-subscription-check.py` 与 `tests/vps-metrics.py` 只在明确准备的环境运行。端到端结论需对应实际验证的环境和功能，包括 systemd、Nginx、Clash API 实时计数、Cloudflare 和公网 WS。报告、真实配置与测试输出放在仓库外。

## 上游更新通知

- [Upstream updates](.github/workflows/upstream-updates.yml) 每天检查 SBA 和 ArgoX 的默认分支与 GitHub Releases，也可手动运行。通知由 SMTP 发送，邮件包含更新链接，人工决定是否合入。
- 在仓库 Actions Secrets 中设置 `UPSTREAM_SMTP_HOST`、`UPSTREAM_SMTP_USER`、`UPSTREAM_SMTP_PASSWORD` 和 `UPSTREAM_MAIL_TO`。`UPSTREAM_SMTP_PORT` 默认为 465（隐式 TLS），其他端口使用 STARTTLS。`UPSTREAM_MAIL_FROM` 可用于发件地址与 SMTP 用户名不同的服务。
- `codex/upstream-monitor-state` 保存已通知的上游版本。邮件被 SMTP 接受后才更新状态，发送失败或邮件未配置时保留待通知变更。工作流的 `send_test_email` 用于验证投递，测试邮件不推进状态。
