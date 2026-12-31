<div align="center">
  <img src="docs/images/app-icon.png" width="128" height="128" alt="Token Master App Icon" />
  <h1>Token Master</h1>
  <p><strong>Native macOS Liquid Glass Floating AI Quota &amp; System Battery Dashboard</strong></p>
  <p>
    Pixel-Aligned MacBook Notch · Apple Watch Concentric &amp; Side-by-Side Dual Rings · Auto-Detect Installed Tools · 100% Local Privacy
  </p>
  <p>
    <a href="README.md">简体中文</a> · <strong>English</strong>
  </p>
  <p>
    <img src="https://img.shields.io/badge/Version-v1.3.4-0071E3?style=flat-square" alt="Version 1.3.4" />
    <img src="https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Apple%20Silicon-arm64-0071E3?style=flat-square" alt="Apple Silicon" />
    <img src="https://img.shields.io/badge/License-MIT-34C759?style=flat-square" alt="MIT License" />
  </p>
</div>

---

## ✨ On Your Mac Desktop & Highlights

<p align="center">
  <img src="docs/images/v130-desktop-scene.jpg" alt="Token Master on macOS Desktop" width="100%" />
</p>

<p align="center">
  <img src="docs/images/v130-showcase-ui.jpg" alt="Token Master v1.3.0 Dual-Ring & Liquid Glass Showcase" width="100%" />
</p>

- **Smart Dual-Window Rings (5h + Weekly)**
  - **≤ 2 visible channels**: Automatically expands into paired same-brand-color rings (`5h` first, `Weekly` second, never split across the notch).
  - **> 2 visible channels**: Automatically switches to **Apple Watch concentric rings** (outer `5h` in brand color + inner `Weekly` in ice-platinum silver). Text softly peeks `Weekly` for 8 seconds every 2 minutes, and **hovering any dual ring shows Weekly immediately**. Switch between **Side-by-Side** and **Concentric Mode** anytime in Settings.
- **Zero-Friction Auto-Detection**: On first launch, Token Master locally detects installed tools (Antigravity, Codex, Claude, WorkBuddy) and MacBook internal battery—showing only what you actually use.
- **Universal Notch Pixel Alignment & Magnetic Docking**: Adapts dynamically to any 13"/14"/15"/16" MacBook notch or external monitor. Drag the capsule to snap to top, left, or right edges (side edges auto-tuck into a curved ear tab); long-press a ring to reorder; auto-hides in native fullscreen apps.
- **Native System Battery Ring**: Real-time `IOKit` watts (W), battery health, cycle count, and charge/remaining ETA—auto-enabled on MacBooks, hidden on desktops.
- **Expressive Micro-Animations**: Progressive-frequency red breathing below 10%, ring-refill celebration on window reset / 100% charge, and a calm animated glass hourglass menu bar icon.

<p align="center">
  <img src="docs/images/hourglass-matrix.gif" width="180" alt="Token Master Hourglass Animation" />
</p>

---

## 📦 Installation & Signed Updates

### Option 1: Direct Download (Recommended)

1. Download [`Token-Master-v1.3.4-arm64.zip`](https://github.com/SkyyyyLiu/token-master/releases/download/v1.3.4/Token-Master-v1.3.4-arm64.zip) from the [**Releases page**](https://github.com/SkyyyyLiu/token-master/releases/latest) (Apple Silicon, macOS 14.0+).
2. Unzip and drag **Token Master.app** into **Applications**.
3. **macOS Gatekeeper Note**: Releases are ad-hoc signed and protected by Sparkle Ed25519 update signatures, but not yet Apple Developer ID notarized. After verifying the release SHA-256, use **System Settings → Privacy & Security → Open Anyway** if prompted.
4. **Built-in Signed Updates**: Powered by [Sparkle 2.11.1](https://github.com/sparkle-project/Sparkle) with hourly silent checks. A subtle blue `↑` badge appears when a new signed release is available; installation always requires explicit user confirmation.

### Option 2: Build from Source (Developers)

```bash
git clone https://github.com/SkyyyyLiu/token-master.git
cd token-master
./scripts/build_app.sh
```

---

## 🔌 Supported Providers & Privacy

**100% local-first, read-only, zero telemetry** — API keys, conversations, and account credentials are never uploaded to third-party servers.

| Provider | Data Source | First-Time Setup |
| :--- | :--- | :--- |
| **Antigravity** | Official `agy usage --json` (top bar tracks Gemini; detail card groups Gemini & Claude/GPT) | Auto-syncs if `agy` is installed; otherwise run `curl -fsSL https://antigravity.google/cli/install.sh \| bash` |
| **Codex** | Local read-only `~/.codex/sessions/*.jsonl` + official read-only `codex app-server` | Plug & play if Codex App / CLI has been used locally |
| **Claude** | Official Claude Code `statusLine` JSON hook | Open Claude detail card to one-click copy the bridge script into `~/.claude/settings.json` |
| **DeepSeek** | Official `GET https://api.deepseek.com/user/balance` + local 24h spend chart | Enable in Settings and paste your API key (encrypted write-only in macOS Keychain) |
| **WorkBuddy** | Local read-only `~/.workbuddy/workbuddy.db` | Enable in Settings and enter your starting credit anchor |
| **System Battery** | Native read-only `IOKit` (`AppleSmartBattery`) event observer | Plug & play on MacBooks with instant plug/unplug response |

> **⚠️ WorkBuddy Credit Disclaimer**
> WorkBuddy uses a credit system with no public balance API and does not store total remaining account credits locally. Token Master estimates remaining credits by subtracting local session usage from a manual starting anchor. **Displayed credits are for daily trend reference only and do not accurately reflect real account balances.** Always check WorkBuddy's official client or billing portal for exact figures.

---

## 📝 Recent Releases

- **v1.3.4** *(2026-12-31)*: Added critical low-quota (`< 5%`) fast refresh — automatically polls only the affected token provider every 15s while in the `1%–4%` danger zone (and steps back down once at `0%` or `≥ 5%`) so exhaustion is reflected almost immediately.
- **v1.3.3** *(2026-12-25)*: Hardened fullscreen auto-hide against false positives from background dimming/filter/notch utilities and auto-hidden menu bars on MacBook built-in displays.
- **v1.3.2** *(2026-12-25)*: Fixed MacBook notched-screen native & web video fullscreen (YouTube, Bilibili, QuickTime) by dynamically removing `.fullScreenAuxiliary` so macOS natively hides the capsule in every fullscreen Space, while keeping PPT & borderless fullscreen detection.
- **v1.3.1** *(2026-12-25)*: Upgraded fullscreen auto-hide detection for Keynote/PowerPoint presentations and borderless forced fullscreen without false-hiding maximized regular windows.
- **v1.3.0** *(2026-12-25)*: Added an Apple Watch-inspired concentric ring design (outer 5h brand color + inner ice-platinum silver weekly ring, 2-min / 8-sec soft peek + instant hover) and ≤ 2-provider paired same-brand-color rings; added **Side-by-Side / Concentric Mode** toggle; Antigravity top bar focuses on Gemini; first-launch local auto-detection of installed tools.
- **v1.2.1** *(2026-12-25)*: Fixed Antigravity per-group 5h vs. weekly selection and disabled/expired bucket filtering; grouped Antigravity detail view into Gemini and Claude/GPT cards; hardened background `agy` polling with auto-update disabled.
- **v1.2.0** *(2026-12-24)*: Added built-in Sparkle 2.11.1 Ed25519 signed updates (hourly silent checks + blue `↑` badge); improved Codex shortest-window priority & exhaustion blocking; adaptive blue highlights in Settings.
- **v1.1.0** *(2026-12-23)*: Added native macOS System Battery ring (live watts, health, cycles); pixel-aligned universal MacBook notch adaptation; animated 18pt glass hourglass menu bar icon; always-dark notch glass with system-adaptive popover.

---

## 📄 License & Author

© 2026 **胡子盖** · Open-sourced under the [MIT License](LICENSE) (includes [Sparkle](https://github.com/sparkle-project/Sparkle/blob/2.11.1/LICENSE) notices). See [docs/DESIGN.md](docs/DESIGN.md) for architecture details and [updates/README.md](updates/README.md) for the signed release workflow.

- YouTube: [youtube.com/@胡子盖](https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96) · bilibili: [space.bilibili.com/218610189](https://space.bilibili.com/218610189) · Email: [horffsky@gmail.com](mailto:horffsky@gmail.com)
