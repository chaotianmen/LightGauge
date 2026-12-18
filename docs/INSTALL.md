[← 轻览首页](../README.md)　·　[English guide](../README.en.md)　·　[最新版本](https://github.com/chaotianmen/LightGauge/releases/latest)

# 第一次使用轻览

## 1　选好要装的工具

打开苹果菜单  →「关于本机」，确认系统为 macOS 14 或更高版本。

| 想看到什么 | 下载文件 | 安装后搜索 |
| --- | --- | --- |
| 桌面上的 CPU、GPU、内存和续航 | [LightGauge-Desk.dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Desk.dmg) | 轻览仪表 |
| 菜单栏的上传与下载速度 | [LightGauge-Flow.dmg](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Flow.dmg) | 轻览网速 |

两个都想用，就分别下载。发布页里的 Source code 是源码，普通安装无需下载。

## 2　拖进「应用程序」

双击下载好的 .dmg 文件。把里面的应用图标拖到旁边的 Applications 文件夹。复制完成后，在访达中推出磁盘映像，再到「应用程序」里打开应用。

> [!IMPORTANT]
> 当前版本使用临时签名，未经 Apple 公证。若 Mac 提示无法验证开发者，请先确认下载来源。只有在你确认来源可靠、了解风险时，才按 [Apple 官方说明](https://support.apple.com/zh-cn/102445)到「系统设置 → 隐私与安全性」查看是否提供「仍要打开」选项。若提示文件损坏、包含恶意软件或受组织策略限制，请停止安装。无需关闭系统安全防护。

应用不要求屏幕录制、辅助功能、完全磁盘访问或抓包权限。若选择自动启动，系统可能要求你批准登录项。向「应用程序」拷贝文件时，系统也可能按账户权限要求验证。

## 3　决定是否跟随登录

| 轻览仪表 | 轻览网速 |
| :---: | :---: |
| <img src="welcome-desk.png" width="330" alt="轻览仪表首次打开的说明窗口"> | <img src="welcome-flow.png" width="330" alt="轻览网速首次打开的说明窗口"> |

默认手动启动。需要自动启动就勾选「登录时打开」，然后点「好」。之后可以在各自菜单中更改。若提示等待批准，请进入「系统设置 → 通用 → 登录项与扩展」检查。部分系统版本把这一项称为「登录项」。

## 找不到时怎么办

**桌面仪表**　先显示桌面，查看左上角。按住卡片拖动可以换位置。更换显示器后找不到卡片，按 ⌘ 空格搜索「轻览仪表」再打开，点击「恢复默认位置」。这款应用直接运行，无需从小组件库添加。

**菜单栏网速**　新启动后稍等一个采样周期。如果菜单栏太挤，请展开折叠区域或收起不用的图标。按住 ⌘ 拖动网速可以调整位置。上排是上传，下排是下载，点数字查看完整单位。

**退出与重新打开**　右键点仪表，或单击网速，选择菜单底部的「退出」。退出后不会自行重启，按 ⌘ 空格搜索对应的应用名即可恢复。应用运行时再次打开会显示使用说明。

**更新与卸载**　更新时先退出旧版本，再用新版本替换原应用。卸载时先取消「登录时打开」，退出后将对应应用移到废纸篓。另一款工具可继续使用。

## 校验下载

以下命令可在终端单独下载并检查 1.0.0 版仪表。使用新建的空目录，按需把 `Desk` 换成 `Flow`。命令只下载和核对文件，不会安装或执行应用。

```sh
(
  set -eu
  base=https://github.com/chaotianmen/LightGauge/releases/download/v1.0.0
  asset=LightGauge-Desk.dmg
  curl -fLsS -O "$base/$asset"
  curl -fLsS -O "$base/SHA256SUMS"
  awk -v file="$asset" '$2 == file {print $1 "  " file}' SHA256SUMS | shasum -a 256 -c -
)
```

显示 `OK` 表示文件与该版本发布的校验值一致。校验值不能代替开发者身份验证或 Apple 公证。
