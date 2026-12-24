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
     | **System Battery** *(v1.1.0)* | Native IOKit telemetry (charging bolt `⚡` / AC plug `🔌`) | Electric lime (amber in LPM / ≤20%, red pulse ≤10%, full-charge ripple) | Battery % + remaining/charge ETA + live watts (W), health & cycles |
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

### Option 1: GUI Installation and Manual Upgrade from v1.1.0

1. Download the latest arm64 archive from the [**Releases page**](https://github.com/SkyyyyLiu/token-master/releases/latest) ([v1.2.0 download](https://github.com/SkyyyyLiu/token-master/releases/download/v1.2.0/Token-Master-v1.2.0-arm64.zip); Apple Silicon Macs, macOS 14.0+).
2. Double-click to unzip. If the old app is running, quit it first, then drag **Token Master.app** into **Applications** and confirm replacement. Do not delete existing preferences or Keychain data.
3. Open the app. This release is ad-hoc macOS code-signed and protected by Sparkle Ed25519 update signatures, but **not signed with Apple Developer ID or notarized by Apple**. macOS may display a security prompt. Check the official download source and the SHA-256 published in the release. Only if you trust the source, use the system-provided **Open Anyway** option; if macOS reports damaged or unverifiable files, do not remove quarantine or disable system protections. Download again from the official release and check its hash.
4. On first launch, Antigravity, Codex, DeepSeek, Claude, and laptop System Battery are shown (WorkBuddy hidden by default). Click ⚙️ to customize. Existing settings are retained; ad-hoc re-signing may prompt for renewed Keychain access.

### Built-in Updates from v1.2.0

**v1.1.0 does not include an updater; download and install v1.2.0 manually one last time.** From then on, by default the app checks on launch if about an hour has passed since the last check (or there has been no check), and runs approximate hourly background checks. A small blue ↑ appears on the notch/side capsule when a genuinely newer stable release is found; the overview displays its version. Settings → Software Update lets you check manually or disable automatic checks.

[**Sparkle 2.11.1**](https://github.com/sparkle-project/Sparkle) verifies Ed25519 signatures for both the update feed and downloaded archive. Installation and restart require explicit user confirmation; source commits alone do not trigger updates. Failed network or signature checks preserve the existing app. Update signatures are not Apple notarization: macOS security confirmations may still occur.

Update checks access the [GitHub HTTPS appcast](https://raw.githubusercontent.com/SkyyyyLiu/token-master/main/updates/appcast.xml); downloads use the corresponding GitHub Release URL after user approval. AI quotas, conversations, account data, and API keys are not sent to the update host, and Sparkle system profiling is disabled.

### Option 2: Build Locally from Source (Developers)

Requirements: macOS 14.0+, Xcode / Command Line Tools compatible with the Swift 5.9 package manifest, and Python 3 for packaging. SwiftPM requires internet access on first resolution of pinned Sparkle 2.11.1. See [updates/README.md](updates/README.md) for the release and verification procedure.

```bash
git clone https://github.com/SkyyyyLiu/token-master.git
cd token-master
./scripts/build_app.sh
# Produces dist/Token Master.app; quit the old version and use Finder to replace it.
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
├── Package.swift / Package.resolved          # SwiftPM manifest and pinned Sparkle dependency
├── Resources/                                # Native bundled assets (AppIcon.icns, official emblems)
├── scripts/
│   ├── build_app.sh                          # One-step Release build & Token Master.app bundler
│   ├── package_app.py                        # Bundle the app and Sparkle; verify code signature
│   ├── prepare_appcast.py                    # Create and verify signed appcast
│   └── make_icns_from_art.swift              # Borderless macOS Squircle icon cropper
├── VERSION / BUILD_NUMBER                    # Release version and increasing build number
├── updates/                                 # Public key, release instructions, signed feed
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

© 2026 **胡子盖** · Open-sourced under the [MIT License](LICENSE). All AI product names and native icons belong to their respective owners. Sparkle's [license and third-party notices](https://github.com/sparkle-project/Sparkle/blob/2.11.1/LICENSE) are also bundled with the app.

- YouTube: [youtube.com/@胡子盖](https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96)
- bilibili: [space.bilibili.com/218610189](https://space.bilibili.com/218610189)
- Email: [horffsky@gmail.com](mailto:horffsky@gmail.com)
