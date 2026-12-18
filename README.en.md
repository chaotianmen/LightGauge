![LightGauge for macOS. The cover shows sample readings.](docs/cover.png)

<p align="center"><a href="README.md">简体中文</a>　·　<b>English</b>　·　<a href="https://github.com/chaotianmen/LightGauge/releases/latest">Latest release</a></p>

# LightGauge

Keep an eye on your Mac while a model runs or a file transfers. Install either app on its own or run both. Each has its own login setting and quit command. No account, telemetry or third-party runtime is required.

> **Before downloading** — macOS 14 or later is required. The interface is in Simplified Chinese. These builds are ad hoc signed and have not been notarized by Apple. macOS may block them. Read [Apple’s guide to opening apps safely](https://support.apple.com/en-us/102445) before proceeding.

| Desk · 轻览仪表 | Flow · 轻览网速 |
| :--- | :--- |
| <img src="docs/desktop.png" width="180" alt="Desktop gauge on a Mac"> | <img src="docs/flow.png" width="140" alt="Upload and download in the menu bar"> |
| Drag the panel to move it. Right-click for estimated memory headroom, pressure and swap. | Upload ↑ sits above download ↓. Click the numbers for units and settings. |
| **[Download Desk .dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg)** | **[Download Flow .dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg)** |

## First launch

Open the disk image, drag the app to Applications, then launch it from there. Only proceed if you trust the source. Neither app appears in the Dock. Leave **登录时打开** unchecked for manual launch, or select it and click **好** to open at login. Approve the login item in System Settings if prompted.

To relaunch, press ⌘ Space and paste the app’s Chinese name from the table. Opening a running app brings up its help window. Choose **恢复默认位置** to return Desk to the upper left. Choose **退出** in the app menu to quit. [See both welcome screens](docs/INSTALL.md).

## Reading the displays

- **Desk** shows system-wide CPU use and the first matching GPU driver’s utilization. On AC power, GPU readings average up to three samples. Drivers that omit this counter show a dash. Memory use is an estimate from wired, internal and compressor pages. For local models, watch memory pressure and swap alongside GPU use. On battery, Desk adds the system’s time estimate, such as `5h 20m`. A dash means the estimate is unavailable.
- **Flow** reads byte counters from active `en` interfaces followed by digits. It includes local traffic and skips separate tunnel counters. `8.4M` means about 8.4 MB/s in decimal units. It never runs a speed test or inspects packets.

## Power and compatibility

Both apps sample about every 2 seconds on AC, 4 on battery and 6 in Low Power Mode. Sampling pauses during display or system sleep. Desk also pauses when fully obscured. Flow redraws only when its displayed values change.

Desk is a native AppKit panel. Launch it directly. [WidgetKit schedules updates](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date) on a longer timescale. Desk uses system glass on macOS 26 and later, with a dark background on older versions.

Both executables include arm64 and x86_64. Hardware testing so far covers Apple silicon only. In one 30-second run on AC power with both apps running, physical memory footprint was 12.4–12.8 MiB for Desk and 10.5–11.3 MiB for Flow. Average CPU use was about 0.16% and 0.52% of a single core, respectively. These short samples do not measure battery life.

## Build from source

Install Xcode Command Line Tools. Use the macOS 26 SDK or later to compile the glass effect.

```sh
git clone --depth 1 --branch v1.0.0 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

Replace `all` with `desk` or `flow` for a single app. Move existing apps out of `build/` before rebuilding. After building both, run `./Tools/package.sh` once to create disk images and SHA-256 checksums in `build/distribution/`. For scripted downloads, pin a release and [verify the checksum](docs/INSTALL.md#校验下载).

## License

[MIT](LICENSE) · Copyright © 2026 Zino · [LightGauge](https://github.com/chaotianmen/LightGauge)

You may use, modify, distribute and sell the software royalty-free. Include the original copyright and permission notices in all copies or substantial portions, including modified versions. Shipping the original LICENSE file is sufficient. In-app credit is optional.
