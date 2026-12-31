# AGENTS.md

## 项目与入口

- `Fiatnorm/Argo-Singbox` 的入口是 `argo-singbox.sh`，管理命令为 `ags` / `AGS`。目标环境为 Debian / Ubuntu + systemd，使用官方稳定版 Sing-box、官方 cloudflared、Nginx 和可选的 Cloudflare WARP。
- 安装根目录为 `/etc/argo-singbox`。主配置和核心配置在 `config/argo-singbox.env` 和 `config/sing-box.json`。Nginx 配置为 `/etc/nginx/conf.d/argo-singbox.conf`。systemd 单元使用 `argo-singbox-{core,tunnel,traffic}` 前缀。
- 用户入口见 [README.md](README.md)，界面约定见 [TERMINAL_UI_DESIGN.md](TERMINAL_UI_DESIGN.md)。面板源文件在 `assets/`，通过 `python scripts/embed-panel.py` 同步至安装脚本。`reference/sba/` 仅供对照，除非明确要求更新，否则保持只读。

## 订阅与配置事务

- 默认入口 `jsdelivr.com:443`。保留五个公开入口，按客户端分配内容。面板与响应头使用项目名，更新间隔 24 小时。
- Mihomo 和 Sing-box 共用广告、大陆域名和大陆 IP 三类规则。公网 DNS 用 DoH，禁止为 IP 分流预解析域名。验证三种地址族和 HTTP 出站限制。
- 配置事务使用非阻塞 `flock`，持锁至快照保存或回滚结束。订阅在同目录暂存，核对节点数后逐文件原子替换。客户端专用文件也要回滚。
- 安装检查或配置应用成功后才替换 `data/last-good.tar`（600）。只收录主配置和节点。诊断仅提示差异文件名，不覆盖手改内容。

## 行为约定

- 服务端仅生成 VLESS、VMess、Trojan WS。`nodes.conf` 统一使用九字段 `标签|协议|路径|端口|节点出站|WARP模式|WARP域名|WARP分类|WARP地址族`，变更前校验现有文件。端口按十进制判重，与其他节点、回源、Clash API 或已启用的 WARP SOCKS5 端口不得冲突。转义节点标签并保留 `PROXY`、`AUTO`、`DIRECT` 组名。
- 出站优先级为 WARP 域名/geosite 规则 → 节点 HTTP/SOCKS5 → 直连。节点接受直连、`direct:ipv4`、`direct:ipv6` 和可认证的 HTTP/SOCKS5 URL。HTTP 回落拒绝 UDP，并在结构化订阅标记 TCP 限制。直连默认 IPv4 优先，仅有 IPv6 时使用 IPv6。WARP 地址族仅控制命中域名的解析，默认 IPv4，与直连和优选入口独立。WARP SOCKS5 默认 `40000`。同机共用 warp-svc，核对监听进程及 IPv4 回环地址。节点按行顺序生成。`global` 和 `off` 末三项留空，`custom` 指定 `warp:ipv4` 或 `warp:ipv6`，独立空规则不继承。手改后运行 `ags -r` 并选择 1。拒绝旧配置和旧备份，不自动迁移。
- 保留原始、Base64、Clash/Mihomo、Sing-box 和自适应订阅。优选入口省略端口时用 `443`。Chrome（默认）和 Firefox 指纹同步到 URI 与结构化订阅。Sing-box 使用 `domain_resolver`，客户端订阅含 TUN、DNS、路由、代理组和直接拨号的内置 NTP。
- WS 默认启用 h2mux 与 padding。关闭 h2mux 时同步关闭 TCP Brutal。TCP Brutal 仅在模块可用且已启用时生效，服务端与两类结构化订阅同步开关和带宽。
- TCP Brutal 安装预检 Linux 4.9 下限、WSL/容器、当前模块目录、`CONFIG_MODULES`、APT、DKMS 和 `linux-headers-$(uname -r)`。精确头文件不可用时中止当前安装。Debian 可说明磁盘、服务、重启和 SSH 影响，分别确认安装发行版内核及立即重启，默认均拒绝。启动新内核后重新安装。官方 DKMS 安装器和模块包分别固定版本与 SHA256，以本地包安装，加载模块成功后再生成配置。
- 公网 IP 按地址族检查路由和源地址，GeoJS 失败再查 ident.me，进程内缓存。流量仅取 Clash API `/connections` 顶层 `uploadTotal` / `downloadTotal`，用 SQLite 保存全局累计和进程基线。每分钟及停止前采集，重启、计数回退和手动重置后重建基线。
- 保留安装、更新、诊断、备份恢复及卸载。仅恢复当前 AGS 节点归档。旧命名空间、目录、服务和历史归档需人工处理，禁止自动接管或清理 `/etc/afs` 等外部位置。
- 管理命令与公开单字母参数支持大小写，包括 `AGS -I -F 文件`。语言通过 `ags -l` 或控制中心 11 设置，独立保存在 `config/language`，配置导入不得覆盖。

## 实现与发布

- 保持 `set -Eeuo pipefail`、LF、变量引用及 `mktemp`。配置文件权限为 `600`，`config/` 和 `data/` 为 `700`，`subscriptions/` 为 `755`。本地和导入配置均走字段白名单，禁止 source 外部配置。严格校验凭据、域名、端口、节点及归档。配置事务先验证生成结果，失败时恢复配置与面板资源。
- 下载保留超时、重试、反代和适用的 SHA256 校验。校验官方 Sing-box 版本及 `with_clash_api`。表达式须兼容 jq 1.7，对象值中的数组加法加括号。APT 安装 WARP 使用 `--no-install-recommends`。
- 配置事务按变更分别重启核心或隧道，Nginx 配置变化时 reload。Tunnel 就绪检查确认本次启动的注册日志。遇到其他 hostname 时提示核对映射，禁止自动改写域名。
- 公开下载和在线安装走 GitHub `main`，R2Gate 仅供测试分发。测试版和正式版共用 `YYYY.MM.DD.NN`，每日从 `.01` 递增。改脚本时同步 `VERSION`、README、终端设计稿和校验文件。正式发布经 GitHub `main`，无需 Release 或标签，仓库 About 的 Website 字段留空。提交、推送、建仓和发布需明确授权。GitLab 镜像由 [mirror.yml](.github/workflows/mirror.yml) 维护。

## 验证

- 配置读取和重载测试须覆盖 NUL 字节、旧字段、十进制端口及失败回滚。手改重载失败时保留用户输入，以原运行配置核对恢复后的监听端口。
- 实机核对无变更重载、仅改指纹前后的核心与 Tunnel PID。握手、实际转发和长连接分别记录，注明测试时长。

在 Debian / Ubuntu 上准备 Bash、jq、Python 3 和 SQLite。先跑相关测试，再从仓库根目录执行以下检查。安装 PyYAML 可同时验证 Clash YAML。

```bash
(
  set -e
  bash -n argo-singbox.sh
  python3 -m unittest discover -s tests -p test_upstream.py
  for test in tests/*-smoke.sh tests/client-warp-regression.sh; do
    bash "$test"
  done
  sha256sum -c argo-singbox.sh.sha256
  git diff --check
  if LC_ALL=C grep -n $'\r' argo-singbox.sh; then exit 1; fi
)
```

- 保持配置、订阅、备份、流量、服务就绪、安装边界与终端回归覆盖。UI 包含双语、64 列及非 TTY、`TERM=dumb`、`NO_COLOR`，TCP Brutal 包含完整预检与 Debian 两次确认。
- 有官方测试二进制时，设置 `SING_BOX_TEST_BINARY` 和仓库外的 `AGS_TEST_OUTPUT_DIR`，运行 `bash tests/client-warp-regression.sh` 和 `python tests/client-warp-runtime.py "$SING_BOX_TEST_BINARY" "$AGS_TEST_OUTPUT_DIR"`，验证回环认证、TCP/UDP 和 WARP 目标地址族。订阅面板使用 `tests/subscription-browser-smoke.js`。
- `tests/live-vps-runtime.py`、`tests/live-subscription-check.py` 和 `tests/vps-metrics.py` 仅在明确准备的环境运行。端到端结论限于实际检查的环境与功能。报告、真实配置和测试输出放在仓库外。

## 上游更新通知

- [Upstream updates](.github/workflows/upstream-updates.yml) 每日或手动检查 SBA、ArgoX 的默认分支及 GitHub Releases，按版本去重后合并发送一封邮件，优先使用中文变更说明，附短提交号和链接，由人工决定是否合入。
- 在 Actions Secrets 配置 `UPSTREAM_SMTP_HOST`、`UPSTREAM_SMTP_USER`、`UPSTREAM_SMTP_PASSWORD`、`UPSTREAM_MAIL_TO`。可选 `UPSTREAM_SMTP_PORT` 默认 465（隐式 TLS），其他端口使用 STARTTLS。发件人为 `UPSTREAM_MAIL_FROM` 或 SMTP 用户名。
- SMTP 接受邮件后才更新 `codex/upstream-monitor-state`。发送失败或缺少配置时保留待通知变更。`send_test_email` 只验证投递。
