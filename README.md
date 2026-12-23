[中文](./README.zh-CN.md) · [Interactive Demo & Download](https://tools.xiaosang.cc/wattbar/) · [Latest Release](https://github.com/holynova/wattbar/releases/latest)

<p align="center">
  <img src="./assets/readme/hero.svg" width="100%" alt="WattBar — Tiny native macOS menu bar cable detection and live charging wattage monitor">
</p>

# WattBar

A tiny, zero-dependency native macOS menu bar utility built in pure Swift + AppKit + IOKit. It listens for physical cable insertions on built-in ports, shows live charging wattage in the menu bar, and slides in a clean top-right HUD toast.

- **Interactive Simulator & Download Page**: https://tools.xiaosang.cc/wattbar/
- **Repository**: https://github.com/holynova/wattbar
- **Version**: `v1.1.0` (macOS 13+, Apple Silicon & Intel)

## Preview

<p align="center">
  <img src="./assets/screenshot.png" width="100%" alt="WattBar interactive web simulator and download page screenshot">
</p>

<details>
<summary>Native macOS AppKit menu bar & dropdown preview</summary>
<p align="center">
  <img src="./assets/menubar-preview.png" width="100%" alt="WattBar native macOS menu bar states and dropdown preview">
</p>
</details>

## Features

- **Event-driven cable detection**: Subscribes to built-in `IOPort` (USB-C / MagSafe / HDMI) and `AppleSmartBattery` / `IOPSNotification` via IOKit — 0% idle polling when unplugged.
- **Live menu bar wattage**: Shows a minimal cable icon when idle; switches to a lightning icon with tabular live wattage (e.g. `63.4W`) while charging.
- **Right-edge PD-debounced HUD toast**: Waits ~1.4s after insertion for USB-C PD negotiation to settle, then slides in a subtle pill toast at the top-right edge of the screen (toggleable).
- **Bilingual & About window**: Built-in Chinese / English / System Default switching, custom macOS App Icon (`AppIcon.icns`), and a native About window linking directly to GitHub.
- **Three power metrics**: Switch the menu bar readout between System Input (`SystemPowerIn`, default), Battery Net Charge (`BatteryPower` / `V×A`), and Negotiated Adapter Rating (`AdapterDetails.Watts`); all three appear in the dropdown.
- **Launch at login & desktop preview**: Uses `SMAppService.mainApp` and includes a built-in simulated charging preview for battery-less desktop Macs (Mac mini / Mac Studio).

## Install or Build

Download [WattBar-1.1.0-macos-universal.zip](https://github.com/holynova/wattbar/releases/latest), unzip, and move `WattBar.app` to `/Applications`.

Or build locally in 1 second (only Xcode Command Line Tools required):

```bash
git clone https://github.com/holynova/wattbar.git
cd wattbar && ./build.sh
open build/WattBar.app
```

## Hardware Notes

- macOS cannot detect a completely unterminated cable; attaching a charger, hub, display, or peripheral triggers `IOPort` / power events.

## Mobile Preview QR Code

<p align="left">
  <img src="./assets/qr.png" width="140" alt="QR code for https://tools.xiaosang.cc/wattbar/">
</p>
