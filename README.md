# Argo-Singbox

Argo-Singbox 在 Debian 或 Ubuntu 上部署并管理基于 Cloudflare Tunnel 的 Sing-box 服务。一个 Bash 入口提供安装、节点与订阅管理、分流、流量统计、诊断及节点备份。管理命令为 `ags`（也可用 `AGS`），默认使用简体中文。

当前正式版本为 [`2026.12.12.01`](https://github.com/Fiatnorm/Argo-Singbox/releases/tag/2026.12.12.01)。测试版和正式版统一采用 `YYYY.MM.DD.NN`。

## 支持范围

| 项目 | 支持内容 |
| --- | --- |
| 服务端 | Debian / Ubuntu、systemd、amd64 / arm64、官方 [Sing-box](https://github.com/SagerNet/sing-box) 稳定版 |
| 隧道 | 固定 Cloudflare Tunnel Token、Public Hostname、官方 cloudflared、本机 Nginx 回源 |
| 节点 | VLESS、VMess、Trojan WebSocket，默认启用带 padding 的多路复用 |
| 订阅 | 原始 URI、Base64、Clash/Mihomo、Sing-box 客户端配置及 User-Agent 自适应入口 |
| 出站 | 每节点 HTTP CONNECT / SOCKS5、WARP 域名和 geosite 分流、IPv4 / IPv6 直连 |

客户端连接优选入口，TLS SNI 和 WebSocket Host 使用隧道域名。Cloudflare 终止 TLS，cloudflared 将请求交给本机 Nginx，Nginx 再按 WebSocket 路径转发到 Sing-box 的回环入站。

## 安装

在 Cloudflare 创建固定 Tunnel，准备 Token，并把对应的 Public Hostname 指向 `http://127.0.0.1:3010`。如选用其他回源端口，在 Cloudflare 与安装配置中使用相同端口。

从 [GitHub Releases](https://github.com/Fiatnorm/Argo-Singbox/releases/latest) 下载安装脚本和 SHA256 校验文件。校验成功后启动脚本，在菜单选择「本地安装」使用已校验的文件。

```bash
release_url='https://github.com/Fiatnorm/Argo-Singbox/releases/latest/download'
curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-singbox.sh" &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$release_url/argo-singbox.sh.sha256" &&
  sha256sum -c argo-singbox.sh.sha256 &&
  sudo bash argo-singbox.sh -i
```

如需从文件安装，复制 [配置示例](argo-singbox.env.example)，填入自己的隧道域名与 Token，将文件放在仓库外并设置权限为 `600`。已安装实例可只写需要修改的字段，省略 UUID 会保留当前 UUID。脚本使用字段白名单解析配置。

```bash
sudo bash argo-singbox.sh -i -f /path/to/argo-singbox.env
sudo ags -f /path/to/argo-singbox.env  # 已安装实例
```

优选入口默认 `polestar.com:443`，填写地址时省略端口会使用 `443`。首次安装自动生成未指定的 UUID。

## 日常管理

| 命令 | 用途 |
| --- | --- |
| `ags` | 打开控制中心 |
| `ags -n` / `ags -c` | 查看节点和订阅 / 管理应用配置与节点 |
| `ags -a` / `ags -x` | 管理服务 / 检查配置、服务及 WS/TLS 握手 |
| `ags -t` | 查看或重置全局上传、下载累计量 |
| `ags -i` / `ags -v` | 安装 / 更新组件 |
| `ags -f <配置文件>` | 导入配置 |
| `ags -k` | 创建节点备份或恢复节点配置 |
| `ags -b` / `ags -u` | 系统工具 / 卸载项目 |
| `ags -l` | 切换语言，订阅首页随所选语言更新 |

菜单中的 `0` 退出命令，Enter 选择安全默认项。WS/TLS 诊断覆盖传输握手。需要确认节点可用时，应另测客户端认证和实际流量。

### 节点、订阅与出站

`nodes.conf` 每行采用 `标签|协议|路径|端口|节点出站`。协议值为 `vless`、`vmess`、`trojan`。第五字段留空表示默认直连，也可以填写 `direct:ipv4`、`direct:ipv6` 或支持 URL 内认证的 HTTP/SOCKS5 代理地址。通过 `ags -c` 管理节点时，脚本会检查端口冲突并同步服务配置、节点链接和订阅。

通过 `ags -n` 获取订阅中心与各格式链接。面板的 Status 页检查订阅和页面资源的 HTTP 响应及格式。Sing-box 订阅包含 TUN、DNS、路由、代理选择、延迟测试和内置 NTP，使用 TUN 需要客户端平台支持及相应权限。客户端指纹可在 `ags -c` 的第 13 项选择 Chrome（默认）或 Firefox。

WARP 先匹配域名或 geosite，随后按节点配置选择代理或直连。WARP 出口设置控制命中域名的解析地址族。节点直连在默认模式下优先使用可用 IPv4，仅有 IPv6 时使用 IPv6。直连地址族和订阅优选入口可独立配置。HTTP CONNECT 节点回落只承载 TCP。

TCP Brutal 依赖 h2mux、启用开关和已加载的 `brutal` 内核模块。服务端和结构化订阅使用一致的带宽和开关。安装入口会检查当前内核及精确匹配的头文件，Debian 的内核升级和立即重启需要分别确认。

### 流量与备份

流量采集每分钟读取回环 Clash API 的全局上传、下载计数，核心停止前再采集一次。SQLite 保存累计值与进程基线，并在进程重启、原始计数回退和手动重置时重新建立基线。

`ags -k` 的归档用于备份和恢复 `nodes.conf`。完整迁移还应私下保存全局配置、语言设置和流量数据库。

| VPS 路径 | 内容 |
| --- | --- |
| `/etc/argo-singbox/` | 已安装入口、组件、配置、数据、订阅和节点备份 |
| `/etc/argo-singbox/config/` | `argo-singbox.env`、`nodes.conf`、`sing-box.json`、`language` |
| `/etc/argo-singbox/data/` | `traffic.db`、节点链接和 geosite 缓存 |
| `/etc/argo-singbox/subscriptions/` | 生成的客户端配置、面板和二维码 |
| `/etc/nginx/conf.d/argo-singbox.conf` | 回环回源与订阅路由 |
| `/etc/systemd/system/argo-singbox-*` | Core、Tunnel 与流量采集服务 / 定时器 |
| `/usr/local/bin/ags`、`/usr/local/bin/AGS` | 管理命令 |

## 源码目录

```text
Argo-Singbox/
├── .github/workflows/mirror.yml   GitLab 镜像工作流
├── .gitattributes                 行尾规则
├── .gitignore                     本地材料和生成物
├── AGENTS.md                      维护、测试与发布约束
├── LICENSE                        GPL v3
├── README.md                      安装与使用
├── TERMINAL_UI_DESIGN.md           终端与订阅面板规范
├── argo-singbox.env.example       配置示例
├── argo-singbox.sh                 单文件入口
├── argo-singbox.sh.sha256          入口校验和
├── assets/                        订阅面板 HTML 与图标源文件
├── scripts/embed-panel.py          同步内嵌 HTML
└── tests/                         回归、回环、浏览器与 VPS 验证工具
```

单文件安装使用内嵌面板资源。维护面板时请同时保留源文件和同步工具。修改 HTML 后运行 `python scripts/embed-panel.py`，再按维护约束同步版本和校验和。

### 开源仓库与本地材料

- 从源码树移出历史审查记录、临时 VPS 测试报告和上游对照笔记。已经跟踪的文件需要随清理提交登记删除，`.gitignore` 只影响未跟踪文件。
- 凭据、真实运行配置、UUID 订阅链接、生成的订阅与二维码、流量库和节点备份应留在私有位置。若有效凭据曾进入提交，另行处理凭据轮换及历史。
- `reference/sba/` 是可选的本地只读 [SBA](https://github.com/fscarmen/sba) 对照树。个人编辑器设置、缓存、本地报告、日志与测试输出可以省略上传。统一忽略规则见 [.gitignore](.gitignore)。
- 测试脚本随源码保留。若只分发安装资产，提供 `argo-singbox.sh` 和配套 SHA256。自行维护的派生仓库可按需保留镜像工作流。

## 开发与验证

在具备 Bash、GNU 工具、jq、SQLite、Python 和 Node.js 的 Linux 环境运行本地回归。完整最低检查、浏览器和真实环境验证入口见 [AGENTS.md](AGENTS.md)，界面行为见 [TERMINAL_UI_DESIGN.md](TERMINAL_UI_DESIGN.md)。

## 许可证

[GNU General Public License v3.0](LICENSE)。

感谢 [SBA](https://github.com/fscarmen/sba) 和 [ArgoX](https://github.com/fscarmen/ArgoX) 为实现与行为对照提供参考。
