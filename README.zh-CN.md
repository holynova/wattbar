[English](./README.md) · [在线模拟与下载页](https://tools.xiaosang.cc/wattbar/) · [最新版本下载](https://github.com/holynova/wattbar/releases/latest)

<p align="center">
  <img src="./assets/readme/hero.svg" width="100%" alt="WattBar 极简原生 macOS 菜单栏线缆检测与实时充电功率显示工具">
</p>

# WattBar

一个极小、零第三方依赖的原生 macOS 菜单栏工具。使用纯 Swift + AppKit + IOKit 编写：静默监听内建接口的线缆插入，电脑充电时立刻在菜单栏显示实时功率，并在屏幕右上角滑入轻提示。

- **在线模拟与下载页**：https://tools.xiaosang.cc/wattbar/
- **代码仓库**：https://github.com/holynova/wattbar
- **当前版本**：`v1.1.0`（支持 macOS 13+，Apple Silicon 与 Intel 通用）

## 效果预览

<p align="center">
  <img src="./assets/screenshot.png" width="100%" alt="WattBar 在线交互模拟与下载页面截图">
</p>

<details>
<summary>查看原生 macOS AppKit 菜单栏多状态与下拉菜单预览</summary>
<p align="center">
  <img src="./assets/menubar-preview.png" width="100%" alt="WattBar 原生 macOS 菜单栏状态与下拉菜单预览">
</p>
</details>

## 核心特性

- **事件驱动、零待机轮询**：通过 IOKit 订阅内建 `IOPort`（USB-C / MagSafe / HDMI）与 `AppleSmartBattery` / `IOPSNotification`，未充电时零轮询，充电时按 2 秒平滑刷新。
- **状态栏极简呈现**：未充电时仅显示线缆图标；充电时切换为闪电图标并紧邻显示等宽实时瓦数（如 `63.4W`）。
- **屏幕右侧 PD 防抖轻提示**：插入充电线后等待约 1.4 秒让 USB-C PD 协议稳定，在屏幕右上角平滑滑入轻提示浮窗（可在菜单关闭）。
- **多语言、应用图标与 About 窗口**：内置简体中文 / English / 跟随系统切换、定制 macOS 应用图标（`AppIcon.icns`），以及指向 GitHub 的原生「关于 WattBar」窗口。
- **三种功率口径**：下拉菜单同时展示整机实时输入（`SystemPowerIn`，默认显示在状态栏）、电池净充入（`BatteryPower` / `V×A`）与适配器 PD 协商上限（`AdapterDetails.Watts`），可自由切换。
- **开机自启与台式机预览**：支持 `SMAppService` 开机自启，内置「模拟线缆插入充电（预览）」，方便在无电池的 Mac mini / Mac Studio 上直接体验。

## 下载或源码编译

前往 [Releases](https://github.com/holynova/wattbar/releases/latest) 下载 `WattBar-1.1.0-macos-universal.zip`，解压后将 `WattBar.app` 拖入 `/Applications` 即可使用。

也可以用系统自带 Swift 编译器本地一键打包：

```bash
git clone https://github.com/holynova/wattbar.git
cd wattbar && ./build.sh
open build/WattBar.app
```

## 硬件说明

- 另一端完全悬空的“空线”没有电信号，macOS 无法感知；线缆接入电源、扩展坞、显示器或外设时即会触发检测事件。

## 扫码访问

<p align="left">
  <img src="./assets/qr.png" width="140" alt="https://tools.xiaosang.cc/wattbar/ 访问二维码">
</p>
