<div align="center">
  <img src="docs/images/app-icon.png" width="144" height="144" alt="Token Master App Icon" />
  <h1>Token Master</h1>
  <p><strong>Native macOS Liquid Glass Floating AI Quota &amp; Balance Dashboard</strong></p>
  <p>
    Pixel-Aligned MacBook Notch Dual-Wings · Adaptive Multi-Notch Sizing · Magnetic Side Edge Tucking · 100% Local Privacy
  </p>
  <p>
    <a href="README.md">简体中文</a> · <strong>English</strong>
  </p>
  <p>
    <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0071E3?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20AppKit-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI + AppKit" />
    <img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## ✨ Why Token Master?

When juggling **Antigravity, Codex, Claude, DeepSeek API, and WorkBuddy** every day, switching windows just to check remaining quotas and 5-hour / weekly reset timers constantly breaks flow.

**Token Master** is a lightweight, 100% native SwiftUI + AppKit floating overlay for macOS. It reads live hardware notch and menu bar geometry from `NSScreen` so its frosted-glass dual wings sit pixel-aligned beside any MacBook notch without overlapping windows below—and starting in **v1.1.0**, includes a native **macOS System Battery Ring** (auto-enabled on the far right on MacBooks, auto-hidden on desktop Macs) so you can even retire the stock menu bar battery icon.

<p align="center">
  <img src="docs/images/hourglass-matrix.gif" width="240" alt="Token Master Matrix Binary Hourglass Animation" />
</p>
<p align="center">
  <sub>Matrix Binary Code Hourglass Motion · <a href="docs/hourglass-animation.html">Interactive HTML Source</a></sub>
</p>

---

## 📸 Interface Showcase

### Expanded Overview · Per-Tool Detail Card · DeepSeek 24h Spend Trend
<p align="center">
  <img src="docs/images/ui-overview-and-detail.jpg" alt="Token Master Popover Overview, Codex Alert, and DeepSeek 24h Spend" width="100%" />
</p>

### Physical Notch Dual-Wings · Side Curved Ear Tab · Liquid Glass Settings
<p align="center">
  <img src="docs/images/ui-dock-and-settings.jpg" alt="Token Master Notch Dual-Wing, Side Ear Tab, and Settings" width="100%" />
</p>

---

## 🎨 Design Philosophy & Visual Craft

For deeper visual and engineering rationale, see [docs/DESIGN.md](docs/DESIGN.md). Key principles:

1. **Native macOS Liquid Glass Aesthetics**
   - Built on AppKit `NSVisualEffectView` (`.popover` + `CALayer` continuous squircle masking) that seamlessly follows macOS Light and Dark appearance;
   - Interactive tab switchers and buttons feature specular top highlights and spring-driven `matchedGeometryEffect` glass pills.
2. **Restrained Clarity: Single Ring for Quota + Crisp Text for Reset Time**
   - Rings focus purely on remaining quota/balance (no noisy nested rings), paired with monospaced countdown timers.
   - **Five distinct native brand palettes with 45° seamless silk gradients**:
     | Tool | Native Icon Source | Ring Color Palette | Display Mode |
     | :--- | :--- | :--- | :--- |
     | **Antigravity** | Local `Antigravity.app` four-color `A` | Google 4-color aurora spectrum | 5h / 7-day remaining % + reset countdown |
     | **Codex** | Local `Codex` light/dark violet cloud `>_` | Iridescent violet → electric cobalt | 5h / 7-day remaining % + reset countdown |
     | **DeepSeek** | Official blue whale emblem | Ice cyan → deep sapphire | Pure currency balance (CNY/USD) + 24h spend sparkline |
     | **Claude** | Local `Claude.app` or official sunburst | Warm apricot → terracotta orange | 5h / 7-day remaining % + reset countdown |
     | **WorkBuddy** | Local `WorkBuddy.app` emerald cat | Fresh mint → emerald green | Remaining credits + local session deduction (hidden by default) |
     | **System Battery** *(v1.1.0)* | Native IOKit telemetry (charging bolt `⚡` / AC plug `🔌`) | Apple green (amber in LPM / ≤20%, red pulse ≤10%) | Battery % + remaining/charge ETA + live watts (W), health & cycles |
3. **Expressive Micro-Animations**
   - **Sweep-from-Zero Reveal**: Every time you open or switch a detail card, rings and progress bars smoothly charge from `0` to the live remaining value;
   - **Progressive-Frequency Red Breathing Alert**: When percentage tools drop below `< 10%`, DeepSeek `< 10`, or WorkBuddy `< 100 credits`, a red breathing pulse activates—gentle right below the threshold (`2.6s`/cycle) and progressively faster toward `0` (capped at `0.9s`/cycle);
   - **Window-Reset Refill Celebration**: When a 5h or 7-day quota window resets, the ring sweeps smoothly from its pre-reset level back to full with a themed halo ripple (and briefly peeks out for `3.2s` if tucked on a side edge).
4. **App Icon Metaphor**
   - A borderless midnight blown-glass hourglass whose iridescent aurora sand half-buries five miniature AI emblems (Gemini, ChatGPT, DeepSeek, WorkBuddy, Claude)—symbolizing mastery over every token and reset cycle.

---

## 🧭 Gestures & Multi-Screen / Multi-Notch Adaptation

| Feature / Gesture | How to Trigger | Behavior |
| :--- | :--- | :--- |
| **Inspect Tool Details** | Click any ring | Opens a compact `328pt` detail card for that tool, with one-click switching back to Overview |
| **Reorder Rings** | **Long-press a ring for ~`0.42s`** (subtle haptic lift), then drag | Reorders tools live and persists your preferred sequence |
| **Snap to Another Edge / Display** | **Drag the capsule directly** to the top notch, left edge, or right edge | Magnetically snaps and adapts layout; works across multiple displays |
| **Auto-Hide Side Ear Tab** | Dock on left or right screen edge | Tucks into a sleek `15pt` curved frosted ear tab; glides open into large rings on hover and tucks back on exit |
| **Zero-Permission Fullscreen Auto-Hide** | Fullscreen video, Keynote/PPT, or games | Automatically hides in native fullscreen Spaces and restores on exit (manual temporary hide also available from the menu bar hourglass icon) |
| **Universal Notch Pixel Alignment** | 14"/16" MacBook Pro, 13"/15" MacBook Air, any HiDPI scaling, or external monitors | Reads live `NSScreen.safeAreaInsets` and `auxiliaryTopLeftArea / auxiliaryTopRightArea` to adapt capsule width, height, ring size, and Retina pixel snapping—never overhanging browser borders below; automatically centers as a single capsule on non-notched displays |

---

## 📦 Installation & Setup

### Option 1: GUI Install (Recommended — Zero Terminal Commands Needed)

Not familiar with the command line? You can install and open Token Master completely via mouse clicks:

1. Download the latest `Token-Master-v1.1.0-arm64.zip` from the [**Releases page**](https://github.com/SkyyyyLiu/token-master/releases/latest) (Apple Silicon M1/M2/M3/M4 Macs, macOS 14.0+);
2. **Double-click** the `.zip` file in Finder to unzip it, then drag **`Token Master.app`** into your **Applications** folder;
3. Double-click `Token Master` to launch:
   - Because this personal open-source app is not Apple-notarized, macOS will show a security prompt on first launch ("Apple could not verify..."). Click **Done** or **Cancel**;
   - Open **System Settings → Privacy & Security**, scroll down to the **Security** section near the bottom, and click **Open Anyway** next to `"Token Master"` (confirm with Touch ID or password). It will launch normally from then on!
4. On first launch, **Antigravity, Codex, DeepSeek, Claude**, and **System Battery** (auto-enabled on the far right on MacBooks, auto-hidden on desktop Macs; WorkBuddy hidden by default) are displayed. Click ⚙️ to customize items, docking, or **Launch at Login**.

> **Optional Terminal Fallback (Only if macOS says `"Token Master" is damaged and can't be opened`)**
> On some macOS versions, downloaded unnotarized archives carry a quarantine flag that triggers a false "damaged" alert. Press `⌘ Command + Space`, type **Terminal**, press Return, and run this single line:
> ```bash
> xattr -cr "/Applications/Token Master.app"
> ```

### Option 2: Build Locally from Source (Developers)
Requirements: **macOS 14.0+**, **Xcode 15+ / Swift 5.9+** (zero third-party Swift Package dependencies; builds offline in ~6 seconds).

```bash
git clone https://github.com/SkyyyyLiu/token-master.git
cd token-master

# Build Release binary and assemble dist/Token Master.app
./scripts/build_app.sh

# Install to Applications and launch
cp -R "dist/Token Master.app" "/Applications/Token Master.app"
open "/Applications/Token Master.app"
```

---

## 🔌 Data Sources & Privacy Commitment

Token Master is strictly **100% local-first, read-only, and zero-telemetry**:

| Tool | Integration Method | First-Time Setup (GUI vs. CLI) |
| :--- | :--- | :--- |
| **Codex** | Local read-only parser for `~/.codex/sessions/*.jsonl` (manual refresh uses official read-only `codex app-server`) | **No CLI needed · Plug & Play**: Works automatically if you use Codex App or CLI |
| **DeepSeek** | Official public endpoint `GET https://api.deepseek.com/user/balance` | **No CLI needed · Paste in UI**: Click the DeepSeek whale ring and paste your API key; **stored encrypted in macOS Keychain (strictly write-only, never displayed or copyable)**; 24h spend is tracked locally |
| **WorkBuddy** | Read-only query on local `~/.workbuddy/workbuddy.db` (`session_usage`) | **No CLI needed · UI Setting**: Hidden by default; enable in Settings and enter your starting credit anchor |
| **Antigravity** | Official CLI `agy usage --json` | If `agy` is not yet installed, open **Terminal** (`⌘+Space` → `Terminal`) and run: `curl -fsSL https://antigravity.google/cli/install.sh \| bash` to reuse your existing login |
| **Claude** | Official Claude Code `statusLine` JSON hook | Open the Claude detail card to one-click copy the bridge script and add `statusLine` to `~/.claude/settings.json` |
| **System Battery** | Native read-only `IOKit` (`IOPSCopyPowerSourcesInfo` + `AppleSmartBattery`) event observer | **No CLI needed · Plug & Play**: Auto-enabled at the far right on MacBooks with instant plug/unplug updates; auto-hidden on desktop Macs |

> **⚠️ Disclaimer Regarding WorkBuddy Credit Display**
> WorkBuddy uses a credit-based billing model and currently provides no public API or CLI to query live total account credits, nor does its desktop client persist total account balance locally. Token Master therefore estimates WorkBuddy credits by subtracting local database session usage from a user-entered initial credit anchor. Whenever monthly plans refresh, bonus credits are claimed, top-ups are purchased, or credits are spent on other devices/web, the local estimate will drift. **WorkBuddy credits shown in Token Master are for daily consumption trend reference only and do not accurately or completely reflect your real remaining account credits. Always refer to WorkBuddy's official client (`Settings → Plan & Credits`) or billing portal for exact balances.**

> **Security Note**: Token Master never uploads API keys, conversation logs, or account data to any third-party server, and release bundles contain zero user configuration or credentials.

---

## 🗂️ Project Structure

```text
├── Package.swift                             # Swift Package manifest (zero third-party dependencies)
├── Resources/                                # Native bundled assets (AppIcon.icns, official emblems)
├── scripts/
│   ├── build_app.sh                          # One-step Release build & Token Master.app bundler
│   └── make_icns_from_art.swift              # Borderless macOS Squircle icon cropper
├── docs/
│   ├── DESIGN.md                             # Detailed design rationale, motion curves & state machines
│   └── images/                               # App icon & sanitized UI showcase images
└── Sources/NotchAIQuota/
    ├── App/                                  # App entry, menu bar hourglass controller, UserDefaults settings
    ├── Models/                               # Unified quota snapshots & multi-screen docking models
    ├── Services/                             # 5 provider adapters, Keychain helper, 24h spend tracker
    ├── Windowing/                            # Non-activating NSPanel, pixel-aligned notch math & fullscreen auto-hide
    └── Views/                                # Liquid glass, 45° silk rings, collapsed capsule & compact detail cards
```

---

## 📄 Copyright & Author

© 2026 **胡子盖** · Open-sourced under the [MIT License](LICENSE). All AI product names and native icons belong to their respective owners.

- YouTube: [youtube.com/@胡子盖](https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96)
- bilibili: [space.bilibili.com/218610189](https://space.bilibili.com/218610189)
- Email: [horffsky@gmail.com](mailto:horffsky@gmail.com)
