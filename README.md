<p align="center"><strong>English</strong> · <a href="./README.zh-CN.md">简体中文</a></p>

<p align="center"><img src="docs/assets/icon.png" width="88" height="88" alt="MenuHive"></p>
<h1 align="center">MenuHive</h1>
<p align="center">Launch apps and check Dock badges from the macOS menu bar.</p>
<p align="center">
  <a href="https://github.com/Wenxuan52/MenuHive/releases/download/v0.5.2/MenuHive-0.5.2-macOS-universal.dmg"><strong>Download for Mac</strong></a> ·
  <a href="https://github.com/Wenxuan52/MenuHive/releases/latest">ZIP &amp; checksums</a> ·
  <a href="./LICENSE">MIT license</a>
</p>
<p align="center">macOS 14+ · Apple silicon &amp; Intel · Free and open source · Simplified Chinese interface</p>

When a meeting, a document and a dozen browser windows are open, even a quick trip to the Dock can break your train of thought. MenuHive keeps your regular apps in fixed spots in the menu bar. Glance up to see which ones have alerts, or search for an app you only need once.

![MenuHive shows alerts in the hive, sorts the list by badge count, searches for Mail and expands over the current screen.](docs/assets/preview-en.gif)

<sub>The demo shows v0.5.0 with sample badges and English labels. In v0.5.2, stars pin apps to the top of the list. Right-click an app to change the hive. The app is called 蜂窝提醒 on your Mac and uses Simplified Chinese menus.</sub>

## What the menu bar tells you

| Icon | What it means |
|:--:|---|
| <img src="docs/assets/favorite.png" width="48" alt="Red hexagon on the left"> | **A favorite has an alert.** The red hexagon matches its position in the hive. Hover over the menu bar icon for names. |
| <img src="docs/assets/other.png" width="48" alt="Red dot in the top right"> | **Another app has an alert.** The corner dot covers apps outside your favorites. Open the list to see which ones. |
| <img src="docs/assets/both.png" width="48" alt="Red hexagon and corner dot"> | **Both groups have alerts.** If Outlook sits on the left of the hive and Mail is outside it, their badges light up the left hexagon and the corner dot respectively. |
| <img src="docs/assets/idle.png" width="48" alt="No red marks"> | **No badge detected.** The same icon appears when badge access is unavailable. |

The menu bar follows the hive. Starring an app in the list leaves its indicator unchanged. If a starred app is outside the hive, its alerts still light up the corner dot. Clearing a Dock badge clears its indicator on the next refresh.

## Open an app

![Click the menu bar hive. Pick a favorite, check the ranked list, or search the list with Command-F. Click an app to launch or switch to it.](docs/assets/workflow-en.png)

- **Favorites.** Click an icon to launch the app or bring it forward. Drag anywhere to pan. A badge never moves an icon.
- **List.** Click **☆** to put an app at the top of the list or **★** to unstar it. From v0.5.2, stars only affect the list and search results. Starred apps come first. Each group sorts by count, then dots, then apps without a readable badge. Ties sort by name. Above 999 the display shows `999+` while sorting by the original number.
- **Search.** In the list, press **⌘F** or click the magnifier. Type part of a name, filename or pinyin. Press **Return** to open the first match or **Esc** to close search.
- **Full screen.** Click the diagonal arrows to see the whole catalog over your current display, even with a search active. Favorites stay in the center. Hover for names, drag to pan and press **Esc** to return.

MenuHive finds apps in the standard Applications folders, running apps and accessible Dock items. It merges duplicates and skips [known browsers](Sources/Activity.swift). You can launch an app without pinning it first.

<details>
<summary><strong>Customize the hive</strong></summary>

On first launch, the hive includes any of these apps it finds on your Mac — WeChat, Outlook, Teams, Notion, T3 Code, Slack and Tencent Meeting. If none are installed, click the plus icon to open the list.

- Right-click an app in the list to add it to the hive, replace a member or remove one. The center and inner ring hold seven apps. The outer ring holds twelve more. At seven, replace an app to keep the inner ring full. At nineteen, replace one to make room.
- The hive and list stars are saved separately. On upgrade, your previous stars are imported once. Changing or restoring the hive leaves list stars intact. The hive's 19-app limit does not apply to stars.
- Choose **… → 调整蜂窝位置…** to rearrange. Drag an icon onto another or select two to swap them. Click the checkmark to finish.

</details>

## Install

1. Download the [DMG or ZIP from Releases](https://github.com/Wenxuan52/MenuHive/releases/latest). To check the download, run `shasum -a 256` followed by the file path and compare the result with `SHA256SUMS.txt` from the same release.
2. Open the DMG and drag **蜂窝提醒.app** to **Applications**, or unzip the ZIP and move the app there.
3. Open the app and look for the hive in the menu bar. It runs without a Dock icon. To quit, choose **… → 退出蜂窝提醒**.

The download is ad hoc signed and has no Apple notarization. macOS may block the first launch. Review [Apple’s guidance](https://support.apple.com/en-us/102445) and proceed only if you trust the source. You can also [build from source](#build-from-source).

## Why Accessibility is optional

**Launching, pinning, searching and expanding work without special permissions.** Enable Accessibility only if you want menu bar alerts, app badges and automatic ranking by count.

Choose **… → 打开辅助功能设置…** or open **System Settings → Privacy & Security → Accessibility**, then enable **蜂窝提醒**. You can turn it off there at any time. A new build may require approval again.

[Accessibility gives apps broad access](https://support.apple.com/guide/mac-help/allow-accessibility-apps-to-access-your-mac-mh43185/mac). MenuHive uses it to [match Dock items to apps and read their badge labels](Sources/Badges.swift). It checks about every 15 seconds with the panel closed and every 2 seconds while open. Badge state stays in memory. List stars, hive membership and layout preferences stay on your Mac.

MenuHive does not read chats, emails or Notification Center history. It requires no account, network service, Screen Recording, microphone or Full Disk Access.

**Missing a badge?** Check that the app shows a badge in the Dock and that app icon badges are enabled in Notifications. Banner-only alerts, missing Dock items and labels that macOS does not expose can go undetected. A dot means activity without a reliable count.

## Build from source

Use Xcode 26 with the macOS 26 SDK. The app uses Swift, SwiftUI and AppKit with no third-party runtime dependencies.

```sh
git clone https://github.com/Wenxuan52/MenuHive.git
cd MenuHive
./build.sh test
./build.sh
open ./蜂窝提醒.app
```

See [Contributing](CONTRIBUTING.md) for tests and release builds, [Changes](CHANGELOG.md) for version history and [Issues](https://github.com/Wenxuan52/MenuHive/issues) for feedback.

## License

[MIT](LICENSE) © 2026 Wenxuan52. App names and icons in the demo belong to their respective owners. The app loads icons from your Mac.

Thanks to [BadgeBar](https://github.com/hk-vk/badgebar) for documenting how Dock badges can be read through Accessibility.
