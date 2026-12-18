![轻览 LightGauge · 桌面仪表与菜单栏网速，封面为示例读数](docs/cover.png)

<p align="center"><b>简体中文</b>　·　<a href="README.en.md">English</a>　·　<a href="docs/INSTALL.md">安装图解</a>　·　<a href="https://github.com/chaotianmen/LightGauge/releases/latest">最新版本</a></p>

# 轻览 LightGauge

在桌面看 Mac 忙不忙，在菜单栏看文件传得快不快。两款小工具可以单独安装、单独退出，也可以一起用。无需账号，无遥测，无第三方运行库。

> **下载前请留意**　需要 macOS 14 或更高版本。当前安装包采用本地临时签名，尚未经过 Apple 公证，首次打开可能被系统拦截。请先阅读[安装与安全提示](docs/INSTALL.md)。

| 轻览仪表 · Desk | 轻览网速 · Flow |
| :--- | :--- |
| <img src="docs/desktop.png" width="180" alt="桌面仪表实机截图"> | <img src="docs/flow.png" width="140" alt="菜单栏上传和下载实机截图"> |
| 查看 CPU、GPU、内存压力和电池续航。按住卡片拖动，右键查看更多。 | 上排 ↑ 上传，下排 ↓ 下载。点数字查看完整单位和设置。 |
| **[下载轻览仪表 .dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg)** | **[下载轻览网速 .dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg)** |

双击下载的磁盘映像，把应用拖进「应用程序」，再从那里打开。两款工具都不占用程序坞。需要开机后自动运行，可在各自的菜单勾选「登录时打开」。误退出时按 ⌘ 空格，搜索对应的中文名即可重新打开。

## 如何看这些数字

- **跑本地模型时**，先看内存压力，再看 GPU。即使 GPU 很忙，只要内存压力正常，通常也不必单凭内存占用高就关闭程序。右键可查看估算余量和交换内存。所有读数反映整台 Mac，无法区分某个模型或进程。
- **接上电源时**，卡片给内存留出更多空间。拔掉电源后，底部显示系统估算的续航，例如 `5h 20m`。负载变化会影响估算，暂无数据时显示 `—`。
- **传输文件时**，`8.4M` 表示每秒约 8.4 MB。网速来自活跃的 `en*` 接口字节计数，包含局域网流量，不额外叠加 VPN 隧道。应用不主动发起测速，不读取数据包内容。

CPU 是采样间隔内全机的平均使用率。GPU 来自首个匹配的图形驱动，接电时最多取最近三次读数的均值。部分驱动没有提供利用率，此时显示 `—`。内存按不可换出的内存（wired）、内部页面和压缩存储占用估算，可能与「活动监视器」略有出入。

## 更新与能耗

| 接入电源 | 使用电池 | 低电量模式 | 屏幕或系统睡眠 |
| :---: | :---: | :---: | :---: |
| 约 2 秒 | 约 4 秒 | 约 6 秒 | 暂停 |

系统可合并计时器唤醒。仪表完全被遮挡时暂停采样，网速数字没变时跳过重绘。为支持秒级更新，仪表使用 AppKit 桌面窗口，直接启动即可，无需添加到小组件库。[WidgetKit 的刷新由系统调度](https://developer.apple.com/documentation/widgetkit/keeping-a-widget-up-to-date)。

在一台接电的 Apple 芯片 Mac 上，两个进程同时运行约 30 秒，仪表的物理内存占用为 12.4–12.8 MiB，网速为 10.5–11.3 MiB。该次平均 CPU 占用分别约为单核的 0.16% 和 0.52%。这些是短时样本，机器、壁纸和流量变化都会影响结果，未测量续航损耗。

## 兼容性与源码

发布包包含 arm64 和 x86_64。已在 Apple 芯片 Mac 上实机运行，Intel 和较早系统仍待实机验证。macOS 26 起使用系统玻璃材质，旧系统使用深色底。界面为简体中文。

安装 Xcode 命令行工具后，在终端执行以下命令。要编译玻璃效果，请使用 macOS 26 或更高版本的 SDK。

```sh
git clone --depth 1 --branch v1.0.0 https://github.com/chaotianmen/LightGauge.git
cd LightGauge
./build.sh test
./build.sh all
```

也可以把最后一行换成 `./build.sh desk` 或 `./build.sh flow`。成品在 `build/`。重新构建前请先移走同名应用。两款都编译后，运行 `./Tools/package.sh` 生成磁盘映像和校验文件。参见[固定版本下载与校验](docs/INSTALL.md#校验下载)。

## 许可与署名

[MIT License](LICENSE) · Copyright © 2026 Zino · [LightGauge](https://github.com/chaotianmen/LightGauge)

可以免费使用、修改、分发和商用，无需支付授权费。复制或分发软件的全部或实质部分时，请保留原版权声明和许可声明，包括修改后的版本。随包附上原始 `LICENSE` 即可，无需在界面上展示署名。
