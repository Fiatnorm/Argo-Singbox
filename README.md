# Argo-Singbox · AGS v2026.12.17.05

Argo-Singbox 在 Debian 或 Ubuntu 上部署基于 Cloudflare Tunnel 的 Sing-box 服务，提供节点与订阅管理、WARP 分流、流量统计和节点备份。

## 支持范围

- Debian / Ubuntu、systemd、amd64 / arm64。
- 固定 Cloudflare Tunnel Token、官方 cloudflared 和本机 Nginx 回源。
- 官方 [Sing-box](https://github.com/SagerNet/sing-box) 稳定版。
- VLESS、VMess 和 Trojan WebSocket，默认启用带 padding 的多路复用。
- 原始链接、Base64、Clash/Mihomo、Sing-box 和 User-Agent 自适应订阅。
- 每节点 HTTP CONNECT / SOCKS5 或 IPv4 / IPv6 直连。Cloudflare WARP 支持域名与 geosite 分流。
- Clash API 与 SQLite 全局累计流量统计。

## 安装与管理

在 Cloudflare 创建固定 Tunnel 并准备 Token，将 Public Hostname 的 Service 指向 `http://127.0.0.1:3010`。如果安装时修改回源端口，请同步修改 Cloudflare 中的 Service 地址。

首次安装请在 Debian 或 Ubuntu 的 root Shell 执行以下命令。普通用户可通过 `sudo -i` 或 `su -` 切换到 root。命令会安装 curl 与 CA 证书，再从 GitHub 的 `main` 分支下载并校验脚本。

```bash
base_url='https://raw.githubusercontent.com/Fiatnorm/Argo-Singbox/main'
apt-get update &&
  apt-get install -y curl ca-certificates &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-singbox.sh" &&
  curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-singbox.sh.sha256" &&
  sha256sum -c argo-singbox.sh.sha256 &&
  bash argo-singbox.sh -i
```

进入菜单后选择「1 本地安装」使用刚校验的脚本。「2 在线安装」也从 `main` 下载脚本与 SHA256 校验文件。优选入口默认 `www.wto.org:443`，填写时省略端口则使用 `443`。首次安装默认回源端口为 `3010`，重装时回车沿用已保存的端口。

从文件安装时，复制 [配置示例](argo-singbox.env.example)，填入自己的隧道域名和 Token，并将文件权限设为 `600`。首次安装如未指定 UUID，脚本会自动生成。已安装实例可只导入需要修改的字段，省略 UUID 时沿用当前值。

```bash
bash argo-singbox.sh -i -f /path/to/argo-singbox.env
ags -f /path/to/argo-singbox.env
```

管理命令和单字母参数支持大小写，例如 `ags -x` 和 `AGS -X` 都执行诊断，`ags -i -f 文件` 和 `AGS -I -F 文件` 都从配置文件安装。

```text
ags             控制中心
ags -n          节点与订阅
ags -c          配置中心
ags -a          服务管理
ags -t          流量统计
ags -x          运行诊断
ags -i          项目安装
ags -v          组件更新
ags -k          备份恢复
ags -b          系统工具
ags -u          项目卸载
ags -l          切换语言
ags -f 文件     导入配置
```

| VPS 路径 | 内容 |
| --- | --- |
| `/etc/argo-singbox/` | 已安装入口、组件、配置、数据、订阅和节点备份 |
| `/etc/argo-singbox/config/` | `argo-singbox.env`、`nodes.conf`、`sing-box.json`、`language` |
| `/etc/argo-singbox/data/` | `traffic.db`、节点链接和 geosite 缓存 |
| `/etc/argo-singbox/subscriptions/` | 客户端配置、订阅面板和二维码 |
| `/etc/nginx/conf.d/argo-singbox.conf` | 回环回源与订阅路由 |
| `/etc/systemd/system/argo-singbox-*` | Core、Tunnel 与流量采集服务及定时器 |
| `/usr/local/bin/ags`、`/usr/local/bin/AGS` | 管理命令 |

## 节点与订阅

客户端连接优选入口，使用隧道域名作为 TLS SNI 和 WebSocket Host。Cloudflare 终止 TLS，cloudflared 将请求交给本机 Nginx，再由 Nginx 按 WebSocket 路径转发到 Sing-box 回环入站。

`nodes.conf` 每行采用以下格式，协议值为 `vless`、`vmess`、`trojan`。通过 `ags -c` 管理节点时，脚本检查端口冲突，并同步服务配置、节点链接和订阅。

```text
标签|协议|路径|端口|节点出站
```

| 第五字段 | 行为 |
| --- | --- |
| 留空 | 使用全局直连设置 |
| `direct:ipv4` / `direct:ipv6` | 指定此节点的直连地址族 |
| `http://user:pass@host:port` | HTTP CONNECT，承载 TCP |
| `socks5://user:pass@host:port` | SOCKS5 |

通过 `ags -n` 获取订阅面板和各格式链接。面板的 Status 页检查订阅和页面资源的 HTTP 响应及格式。`ags -l` 可切换简体中文和英文，订阅首页跟随语言设置。

Sing-box 客户端订阅包含 TUN、DNS、路由、代理选择、延迟测试和内置 NTP。使用 TUN 需要客户端平台支持及相应权限。客户端指纹可在配置中心的第 13 项选择 Chrome（默认）或 Firefox。

TCP Brutal 依赖 h2mux、启用开关和已加载的 `brutal` 内核模块。服务端与结构化订阅同步开关和带宽。安装入口检查当前内核及精确匹配的头文件。在 Debian 上，升级内核与立即重启分别确认。

## 直连与 WARP

默认直连优先使用可用 IPv4，仅有 IPv6 时使用 IPv6。直连地址族可独立于订阅优选入口配置。WARP SOCKS5 默认监听 `40000`，WARP 域名或 geosite 规则优先匹配，随后按节点出站、全局直连的顺序处理。

在「WARP 分流 → 6 节点 WARP 设置」按标签选择节点。默认节点使用全局域名、geosite 和 WARP 地址族。启用独立规则后，节点按自己的规则匹配，未命中的流量沿用原有代理或直连。域名字段单独输入 `all` 可让该节点的所有目的地址走 WARP。地址族控制域名解析，IP 字面量保持原地址族。「恢复全局设置」清除独立规则。

## 流量统计

`ags -t` 查看或重置全局累计上传量与下载量。定时器每分钟读取回环 Clash API 的全局计数，核心停止前再采集一次。SQLite 保存累计值与进程基线。核心重启、原始计数回退或手动重置后，脚本重新建立基线。

## 备份与恢复

`ags -k` 导出和恢复 AGS 节点归档，归档保存五字段的 `nodes.conf`。完整迁移还需单独保存环境配置、语言设置和流量数据库。节点独立 WARP 规则随环境配置的 `WARP_NODE_RULES` 迁移。

## 与 Argo-Xray 同机运行

两个项目使用各自的管理命令、配置文件和回源端口。为两个项目分别配置 Tunnel 与 Public Hostname，并按各自端口映射。两个项目共用 Nginx，AGS 在配置变更时平滑重载 Nginx，卸载时保留另一项目依赖的共享组件。

同机启用 WARP 时，两个项目共用官方客户端的 SOCKS5 监听。先启用一个项目，再在另一项目的 WARP 菜单接受共享端口。监听端口被另一项目使用时，脚本会拒绝更改。

## 问题反馈

遇到安装、更新或连接问题时，先运行 `sudo ags -x`。WS/TLS 诊断覆盖传输握手，客户端认证和实际流量可通过客户端另行验证。反馈时可提供脚本版本、系统版本、复现步骤和诊断错误行。[GitHub Issues](https://github.com/Fiatnorm/Argo-Singbox/issues)

## 许可证

[GNU General Public License v3.0](LICENSE)。

## 致谢

感谢 [SBA](https://github.com/fscarmen/sba) 和 [ArgoX](https://github.com/fscarmen/ArgoX) 为实现与行为对照提供参考。
