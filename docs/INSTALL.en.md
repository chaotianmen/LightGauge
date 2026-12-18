[← Home](../README.en.md)　·　[简体中文](INSTALL.md)　·　[Illustrated PDF](https://github.com/chaotianmen/LightGauge/releases/latest/download/LightGauge-Quick-Start.pdf)

# Installation and first launch

For Apple M-series Macs running macOS 14 or later. Install either app or both. Quit the old version before updating.

## 1　Drag to Applications

Double-click the DMG. Drag the app on the left to **Applications** on the right. Eject the disk image, open Applications in Finder, then double-click the app you just copied. If it opens, [skip to step 3](#using-the-apps).

<img src="install.png" width="540" alt="LightGauge Desk installer with an arrow from the app to the Applications folder.">

## 2　If Apple can’t verify the app

These apps are ad hoc signed and haven’t been notarized by Apple. This also applies to the DMGs on GitHub. A local build from source may behave differently.

1. If you see **“LightGauge Desk” Not Opened** or the equivalent for Flow, click **Done**. **Proceed only if you trust the source and know the file hasn’t been changed.** Stop if macOS reports damage, malware or an organization restriction.
2. Open **System Settings → Privacy & Security**. Scroll down to **Security**, check the app name and click **Open Anyway** next to it. Authenticate and confirm if prompted.
3. No button? Try opening the app from Applications first. The button is usually available for about an hour after that attempt. Each app may need separate confirmation.

<img src="open-anyway-en.png" width="480" alt="Privacy & Security showing LightGauge Desk was blocked to protect your Mac, with Open Anyway on the right.">

Leave “Allow applications from” unchanged. [Apple’s examples of the alerts](https://support.apple.com/en-us/102445) · [When the button appears](https://support.apple.com/en-us/guide/mac-help/mh40617/mac)

<a id="using-the-apps"></a>

## 3　Find Desk and Flow

| LightGauge Desk | LightGauge Flow |
| :--- | :--- |
| <img src="welcome-desk-en.png" width="294" alt="Desk welcome screen with language and Open at Login controls"> | <img src="welcome-flow-en.png" width="294" alt="Flow welcome screen with language and Open at Login controls"> |
| Starts at the top left of your main desktop. Drag to move. Desk remembers its position without snapping or moving around other widgets. Right-click for **Reset position**. | Upload above download in the menu bar. Click the rates for full units or hide either direction. |

**Settings**　Right-click Desk or click Flow. Choose readings under **Show**. The language follows your Mac until you choose **语言 / Language**. **Open at Login** is optional. If approval is needed, the app opens Login Items. Basic monitoring needs no Screen Recording, Accessibility or Full Disk Access.

**Can’t find the app?**　Press Command + Space and search by name. Reopening a running app brings up its menu. Choose **Show → Restore defaults**.

## Readings

<img align="right" src="thermal-en.png" width="164" alt="Sample readings showing CPU trigger time of 12% and one loaded model">

**Throttling signals**　In this example, the busiest individual CPU throttle signal was active for 12% of the available sample window, up to 30 seconds. This gives no estimate of performance loss or cause. Auto shows signals at 1% or more. A system-reported CPU speed cap below 100% takes priority. Right-click for separate CPU and GPU readings and thermal state.

**Local model**　Off by default. Choose Ollama or LM Studio to query only that server on this Mac. Loaded models may be idle. LightGauge alerts you when access requires a token and can’t read protected lists. Choose **Off** to stop requests.

**Scope**　Desk shows system-wide load. Memory use and battery time are estimates. Flow counts active `en*` interfaces, including LAN traffic. Trigger data depends on undocumented IOReport counters and varies by Mac and OS. A dash means unavailable. Zero means no matching trigger was observed.
