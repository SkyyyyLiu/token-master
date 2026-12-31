<div align="center">
  <img src="docs/images/app-icon.png" width="128" height="128" alt="Token Master App Icon" />
  <h1>Token Master</h1>
  <p><strong>原生 macOS 液态磨砂玻璃 AI 额度与系统电量悬浮仪表盘</strong></p>
  <p>
    MacBook 物理刘海像素级贴合 · Apple Watch 同心双环 / 并排双环 · 首次安装自动检测本机工具 · 100% 本地隐私
  </p>
  <p>
    <strong>简体中文</strong> · <a href="README.en.md">English</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-v1.3.4-0071E3?style=flat-square" alt="Version 1.3.4" />
    <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0071E3?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## ✨ 真实桌面效果与核心亮点

<p align="center">
  <img src="docs/images/v130-desktop-scene.jpg" alt="Token Master on macOS Desktop" width="100%" />
</p>

<p align="center">
  <img src="docs/images/v130-showcase-ui.jpg" alt="Token Master v1.3.0 Dual-Ring & Liquid Glass Showcase" width="100%" />
</p>

- **双周期智能双环（5h + 周额度）**
  - **≤ 2 个显示渠道**：自动展开同品牌色并排双环（5h 在前、周限在后，绝不跨刘海劈开）。
  - **> 2 个显示渠道**：自动切为 **Apple Watch 同心双环**（外环 5h 品牌色 + 内环周限冰铂银白）；文字每 2 分钟柔切 8 秒展示周额度，**悬停任意双环即刻查看周额度**（可在设置中切换「并排显示」或「套环显示模式」）。
- **开箱自动识别已装工具**：首次启动纯本地毫秒级检测本机已安装的 Antigravity、Codex、Claude、WorkBuddy 及 MacBook 内置电池——有就显示，没装不打扰。
- **全型号刘海像素级适配 + 自由停靠**：自动适配 13"/14"/15"/16" MacBook 刘海与外接屏；直接拖动可磁吸至顶部或左右边缘（侧边自动收缩为弧形耳翼，悬停滑出）；长按圆环拖拽排序；全屏看视频/演示自动隐身。
- **原生系统电量环**：实时读取 IOKit 功耗（W）、健康度、循环次数与预估待机/充满时长，笔记本默认开启，台式机自动隐藏。
- **有生命力的动效**：低于 10% 渐变变速红线呼吸预警；5h/周窗口重置或电池充满自动播放合环动效；菜单栏动态玻璃流沙漏图标。

<p align="center">
  <img src="docs/images/hourglass-matrix.gif" width="180" alt="Token Master Hourglass Animation" />
</p>

---

## 📦 安装与自动更新

### 方式一：直接下载（推荐）

1. 前往 [**Releases 页面**](https://github.com/SkyyyyLiu/token-master/releases/latest) 下载最新的 [`Token-Master-v1.3.4-arm64.zip`](https://github.com/SkyyyyLiu/token-master/releases/download/v1.3.4/Token-Master-v1.3.4-arm64.zip)（Apple Silicon，macOS 14.0+）。
2. 双击解压，将 **Token Master.app** 拖入 **应用程序（Applications）** 打开即可。
3. **关于 macOS 安全提示**：当前安装包经 ad-hoc 签名并受 Sparkle Ed25519 更新签名保护，但暂未经过 Apple Developer ID 公证。首次打开若提示无法验证开发者，核对 Release 公布的 SHA-256 后，在 **系统设置 → 隐私与安全性** 点击 **「仍要打开」** 即可。
4. **应用内签名更新**：内置 [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle) 每小时后台静默检查更新，有新版本时顶部胶囊亮起蓝色 `↑` 角标；点击「设置 → 软件更新」验签后手动确认安装，绝不后台静默强装。

### 方式二：源码编译（开发者）

```bash
git clone https://github.com/SkyyyyLiu/token-master.git
cd token-master
./scripts/build_app.sh
```

---

## 🔌 支持的工具与隐私承诺

**100% 本地优先、只读安全、零隐私上传**——绝不向第三方上传任何 API Key、对话记录或账号凭证。

| 工具 | 接入方式 | 首次配置说明 |
| :--- | :--- | :--- |
| **Antigravity** | 官方 CLI `agy usage --json`（顶栏专注 Gemini，详情页按 Gemini / Claude & GPT 分区） | 已装 `agy` 自动同步；未装时终端运行 `curl -fsSL https://antigravity.google/cli/install.sh \| bash` |
| **Codex** | 本地只读 `~/.codex/sessions/*.jsonl` + 官方只读 `codex app-server` | 免命令行，本机用过 Codex App / CLI 即自动显示 |
| **Claude** | Claude Code 官方 `statusLine` JSON 钩子 | 点开 Claude 详情卡一键复制桥接脚本写入 `~/.claude/settings.json` |
| **DeepSeek** | 官方公开接口 `GET https://api.deepseek.com/user/balance` + 本地 24h 消耗趋势 | 在设置开启后点击蓝鲸环粘贴 API Key（加密存于 macOS 钥匙串，只写不可读） |
| **WorkBuddy** | 本地只读 `~/.workbuddy/workbuddy.db` | 在设置开启并填入当前剩余积分锚点 |
| **系统电量** | 原生只读 `IOKit`（`AppleSmartBattery`）事件监听 | 免配置，MacBook 自动开启，插拔电源毫秒级响应 |

> **⚠️ WorkBuddy 积分免责声明**
> WorkBuddy 采用积分制且未开放官方实时余额查询 API，本地数据库也不记录账户总剩余积分。本工具仅通过「手动锚点 − 本地会话消耗」估算趋势，**仅供参考，不能准确反映账户实际剩余积分**；准确余额请以 WorkBuddy 客户端或官网账单为准。

---

## 📝 近期更新日志

- **v1.3.4** *(2026-12-31)*：新增低余量（`< 5%`）极速自动刷新机制——当任意 Token 工具处于 `1%–4%` 临近耗尽区间时自动切入 15 秒定向高频同步（归零或恢复后自动降速），彻底消除“已被限流却仍显示 2%–3%”的延迟感。
- **v1.3.3** *(2026-12-25)*：加固全屏自动隐身防误判逻辑，彻底排除后台调光/护眼/刘海工具覆盖层及“自动隐藏菜单栏”导致的 MacBook 内置屏误隐藏问题。
- **v1.3.2** *(2026-12-25)*：彻底修复 MacBook 刘海屏原生全屏与网页全屏视频（如 YouTube / B站）胶囊不隐藏问题，由 macOS 系统级原生退出全屏 Space，同时保留 PPT 放映与强制无边框全屏自动隐身。
- **v1.3.1** *(2026-12-25)*：升级全屏自动隐身检测，覆盖 Keynote/PowerPoint 全屏放映及强制无边框全屏，且不误伤铺满桌面的普通窗口。
- **v1.3.0** *(2026-12-25)*：新增类似于 Apple Watch 同心环的设计（外环 5h 品牌色 + 内环周限冰铂银白，每 2 分钟柔切 8 秒且悬停即看）与 ≤ 2 渠道同品牌色并排双环；设置新增「并排显示 / 套环显示模式」；Antigravity 顶栏专注 Gemini；首次安装自动检测本机已装工具。
- **v1.2.1** *(2026-12-25)*：修复 Antigravity 底层多模型组与 5h/周限选桶逻辑，严格过滤未启用/过期窗口；详情页按 Gemini 与 Claude/GPT 独立分组展示；后台调用 `agy` 禁用自更新防阻塞。
- **v1.2.0** *(2026-12-24)*：新增内置 Sparkle 2.11.1 Ed25519 签名更新（每小时静默检测 + 蓝色 `↑` 角标）；优化 Codex 最短有效窗口优先与耗尽阻断逻辑；设置选中项深浅色蓝调高亮。
- **v1.1.0** *(2026-12-23)*：新增原生 macOS 系统电量圆环（实时功耗/健康度/循环次数）；全型号 MacBook 刘海像素级自适应；菜单栏 18pt 动态玻璃流沙漏图标；顶栏常驻深色玻璃 + 详情面板深浅自适应。

---

## 📄 开源许可与作者

© 2026 **胡子盖** · 基于 [MIT License](LICENSE) 开源（内含 [Sparkle](https://github.com/sparkle-project/Sparkle/blob/2.11.1/LICENSE) 许可声明）。设计细节见 [docs/DESIGN.md](docs/DESIGN.md)，发布流程见 [updates/README.md](updates/README.md)。

- YouTube：[youtube.com/@胡子盖](https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96) · bilibili：[space.bilibili.com/218610189](https://space.bilibili.com/218610189) · Email：[horffsky@gmail.com](mailto:horffsky@gmail.com)
