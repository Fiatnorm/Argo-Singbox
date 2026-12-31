# Argo-Singbox · AGS v2026.12.31.01

Argo-Singbox 用于在 Debian 或 Ubuntu 上部署和管理 Cloudflare Tunnel 节点。脚本安装官方 Sing-box 和 cloudflared，通过 Nginx 回源，从 `ags` 菜单管理节点、订阅和服务。

## 支持范围

- **系统**：使用 systemd 的 Debian / Ubuntu，支持 amd64 和 arm64。
- **隧道与协议**：使用 Token 的固定 Cloudflare Tunnel，支持 VLESS、VMess 和 Trojan WebSocket。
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

3. 选择「1 本地安装」，输入公开主机名和 Tunnel Token。优选入口默认 `jsdelivr.com:443`，回源端口默认 `3010`。安装完成后运行 `ags -x` 检查服务，再运行 `ags -n` 获取订阅。

### 使用配置文件

复制 [配置示例](argo-singbox.env.example)，填写隧道域名与 Token，将配置文件保存为 UTF-8，权限设为 `600`。首次安装省略 UUID 时自动生成。已安装实例可以只导入要修改的字段。

```bash
bash argo-singbox.sh -i -f /path/to/argo-singbox.env
ags -f /path/to/argo-singbox.env
```

### 常用命令

运行 `ags` 打开控制中心。命令和单字母选项支持大小写，例如 `AGS -X`。

| 命令 | 用途 |
| --- | --- |
| `ags -n` / `ags -c` | 获取节点与订阅 / 管理配置、节点和 WARP |
| `ags -r` | 打开配置维护（控制中心 12），选择 1 重载配置、2 导入配置或 0 退出脚本 |
| `ags -a` / `ags -x` | 管理服务 / 运行诊断 |
| `ags -t` / `ags -k` | 查看或重置全局流量 / 备份或恢复节点 |
| `ags -v` / `ags -i` | 更新组件 / 打开项目安装菜单 |
| `ags -l` / `ags -b` / `ags -u` | 切换语言 / 打开系统工具 / 卸载项目 |

## 节点与订阅

运行 `ags -n`，复制自适应订阅到客户端。默认名称为 `Argo-Singbox`，默认每 24 小时更新一次（需客户端支持）。识别有误时请手选格式。

| 客户端 | 自适应返回内容 |
| --- | --- |
| Mihomo、Clash Verge Rev、Stash | Clash YAML，完整规则需要支持 MRS 的 Mihomo 内核 |
| Sing-box、SFA、SFI、SFM | Sing-box JSON，含 TUN、DNS 和路由 |
| v2rayN、Throne、Neko、Shadowrocket | 按客户端生成的 Base64 节点 |
| 其他客户端 | 通用 Base64，也可手动复制原始链接 |

### 客户端分流

Mihomo 和 Sing-box 完整配置首次启动需下载 MetaCubeX 规则。仅导入节点时，分流和 DNS 由客户端设置。

- **绕过大陆**　拦截常见广告，局域网、大陆域名和大陆 IP 直连，其余走代理。按域名匹配时不额外解析 IP（AsIs）。
- **DNS**　大陆域名和节点地址用直连 DoH，其他公网域名优先用 FakeIP，远程 DoH 走代理。接管系统 DNS 需启用并授权 TUN。应用自带的加密 DNS 可能绕过这些规则。
- **IPv6**　全局直连选 IPv4 时不返回 AAAA，仍支持 IPv6 入口。自动和 IPv6 模式允许双栈。WARP 地址族单独设置。

### 节点管理

节点按 `nodes.conf` 行顺序显示。支持 UDP 的节点默认启用 UDP，HTTP 出站仅支持 TCP。

- **管理节点**：运行 `ags -c` 添加、修改或删除节点，保存后同步订阅。
- **传输设置**：默认启用带 padding 的 h2mux。可在配置中心调整多路复用和客户端指纹。TCP Brutal 依赖 h2mux 和当前内核的 `brutal` 模块。

优选入口或客户端指纹修改只更新订阅。核心配置变化会重启 Sing-box，原核心连接会断开。Cloudflare Tunnel 仅在隧道服务配置变化时重启。

## 直连与 WARP

直连默认优先使用 IPv4，仅有 IPv6 路由时使用 IPv6。在「配置中心 → WARP 分流」按域名或 geosite 配置 WARP。命中规则时走 WARP，其余流量使用节点指定出站，未指定时使用全局直连。

新增节点默认跟随全局，修改节点保留分流设置。启用 WARP 后，在「配置中心 → 9 节点 WARP」输入标签，选择 Global、Custom 或 Off，回车保留当前模式。编辑节点代理时输入 Direct 恢复直连。以上关键词不区分大小写。全局停用后所有节点使用常规出站，重新启用时沿用已保存的规则。

### 节点文件

**升级前请先另存主配置和节点文件。** 若节点仍为五字段，或主配置含 `WARP_NODE_RULES`，请用旧版卸载后重新安装，再按下方格式录入。旧归档无法直接恢复。

`/etc/argo-singbox/config/nodes.conf` 每行一个节点，格式为 `标签|协议|路径|端口|节点出站|WARP模式|WARP域名|WARP分类|WARP地址族`。行尾的空字段必须保留。若九字段 `custom` 行的第七列仍是 `warp:ipv4` 或 `warp:ipv6`，请将该列移至行尾，域名和分类依次前移一列。

```text
HK01|vless|/hk01|10003|direct|global|||
HK02|vmess|/hk02|10001|direct:ipv4|off|||
US01|trojan|/us01|10002|direct:ipv6|custom|openai.com,chatgpt.com|google|warp:ipv4
US02|vless|/us02|10004|direct|custom|all||warp:ipv6
```

| 第六列 | 行为 | 第七至九列 |
| --- | --- | --- |
| `global` | 跟随全局规则 | 全部留空 |
| `off` | 跳过 WARP | 全部留空 |
| `custom` | 仅使用本节点规则，空规则不匹配流量 | 域名、geosite 分类、`warp:ipv4` 或 `warp:ipv6` |

文件中用逗号分隔域名或分类。匹配全部目标时，第七列写 `all`，第八列留空。

在交互菜单中，`+a.com,-b.com,c.com` 表示添加 a.com、删除 b.com、添加 c.com，重复项会跳过。`None` 清空当前项，`All` 匹配全部目标。首次设置 Custom 默认使用 IPv4，切回 Global 会清除独立规则和出口。

手改 `config/argo-singbox.env` 或 `config/nodes.conf` 后执行 `ags -r`（或 `AGS -R`），选择 1 重载配置。重载失败时会保留手改内容。按提示修正后重新加载，再用 `ags -x` 检查服务和握手。

同机部署 AGS 和 AGX 时，回源、节点和统计端口不能互相占用。两者共用同一个 WARP 客户端，启用时请填写相同的代理端口（默认 `40000`）。

## 流量、备份与恢复

- `ags -t` 查看累计上传和下载流量，重启后保留历史。
- `ags -k` 备份或恢复节点及其 WARP 设置。迁移时另存 `config/argo-singbox.env`、`config/language` 和 `data/traffic.db`。
- `ags -x` 比较当前文件与上次成功配置。仅修改注释也会触发提醒。

同一项目一次只能应用一项配置变更。订阅生成期间仍可读取旧文件。重载失败时，先修正手改内容，再运行 `ags -r` 选择 1。

**恢复参考**　`/etc/argo-singbox/data/last-good.tar` 保存最近成功应用的主配置和节点文件。可解到私有目录比对。快照含 Token，请勿分享或用作 `ags -k` 的导入文件。

## 问题反馈

遇到安装或连接问题时，先运行 `sudo ags -x`。提交问题时附上 AGS 版本、系统版本、复现步骤和诊断错误，提交前移除 Token、UUID 和订阅地址。[GitHub Issues](https://github.com/Fiatnorm/Argo-Singbox/issues)

## 许可证

项目以 [GNU General Public License v3.0](LICENSE) 发布。

## 致谢

- 感谢 [GeoJS](https://www.geojs.io/) 提供公网 IP 与地理信息查询，查询失败时使用 [ident.me](https://api.ident.me/) 回退。
- 感谢 [Abacus](https://v2.jasoncameron.dev/abacus/) 提供脚本执行计数 API。
- 感谢 [ArgoX](https://github.com/fscarmen/ArgoX) 和 [sba](https://github.com/fscarmen/sba) 提供实现参考。

## 免责声明

本程序面向非营利的学习和了解用途。作者倡议下载后 24 小时内删除，并避免用于商业用途。代码的授权条款以仓库中的 [GPLv3](LICENSE) 为准。相关文字、数据及图片的版权归各自权利人所有，转载时请注明来源并遵守相应授权。

部署和使用本程序须遵守本免责声明及服务器所在地、使用者所在地适用的法律法规。程序作者对使用者的不当行为及其后果不承担责任。
