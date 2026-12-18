<p align="center"><b>简体中文</b>　·　<a href="README.en.md">English</a>　·　<a href="docs/INSTALL.md">安装图解</a></p>

![轻览 LightGauge，桌面仪表与菜单栏网速。封面为示例读数。](docs/cover.png)

**Apple M 系列 · macOS 14 及以上**　两款工具可独立安装。首次打开自动选择中文或英文，可随时切换。

| [下载轻览仪表 ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg) | [下载轻览网速 ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg) |
| :--- | :--- |
| <img src="docs/desktop.png" width="164" alt="桌面仪表实机截图"> | <img src="docs/flow.png" width="124" alt="菜单栏网速实机截图"> |
| 查看 CPU、GPU、内存压力和预计续航。右键点卡片自选读数。 | 上排上传，下排下载。点数字看完整单位，两个方向可分别关闭。 |

打开 DMG，拖到「应用程序」，再从那里打开。**本版未经 Apple 公证**，首次打开可能被拦截。[按图操作](docs/INSTALL.md) · [下载图解 PDF](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Quick-Start.pdf)

**按需更新**　默认接电时每 2 秒、用电池时每 4 秒、低电量模式下每 6 秒左右更新一次。屏幕休眠时两款均暂停。无遥测。

**实测占用**　在接电的 M5 Max（128 GB）上，仪表被完全遮住后暂停采样。平均 CPU 占用从单核的 0.23% 降到 0.02%。仪表可见时物理内存占用约 19–20 MiB，网速约 16–17 MiB。

**跑本地模型**　可显示 Ollama 或 LM Studio 已载入的模型。限速信号达到阈值会自动出现，「不显示」始终优先。[读懂限速占时](docs/INSTALL.md#读数)

<details>
<summary>实测数据与复测方法</summary>

| 进程 | 平均 CPU（单核） | 物理内存占用 | 每轮结束时的常驻内存（RSS） |
| --- | ---: | ---: | ---: |
| 仪表可见 | 0.226% | 18.55–19.81 MiB | 82.00–85.12 MiB |
| 仪表完全被遮住 | 0.021% | 18.47–18.95 MiB | 80.75–83.98 MiB |
| 菜单栏网速 | 0.428% | 16.30–16.80 MiB | 75.48–75.61 MiB |

1.1.1 · M5 Max · 128 GB · macOS 27.2.1。两款同时运行，接电，默认读数，模型查询关闭。交替测试仪表可见与完全被遮住两种状态，各 3 次，每次 60 秒。网速取仪表可见的同期数据。

内存每秒采样一次，表中列出范围。物理占用使用 macOS 的 `phys_footprint`，RSS 包含共享映射，两者不可相加。结果只代表这台 Mac 的短时负载，未测 8 GB、16 GB 机型或续航增益。[原始记录](docs/measurements.csv)

在源码目录运行以下命令。测网速时将 `LightGaugeDesk` 换为 `LightGaugeFlow`。测量程序仅手动运行。

```sh
mkdir -p build
clang -O2 Tools/Measure.c -o build/measure
build/measure "$(pgrep -x LightGaugeDesk)"
```

</details>

<details>
<summary>编译与校验</summary>

安装 Xcode 命令行工具。使用 macOS 26 或更新的 SDK 可编译系统玻璃效果。较早系统和其他 M 系列机型尚未逐一验证。

```sh
git clone --depth 1 --branch v1.1.1 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

成品在 `build/`。单独构建可用 `./build.sh desk` 或 `./build.sh flow`。仅在制作 DMG 时需要 Python 虚拟环境，安装 `Tools/packaging-requirements.txt` 中的依赖后运行 `./Tools/package.sh`。

验证下载文件时，在同一目录放入[两个安装包和 SHA256SUMS](https://github.com/chaotianmen/LightGauge/releases/tag/v1.1.1)，运行 `shasum -a 256 -c SHA256SUMS`。

</details>

[MIT](LICENSE) · © 2026 Zino。可免费修改、商用和分发。复制或分发软件的全部或实质部分时，请保留原版权和许可声明。
