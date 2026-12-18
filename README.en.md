<p align="center"><a href="README.md">简体中文</a>　·　<b>English</b>　·　<a href="docs/INSTALL.en.md">Installation guide</a></p>

![LightGauge Desk and Flow with sample readings](docs/cover-en.png)

**Apple M series · macOS 14 or later**　Install either app or both. Each follows your Mac’s language preferences and lets you switch between English and Simplified Chinese.

| [Download LightGauge Desk ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg) | [Download LightGauge Flow ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg) |
| :--- | :--- |
| <img src="docs/desktop-en.png" width="164" alt="Desk on a Mac desktop"> | <img src="docs/flow.png" width="124" alt="Menu bar upload and download rates"> |
| See CPU, GPU, memory pressure and battery time. Right-click to choose readings. | Upload on top, download below. Click for full units or hide either direction. |

Open the DMG, drag the app to Applications and launch it there. **These apps aren’t notarized by Apple.** macOS may block first launch. [Illustrated guide](docs/INSTALL.en.md) · [PDF](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Quick-Start.pdf)

**Adaptive updates**　About 2 seconds on power, 4 on battery and 6 in Low Power Mode. Both apps pause when the display sleeps. No telemetry.

**Measured on a 128 GB M5 Max**　On power, Desk paused sampling when fully covered. Average CPU use fell from 0.23% to 0.02% of one core. With Desk visible, memory footprint was about 19–20 MiB for Desk and 16–17 MiB for Flow.

**Running local models?** Show models loaded in Ollama or LM Studio. Throttling signals appear above a threshold. **Off** always hides them. [How to read trigger time](docs/INSTALL.en.md#readings)

<details>
<summary>Measurements and how to repeat them</summary>

| Process | Mean CPU, one core | Physical footprint | End-of-run resident memory (RSS) |
| --- | ---: | ---: | ---: |
| Desk visible | 0.226% | 18.55–19.81 MiB | 82.00–85.12 MiB |
| Desk fully covered | 0.021% | 18.47–18.95 MiB | 80.75–83.98 MiB |
| Flow in the menu bar | 0.428% | 16.30–16.80 MiB | 75.48–75.61 MiB |

1.1.1 · M5 Max · 128 GB · macOS 27.2.1. Both apps ran on AC power with default readings and model queries off. We alternated between visible and fully covered Desk for three 60-second runs per state. Flow results use the same intervals as visible Desk.

Memory ranges use one sample per second. macOS reports the physical footprint as `phys_footprint`. RSS includes shared mappings. The two figures overlap. This short test covers one Mac. It does not measure battery savings or performance on 8 GB or 16 GB Macs. [Run data](docs/measurements.csv)

Run the following from the source directory. For Flow, replace `LightGaugeDesk` with `LightGaugeFlow`. This tool runs only when invoked.

```sh
mkdir -p build
clang -O2 Tools/Measure.c -o build/measure
build/measure "$(pgrep -x LightGaugeDesk)"
```

</details>

<details>
<summary>Build and verify</summary>

Install Xcode Command Line Tools. Use the macOS 26 SDK or later for system glass. Earlier systems and other M-series Macs still need hardware testing.

```sh
git clone --depth 1 --branch v1.1.1 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

Find the apps in `build/`. Use `./build.sh desk` or `./build.sh flow` for a single app. Only DMG packaging needs Python. Activate a virtual environment, install the packages in `Tools/packaging-requirements.txt` and run `./Tools/package.sh` after building both apps.

To verify downloads, put [both DMGs and SHA256SUMS](https://github.com/chaotianmen/LightGauge/releases/tag/v1.1.1) in one folder and run `shasum -a 256 -c SHA256SUMS` there.

</details>

[MIT](LICENSE) · © 2026 Zino. Free to modify, distribute and sell. Keep the copyright and license notices in all copies or substantial portions.
