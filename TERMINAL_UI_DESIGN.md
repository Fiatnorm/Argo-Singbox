# Argo-Singbox 终端与订阅中心设计

对应版本 `2026.12.17.05`。默认简体中文，`ags -l` 或控制中心 11 切换中英文，保存到 `config/language` 后重绘。终端译文优先匹配完整词条，混合文字采用最早出现的最长词条。

## 终端布局

- 字标为六行 ASCII 图案。标题、分隔线和页头使用 64 显示列，宽度按 UTF-8 码点计算。品牌、功能特性、系统环境和执行次数各占一行，值从第 15 列开始，其他键值从第 21 列开始。URL、URI、标签、路径与字段值完整显示。
- 固定文案用 ASCII 半角标点，保留 `◆ ▸ › ✓ ! ✗ •` 和 `·`。标题与线条用蓝色，正常与通过用绿色，警告、菜单编号和版本数字用黄色，错误用红色。节点概览、内存数字、管理命令和优选入口输入用紫色。
- stdout 和 stderr 分别判断 TTY。非 TTY、`TERM=dumb` 或 `NO_COLOR` 时去除 ANSI。交互终端启用 readline，按不可见序列处理 ANSI 宽度。
- 交互启动先清屏，字标前无空行。非零数字选择与下一页之间留一空行，节点列表标题前不另加空行。选择后及分组标题前停顿 60 ms，重定向时跳过清屏和停顿。直接执行退出时 stdout 追加一空行。
- 系统行显示发行版名称、版本、架构和数字内核版本。执行次数显示 Abacus 的原值 `Executed N times`，失败显示 `Unavailable`。短命令隐藏次数，`ags -u` 跳过计数请求。

## 导航与输入

页头使用 `Enter · 默认 | 0 · 退出`。Enter 采用安全默认值，菜单和输入中的 `0` 退出脚本。确认使用 `? [y/N]: `，卸载须输入 `REMOVE`。

| 控制中心 | 编号与动作 |
| --- | --- |
| 常用操作 | 1 节点订阅、2 配置中心、3 服务管理 |
| 运行观测 | 4 流量统计、5 运行诊断 |
| 系统维护 | 6 组件更新、7 创建备份 / 恢复配置、8 系统工具 |
| 项目管理 | 9 项目安装、10 项目卸载、11 语言设置 |

| 配置中心 | 动作 |
| --- | --- |
| 1–4 | Token / 域名、优选入口、回源端口、全局 UUID |
| 5–8 | 节点列表、添加节点、修改节点、删除节点 |
| 9–13 | WARP 分流、h2mux / TCP Brutal、配置导入、节点落地 IP、客户端指纹 |

- 用 `[已配置]`、`[默认]`、`[必填]`、`[逗号分隔]` 等短提示，长说明另起一行。代理示例按 HTTP、SOCKS5、`-` 恢复直连排列，新节点提示 `[默认直连]`，认证信息不回显。节点表按内容定宽，协议列至少 8 列，代理类型对齐，HTTP 显示 `(TCP only)`。
- 指纹选项为 `1 chrome (默认)` 和 `2 firefox`，回车保留当前值。双栈直连提示中的默认地址族跟随当前节点。
- 安装菜单 1 本地、2 在线。在线安装下载并校验 GitHub 脚本。先询问优选入口（默认 `www.wto.org:443`），再询问回源端口（首次默认 `3010`，重装回车保留当前值），端口输入和依赖输出间留一行。

## WARP、传输与服务

- WARP 状态依次显示 WARP、SOCKS5、域名规则、geosite 规则、WARP 出口。菜单 1–6 依次为启用、停用、域名规则、geosite 规则、WARP 出口、节点 WARP 设置。域名与 geosite 子菜单使用 1 添加、2 删除。geosite 查询链接仅在添加分类及启用流程的规则输入前展示。
- 出口页显示 `1 warp-IPv4`、`2 warp-IPv6`，回车保留现值。节点设置按标签选择，提供独立域名、geosite、地址族、单独的 `all` 和恢复全局设置。同机 WARP 启用页默认采用共享端口，禁止改写正在共享的端口。
- 传输页 1–6 依次为安装 / 更新 TCP Brutal、启用、停用、带宽、启用 h2mux、停用 h2mux。内核预检、同步开关和两次 Debian 确认遵循 [AGENTS.md](AGENTS.md)。缺少内核模块时显示 `不可用 · 缺少 brutal 内核模块`。
- 服务页显示 Argo Tunnel、Sing-box Core、流量采集和 Nginx。`重启核心服务` 的范围为 Nginx、Sing-box Core、Argo Tunnel。备份菜单使用 `创建备份 / 恢复配置`。

## 状态与诊断

- 运行状态依次显示服务和功能、节点概览、域名/优选入口/回源、VPS IPv4、VPS IPv6、全局流量、运行内存和组件版本。节点落地 IP 在配置中心查看。组件名与分隔符为白色，版本数字为黄色。
- 内存统计为相关进程唯一 PID 的 RSS 总和，包含管理脚本、Nginx master/workers、Sing-box、cloudflared、流量采集及 SQLite 子进程、已安装的 WARP。进程不可读时标记统计不完整。
- 诊断依次显示状态报告、配置检查、服务状态及诊断结果。配置先查 Sing-box 再查 Argo Token。严格验证 TLS 证书，WS 成功提示为 `✓ /path WS and TLS 握手正常.`，统计警告和失败时只计实际检查项。Tunnel 域名不一致仅提示核对映射。

## 订阅中心

- 终端依次显示订阅面板、原始（`/raw`）、自适应（`/auto`）、Base64（`/base64`）、Clash/Mihomo（`/clash`）及 Sing-box（`/sing-box`）。URI 单行完整展示，仅自适应订阅显示二维码。非 TTY、`TERM=dumb` 和 `NO_COLOR` 使用 UTF-8 二维码。
- 网页标题为 `AGS 订阅中心` / `AGS Subscription Center`。Material 3 主题默认浅色，由浏览器保存选择。保留 R2Gate 风格导航，内容居中且最大宽度 1120px，行高 54px。协议徽标位于标题旁，导航简称 Subs。
- 七列为 File / Format / Modified / Size / Copy / Open / Download。文件名、表头、导航分别为 16px、14px、12px。桌面 File 组合约 116px，图标槽 34px、间距 8px，表头左移 14px。动作列与按钮宽 112px，按钮高 44px，列间距 12px。窄屏保留七列，隐藏文件图标槽，动作保留可访问名称。
- 日期格式为 `31 Aug 2026 11:10:53`，从 1000B 起显示 KB。自适应订阅沿用 Base64 修改时间，大小显示 `By client`。复制完整链接并显示结果，文件名本身不跳转。
- Status 和 `#status` 直接检查订阅 HTTP 响应、格式与面板资源，失败时显示原因，`Check again` 可重试。导航、列名及既有状态短语保持英文。协议链接指向仓库 LICENSE，交互动效遵循减少动态效果设置。
- `/sing-box` 输出缩进 JSON，类型为 `text/plain`。配置事务同步 `index.zh.html`、`index.en.html`、`index.html` 和图标，首页语言跟随脚本设置。面板源文件见 [assets/](assets/)。

## 验证

终端使用 [UI 回归](tests/ui-smoke.sh)、[布局](tests/ui-layout-smoke.sh)、[输入](tests/ui-request-smoke.sh) 和 [交互](tests/ui-interaction-smoke.sh) 测试。面板用 [浏览器测试](tests/subscription-browser-smoke.js) 检查双语、主题、窄屏、订阅操作和 Status。
