<p align="center"><b>简体中文</b>　·　<a href="README.en.md">English</a>　·　<a href="docs/INSTALL.md">使用说明</a></p>

![轻览 LightGauge，桌面仪表与菜单栏网速。封面为示例读数。](docs/cover.png)

**Apple M 系列 · macOS 14 及以上**　两款工具可独立安装。首次打开自动选择中文或英文，可随时切换。

| [下载轻览仪表 ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg) | [下载轻览网速 ↓](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg) |
| :--- | :--- |
| <img src="docs/desktop.png" width="164" alt="桌面仪表实机截图"> | <img src="docs/flow.png" width="124" alt="菜单栏网速实机截图"> |
| 查看 CPU、GPU、内存压力和预计续航。右键点卡片自选读数。 | 上排上传，下排下载。点数字看完整单位，两个方向可分别关闭。 |

打开 DMG，把应用拖到「应用程序」。安装包采用临时签名，尚未经过 Apple 公证，首次打开可能被拦截。[安装与安全提示](docs/INSTALL.md)

**跑本地模型时**，可在「显示项目」里打开 Ollama 或 LM Studio 的模型名。限速信号达到阈值会自动出现，选择「不显示」后始终隐藏。[读懂限速占时](docs/INSTALL.md#读数)

**节能**　接电约每 2 秒更新，用电池约 4 秒，低电量模式约 6 秒。仪表被完全遮住时暂停采样，屏幕休眠时两款都暂停。无遥测。

<details>
<summary>编译与校验</summary>

需要 Xcode 命令行工具。使用 macOS 26 或更新的 SDK 可编译系统玻璃效果。已在 M5 Max 上实测，其他 M 系列机型和较早系统尚未逐一验证。

```sh
git clone --depth 1 --branch v1.1.0 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

成品在 `build/`。单独构建可用 `./build.sh desk` 或 `./build.sh flow`。在同一目录下载[两款安装包和 SHA256SUMS](https://github.com/chaotianmen/LightGauge/releases/tag/v1.1.0) 后，运行 `shasum -a 256 -c SHA256SUMS`。

</details>

[MIT](LICENSE) · © 2026 Zino。可免费修改、商用和分发。复制或分发软件的全部或实质部分时，请保留原版权和许可声明。
