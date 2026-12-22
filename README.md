# Argo-Singbox · AGS v2026.12.22.01

Argo-Singbox 用于在 Debian 或 Ubuntu 上部署和管理 Cloudflare Tunnel 节点。脚本安装官方 Sing-box 和 cloudflared，通过 Nginx 回源，从 `ags` 菜单管理节点、订阅和服务。

## 支持范围

- **系统**：使用 systemd 的 Debian / Ubuntu，支持 amd64 和 arm64。
- **隧道与协议**：使用 Token 的固定 Cloudflare Tunnel，支持 VLESS、VMess 和 Trojan WebSocket。
- **订阅**：原始节点链接、Base64、Clash/Mihomo、Sing-box 和按客户端识别的自适应订阅。
- **管理**：支持节点独立出站、WARP 分流、全局累计流量、节点备份和中英文界面。

## 安装与管理

### 首次安装

1. 在 Cloudflare 创建固定 Tunnel，复制 Tunnel Token，并将公开主机名（Public Hostname）的服务地址设为 `http://127.0.0.1:3010`。如果自定义回源端口，请在两处填写相同的端口。
2. 在 VPS 上进入 root Shell（例如运行 `sudo -i`），下载并校验安装脚本。

   ```bash
   base_url='https://raw.githubusercontent.com/Fiatnorm/Argo-Singbox/main'
   apt-get update &&
     apt-get install -y curl ca-certificates &&
     curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-singbox.sh" &&
     curl -fsSL --retry 3 --connect-timeout 10 -O "$base_url/argo-singbox.sh.sha256" &&
     sha256sum -c argo-singbox.sh.sha256 &&
     bash argo-singbox.sh -i
   ```

3. 选择「1 本地安装」，输入公开主机名和 Tunnel Token。优选入口默认 `saas.sin.fan:443`，回源端口默认 `3010`。安装完成后运行 `ags -x` 检查服务，再运行 `ags -n` 获取订阅。

### 使用配置文件

复制 [配置示例](argo-singbox.env.example)，填写隧道域名与 Token，将配置文件权限设为 `600`。首次安装省略 UUID 时自动生成。已安装实例可以只导入要修改的字段。

```bash
bash argo-singbox.sh -i -f /path/to/argo-singbox.env
ags -f /path/to/argo-singbox.env
```

### 常用命令

运行 `ags` 打开控制中心。命令和单字母选项支持大小写，例如 `AGS -X`。

| 命令 | 用途 |
| --- | --- |
| `ags -n` / `ags -c` | 获取节点与订阅 / 管理配置、节点和 WARP |
| `ags -a` / `ags -x` | 管理服务 / 运行诊断 |
| `ags -t` / `ags -k` | 查看或重置全局流量 / 备份或恢复节点 |
| `ags -v` / `ags -i` | 更新组件 / 打开项目安装菜单 |
| `ags -l` / `ags -b` / `ags -u` | 切换语言 / 打开系统工具 / 卸载项目 |

## 节点与订阅

- **管理节点**：运行 `ags -c` 添加、修改或删除节点，保存后同步订阅。节点出站可选直连、指定 IPv4/IPv6 直连、HTTP CONNECT（仅 TCP）或 SOCKS5。
- **导入客户端**：客户端收到订阅名称 `Argo-Singbox` 和 24 小时更新间隔。从 `ags -n` 复制与客户端匹配的订阅链接，粘贴到客户端的订阅导入页面。也可打开订阅面板，在 Status 页检查链接和格式。Sing-box 订阅包含 TUN、DNS 和路由，启用 TUN 需要客户端平台支持和相应权限。
- **传输设置**：默认启用带 padding 的 h2mux。可在配置中心调整多路复用和客户端指纹。TCP Brutal 依赖 h2mux 和当前内核的 `brutal` 模块。

优选入口或客户端指纹修改只更新订阅。核心配置变化会重启 Sing-box，原核心连接会断开。Cloudflare Tunnel 仅在隧道服务配置变化时重启。

## 直连与 WARP

直连默认优先使用 IPv4，仅有 IPv6 路由时使用 IPv6。在「配置中心 → WARP 分流」按域名或 geosite 配置 WARP。命中规则时走 WARP，其余流量使用节点指定出站，未指定时使用全局直连。

启用 WARP 时可选 warp-IPv4（默认）或 warp-IPv6。节点默认继承全局规则，也可单独设置域名、geosite 和出口。域名输入 `All` 匹配全部目标，输入 `None` 取消全匹配。独立规则为空时该节点不走 WARP，选择「恢复全局设置」可重新继承。

## 流量统计与备份

`ags -t` 显示全局累计上传量和下载量。`ags -k` 导出或恢复节点列表。若需迁移完整配置与历史数据，请另行保存 `argo-singbox.env`、`language` 和 `traffic.db`。单节点 WARP 规则保存在环境配置中。

## 项目结构

| 仓库路径 | 内容 |
| --- | --- |
| [argo-singbox.sh](argo-singbox.sh) | 安装与管理入口 |
| [argo-singbox.env.example](argo-singbox.env.example) | 配置文件示例 |
| [assets/](assets/) / [scripts/](scripts/) | 订阅面板资源与维护脚本 |
| [tests/](tests/) | 配置、服务和界面回归测试 |

VPS 上的数据集中在 `/etc/argo-singbox/`。`config/` 存放设置和节点，`data/` 存放流量数据库，`subscriptions/` 存放客户端订阅与面板。

## 问题反馈

遇到安装或连接问题时，先运行 `sudo ags -x`。提交问题时附上 AGS 版本、系统版本、复现步骤和诊断错误，提交前移除 Token、UUID 和订阅地址。[GitHub Issues](https://github.com/Fiatnorm/Argo-Singbox/issues)

## 许可证

项目以 [GNU General Public License v3.0](LICENSE) 发布。

## 致谢

- 感谢 [GeoJS](https://www.geojs.io/) 提供公网 IP 与地理信息查询。
- 感谢 [Abacus](https://v2.jasoncameron.dev/abacus/) 提供脚本执行计数 API。
- 感谢 [ArgoX](https://github.com/fscarmen/ArgoX) 和 [sba](https://github.com/fscarmen/sba) 提供实现参考。

## 免责声明

本程序面向非营利的学习和了解用途。作者倡议下载后 24 小时内删除，并避免用于商业用途。代码的授权条款以仓库中的 [GPLv3](LICENSE) 为准。相关文字、数据及图片的版权归各自权利人所有，转载时请注明来源并遵守相应授权。

部署和使用本程序须遵守本免责声明及服务器所在地、使用者所在地适用的法律法规。程序作者对使用者的不当行为及其后果不承担责任。
