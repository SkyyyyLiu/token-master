<div align="center">
  <img src="docs/images/app-icon.png" width="144" height="144" alt="Token Master App Icon" />
  <h1>Token Master</h1>
  <p><strong>轻量原生 macOS 液态磨砂玻璃 AI 额度与余额悬浮仪表盘</strong></p>
  <p>
    贴合 MacBook 物理刘海 · 全尺寸刘海像素级自适应 · 左右边缘自由磁吸 · 零侵入本地隐私架构
  </p>
  <p>
    <strong>简体中文</strong> · <a href="README.en.md">English</a>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0071E3?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI + AppKit" />
    <img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## ✨ 为什么做 Token Master？

同时使用 **Antigravity、Codex、Claude、DeepSeek API、WorkBuddy** 等多个 AI 工具时，最烦人的就是频繁切窗口查剩余额度和 5 小时 / 每周重置时间。

**Token Master** 是一款纯原生 SwiftUI + AppKit 打造的 macOS 轻量桌面悬浮工具：它能实时读取硬件刘海与菜单栏几何参数，自动适配不同型号 MacBook 的刘海尺寸并严丝合缝贴齐菜单栏下沿（绝不压住下方浏览器边框），并在 **v1.1.0** 新增了原生 **macOS 系统电量圆环**（笔记本默认开启并排在最右侧，台式机自动隐藏），让你连系统自带电池图标都可以收起来，用余光就能掌控所有 AI 工具余量与电脑电量。

<p align="center">
  <img src="docs/images/hourglass-matrix.gif" width="240" alt="Token Master Matrix Binary Hourglass Animation" />
</p>

---

## 📸 操作界面展示

### 展开面板 · 单工具深度详情 · DeepSeek 24h 消耗趋势
<p align="center">
  <img src="docs/images/ui-overview-and-detail.jpg" alt="Token Master Popover Overview, Codex Alert, and DeepSeek 24h Spend" width="100%" />
</p>

### 物理刘海双翼 · 侧边弧形耳翼悬停滑出 · 液态玻璃设置面板
<p align="center">
  <img src="docs/images/ui-dock-and-settings.jpg" alt="Token Master Notch Dual-Wing, Side Ear Tab, and Settings" width="100%" />
</p>

---

## 🎨 设计思路与视觉元素

完整的视觉推演与工程决策详见 [docs/DESIGN.md](docs/DESIGN.md)，核心设计原则如下：

1. **原生苹果磨砂玻璃美学（Liquid Glass）**
   - 底层使用 AppKit `NSVisualEffectView`（`.popover` + `CALayer` 连续超椭圆遮罩），自动跟随 macOS 浅色/深色外观切换；
   - 顶部标签切换器与功能按钮采用带顶部镜面高光渐变和 `matchedGeometryEffect` 弹簧滑动的液态透明玻璃滑块。
2. **「单层环表余量 + 清晰文字表时间」的克制减法**
   - 圆环专职呈现剩余额度/余额状态，避免双层嵌套带来的视觉杂乱；重置倒计时以等宽数字清晰呈现。
   - **五套互不撞色的原生品牌主题色与 45° 零接缝琉璃流光**：
     | 工具 | 原生图标来源 | 主题色系 | 展示形式 |
     | :--- | :--- | :--- | :--- |
     | **Antigravity** | 本地 `Antigravity.app` 原生四色 `A` | Google 四色极光彩虹环 | 5h / 7 天窗口百分比 + 重置倒计时 |
     | **Codex** | 本地 `Codex` 原生浅/深双版蓝紫云朵 `>_` | 虹彩紫罗兰 → 电光钴蓝 | 5h / 7 天窗口百分比 + 重置倒计时 |
     | **DeepSeek** | 官方正版蓝色小鲸鱼 | 晴空冰青 → 深海宝石蓝 | 纯货币余额（CNY/USD）+ 24h 自动消耗柱状图 |
     | **Claude** | 本地 `Claude.app` 或官方暖橙放射星芒 | 琥珀暖杏 → 陶土焦糖橙 | 5h / 7 天窗口百分比 + 重置倒计时 |
     | **WorkBuddy** | 本地 `WorkBuddy.app` 原生翡翠绿小猫 | 清透薄荷 → 翡翠祖母绿 | 剩余积分 + 本地数据库自动扣减（默认隐藏） |
     | **系统电量** *(v1.1.0)* | 原生 IOKit 实时监测（充电闪电 `⚡` / 电源插头 `🔌`） | 亮青柠黄绿（低电模式/≤20% 琥珀黄，≤10% 呼吸红，充满合环动效） | 电量百分比 + 预估待机/充满 + 实时功率(W)/健康度/循环次数 |
3. **有生命力的微交互动效**
   - **充能绘制动画**：每次点开或切换工具详情时，圆环与进度横条从 `0` 按苹果缓出曲线丝滑充能至当前余量；
   - **渐变变速呼吸红线预警**：当百分比工具 `< 10%`、DeepSeek `< 10` 或 WorkBuddy `< 100 分` 时开启红色正弦呼吸灯——刚跌破红线时舒缓（`2.6s`/周期），越接近 `0` 呼吸越快（最快封顶 `0.9s`/周期）；
   - **窗口重置充满合环**：当 5h 或 7 天窗口到期重置，圆环自动从重置前的旧余量一路充能拉满并绽放主题色光波涟漪（若收在侧边耳翼中会自动探出 `3.2s` 提醒后再缩回）。
4. **应用图标隐喻**
   - 一座无边框的深邃午夜液态玻璃时间沙漏，流淌的极光细沙中半埋着 Gemini、ChatGPT、DeepSeek、WorkBuddy、Claude 五枚晶莹微缩徽章，象征「掌控所有 AI Token 与周期重置」。

---

## 🧭 手势与多屏 / 多型号刘海适配

| 操作 / 特性 | 触发方式 | 效果 |
| :--- | :--- | :--- |
| **查看单工具详情** | 单击任意圆环 | 直接弹出该工具的精简 `328pt` 详情卡，顶部可一键切回总览 |
| **调整圆环排列顺序** | **原地长按某个圆环约 `0.42s`**（触控板轻震浮起）后拖动 | 实时丝滑互换工具排列顺序并自动保存 |
| **自由换边 / 跨屏停靠** | **直接按住胶囊拖动**至顶部刘海、屏幕左侧或屏幕右侧松手 | 磁吸停靠并自动旋转排版；支持跨显示器拖拽 |
| **侧边自动隐身耳翼** | 停靠在屏幕左/右侧边缘 | 平时自动收缩为 `15pt` 宽弧形磨砂耳翼，鼠标移入丝滑滑出大环简显胶囊，移出自动缩回 |
| **全屏自动隐身** | 全屏看视频 / PPT 演示 / 全屏游戏 | 零权限检测全屏窗口并自动隐身，退出全屏立即恢复（右上角沙漏菜单栏图标也可一键「临时隐身」） |
| **全型号刘海像素级适配** | 14"/16" MacBook Pro、13"/15" MacBook Air、任意缩放分辨率与外接屏 | 实时查询 `NSScreen.safeAreaInsets` 与 `auxiliaryTopLeftArea / auxiliaryTopRightArea`，动态自适应刘海宽度、高度、圆环尺寸并对齐 Retina 物理像素，绝不压住下方窗口边框；无刘海屏自动居中成单条胶囊 |

---

## 📦 安装与使用

### 方式一：图形界面安装与 v1.1.0 手动升级

1. 从 [**Releases 页面**](https://github.com/SkyyyyLiu/token-master/releases/latest) 下载最新的 arm64 压缩包（[v1.2.0 下载](https://github.com/SkyyyyLiu/token-master/releases/download/v1.2.0/Token-Master-v1.2.0-arm64.zip)；适用于 Apple Silicon Mac、macOS 14.0+）。
2. 双击解压。若旧版正在运行，先从 Token Master 菜单退出，再将 **Token Master.app** 拖入 **应用程序（Applications）** 并确认替换。不要删除现有偏好设置或钥匙串数据。
3. 双击打开。当前发行包已作 ad-hoc 代码签名，并由 Sparkle 的 Ed25519 更新签名保护，但**尚未使用 Apple Developer ID 签名或经过 Apple 公证**。macOS 可能显示安全验证提示。先核实下载来源和 Release 公布的 SHA-256；只有在信任来源时才使用系统设置提供的「仍要打开」选项。如果系统报告文件损坏或无法验证，不要移除隔离标记或关闭系统保护；重新从官方 Release 下载并核对校验值。
4. 首次运行默认展示 Antigravity、Codex、DeepSeek、Claude 及笔记本系统电量（WorkBuddy 默认隐藏）；点 ⚙️ 自由调整，现有设置会尽量保留。由于 ad-hoc 重签名，系统可能重新询问钥匙串访问权限。

### v1.2.0 起：内置更新

**v1.1.0 尚未内置更新器，所以需要最后一次手动下载安装 v1.2.0。** 此后默认启动时检查更新（距离上次成功检查约一小时或从未检查时），并约每小时后台检查。发现真正的较新正式版本时，刘海/侧边胶囊出现小蓝色 ↑，详情面板显示版本；进入设置 → 软件更新，也可点击「检查更新」或关闭自动检查。

更新由 [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle) 完成：对 GitHub 更新清单和下载归档验证 Ed25519 签名，用户明确点击并确认才会安装、重启。不会因源码提交而提示更新，也不会在后台擅自安装。失联或签名无效时，原 App 保留。自动更新不等于 Apple 公证；首次安装或升级仍有可能遇到系统安全确认。

更新检查只访问 [GitHub HTTPS 更新清单](https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml)，用户确认后才访问对应 GitHub Releases 下载地址；不会向更新源上传 AI 额度、对话、账户或 API Key，也不启用 Sparkle 系统配置分析。

### 方式二：从源码本地编译打包（开发者）

环境要求：macOS 14.0+、可编译 Swift 5.9 Package manifest 的 Xcode / Command Line Tools；SwiftPM 首次解析时需联网获取固定版本 Sparkle 2.11.1，Python 3 用于打包。更新维护与验证流程见 [updates/README.md](updates/README.md)。

```bash
git clone https://github.com/SkyyyyLiu/token-master.git
cd token-master
./scripts/build_app.sh
# 生成 dist/Token Master.app；退出旧版后可用 Finder 拖入「应用程序」替换。
```

---

## 🔌 数据源接入与隐私承诺

Token Master 坚持 **100% 本地优先、只读安全、零隐私上传** 原则：

| 工具 | 接入方式 | 首次配置说明（是否需要命令行） |
| :--- | :--- | :--- |
| **Codex** | 纯本地只读解析 `~/.codex/sessions/*.jsonl`（手动刷新可走官方只读 `codex app-server`） | **免命令行 · 开箱即用**：只要本机用过 Codex App / CLI，打开自动显示 |
| **DeepSeek** | 调用官方公开接口 `GET https://api.deepseek.com/user/balance` | **免命令行 · 界面粘贴**：点击 DeepSeek 蓝鲸环粘贴 API Key 即可；**Key 加密存于 macOS 钥匙串，严格「只写不可读/不可拷贝」**；24h 消耗在本地自动累计 |
| **WorkBuddy** | 只读查询本地 `~/.workbuddy/workbuddy.db`（`session_usage`） | **免命令行 · 界面设置**：默认隐藏，在设置中勾选开启并填入当前剩余积分锚点即可 |
| **Antigravity** | 调用官方 CLI `agy usage --json` | 若尚未安装 `agy`，按 `⌘+Space` 打开「终端」粘贴官方一键安装命令：`curl -fsSL https://antigravity.google/cli/install.sh \| bash` 即可自动复用登录态 |
| **Claude** | 读取 Claude Code 官方 `statusLine` JSON 钩子输出 | 点开 Claude 详情卡一键复制桥接脚本，在 `~/.claude/settings.json` 中配置 `statusLine` 即可全自动同步 |
| **系统电量** | 原生只读 `IOKit`（`IOPSCopyPowerSourcesInfo` + `AppleSmartBattery`）事件监听 | **免命令行 · 开箱即用**：MacBook 自动开启并默认排在最右，插拔电源毫秒级响应；无内置电池的台式机自动隐藏 |

> **⚠️ 关于 WorkBuddy 积分显示的说明（免责声明）**
> WorkBuddy 采用积分制，目前官方未开放可用于实时查询账户总余额的公开 API 或 CLI 接口，且客户端不会在本地落盘账户总剩余积分。因此本工具对 WorkBuddy 的实现方式为「用户手动填入初始剩余积分锚点 + 读取本地数据库会话消耗进行扣减估算」——当套餐每月刷新、领取平台奖励积分、充值加购、或在其它设备/网页端消耗积分时，本地估算值会产生偏差。**Token Master 中的 WorkBuddy 积分仅作日常消耗趋势参考，不能准确、完整地反映账户实际剩余积分；准确余额请以 WorkBuddy 客户端「设置 → 套餐与积分」或官网账单为准。**

> **安全说明**：本应用不会将任何 API Key、对话内容或账户信息上传至第三方服务器；打包产物中不含任何用户配置或凭证。

---

## 🗂️ 项目结构

```text
├── Package.swift / Package.resolved          # SwiftPM 配置与固定 Sparkle 版本
├── Resources/                                # 原生打包资源（AppIcon.icns、官方品牌徽标）
├── scripts/
│   ├── build_app.sh                          # 一键编译 Release 并组装 Token Master.app
│   ├── package_app.py                        # 打包 App 与 Sparkle，校验签名
│   ├── prepare_appcast.py                    # 生成并验证签名更新清单
│   └── make_icns_from_art.swift              # 无边框 macOS Squircle 图标裁切工具
├── VERSION / BUILD_NUMBER                    # 正式版本与递增构建号
├── updates/                                 # 公钥、发布说明及正式签名更新清单
├── docs/
│   ├── DESIGN.md                             # 详细设计思路、动效参数与交互状态机文档
│   └── images/                               # 图标与脱敏操作界面展示图
└── Sources/NotchAIQuota/
    ├── App/                                  # 应用入口、菜单栏沙漏控制器、UserDefaults 设置
    ├── Models/                               # 统一额度快照与多屏停靠数据模型
    ├── Services/                             # 五大工具数据适配器、Keychain 封装、24h 消耗追踪
    ├── Windowing/                            # 无焦点悬浮 NSPanel、刘海像素对齐、拖拽磁吸与全屏隐身
    └── Views/                                # 液态磨砂玻璃、45°流光环、收起胶囊与精简详情面板
```

---

## 📄 版权与作者

© 2026 **胡子盖** · 本项目基于 [MIT License](LICENSE) 开源。各 AI 品牌名称及原生图标归各自版权方所有。Sparkle 及其第三方许可声明见 [Sparkle LICENSE](https://github.com/sparkle-project/Sparkle/blob/2.11.1/LICENSE)，并随应用打包。

- YouTube：[youtube.com/@胡子盖](https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96)
- bilibili：[space.bilibili.com/218610189](https://space.bilibili.com/218610189)
- Email：[horffsky@gmail.com](mailto:horffsky@gmail.com)
