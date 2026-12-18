[← Home](../README.en.md)　·　[简体中文](INSTALL.md)

# Quick start

1. Open the DMG. Drag the app to Applications, eject the disk image, then open the app from Applications.
2. The language follows your Mac by default. Select **Open at Login** if you like. LightGauge opens Login Items when approval is needed.
3. Right-click the desktop panel or click the rates in the menu bar. Use **Show** to choose readings and **语言 / Language** to change languages.

| LightGauge Desk | LightGauge Flow |
| :---: | :---: |
| <img src="welcome-desk-en.png" width="304" alt="First launch of Desk"> | <img src="welcome-flow-en.png" width="304" alt="First launch of Flow"> |

**First launch blocked?** This build has not been notarized. Verify the source and read [Apple’s safety advice](https://support.apple.com/en-us/102445) before checking System Settings → Privacy & Security. Stop if macOS reports damage, malware or an organization restriction. Basic monitoring requires no Screen Recording, Accessibility or Full Disk Access.

**Can’t find the app?** Press ⌘ Space and search by name. Reopening a running app brings up its menu. Choose **Show → Restore defaults**. Quit before updating.

## Readings

<img align="right" src="thermal-en.png" width="164" alt="Sample readings showing CPU trigger time of 12% and one loaded model">

**Throttling signals**　In this example, the busiest individual CPU throttle signal was active for 12% of the available sample window, up to 30 seconds. This gives no estimate of performance loss or cause. Auto shows signals at 1% or more. A system-reported CPU speed cap below 100% takes priority. Right-click for separate CPU and GPU readings and thermal state.

**Local model**　Off by default. Choose Ollama or LM Studio to query only that server on this Mac. Loaded models may be idle. LightGauge alerts you when access requires a token and can’t read protected lists. Choose **Off** to stop requests.

**Scope**　Desk shows system-wide load. Memory use and battery time are estimates. Flow counts active `en*` interfaces, including LAN traffic. Trigger data depends on undocumented IOReport counters and varies by Mac and OS. A dash means unavailable. Zero means no matching trigger was observed.
