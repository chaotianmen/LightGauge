<p align="center"><a href="README.md">简体中文</a>　·　<b>English</b>　·　<a href="docs/INSTALL.en.md">Quick start</a></p>

![LightGauge Desk and Flow with sample readings](docs/cover-en.png)

**Apple M series · macOS 14 or later**　Install either app or both. Each follows your Mac’s language preferences and lets you switch between English and Simplified Chinese.

| [Download LightGauge Desk ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg) | [Download LightGauge Flow ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg) |
| :--- | :--- |
| <img src="docs/desktop-en.png" width="164" alt="Desk on a Mac desktop"> | <img src="docs/flow.png" width="124" alt="Menu bar upload and download rates"> |
| See CPU, GPU, memory pressure and battery time. Right-click to choose readings. | Upload on top, download below. Click for full units or hide either direction. |

Open the DMG and drag the app to Applications. The apps are ad hoc signed and have not been notarized by Apple. macOS may block the first launch. [Installation and safety](docs/INSTALL.en.md)

**Running local models?** Choose Ollama or LM Studio under **Show** to see loaded model names. Throttling signals appear automatically above a threshold. **Off** always hides them. [How to read trigger time](docs/INSTALL.en.md#readings)

**Power use**　Updates are about 2 seconds apart on power, 4 on battery and 6 in Low Power Mode. Desk pauses while completely covered. Both pause when the display sleeps. No telemetry.

<details>
<summary>Build and verify</summary>

Install Xcode Command Line Tools. Use the macOS 26 SDK or later to build with system glass. Tested on M5 Max. Other M-series Macs and older macOS versions still need hardware testing.

```sh
git clone --depth 1 --branch v1.1.0 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

Find the apps in `build/`. For a single app, run `./build.sh desk` or `./build.sh flow`. To verify downloads, put [both DMGs and SHA256SUMS](https://github.com/chaotianmen/LightGauge/releases/tag/v1.1.0) in one folder and run `shasum -a 256 -c SHA256SUMS` there.

</details>

[MIT](LICENSE) · © 2026 Zino. Free to modify, distribute and sell. Keep the copyright and license notices in all copies or substantial portions.
