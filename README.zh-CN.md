<p align="center"><a href="./README.md">English</a> · <strong>简体中文</strong></p>

<p align="center"><img src="docs/assets/icon.png" width="88" height="88" alt="蜂窝提醒"></p>
<h1 align="center">蜂窝提醒 · MenuHive</h1>
<p align="center">在 Mac 菜单栏打开应用，一眼看出谁有新提醒。</p>
<p align="center">
  <a href="https://github.com/Wenxuan52/MenuHive/releases/download/v0.5.0/MenuHive-0.5.0-macOS-universal.dmg"><strong>下载 Mac 版</strong></a> ·
  <a href="https://github.com/Wenxuan52/MenuHive/releases/latest">ZIP 与校验值</a> ·
  <a href="./LICENSE">MIT 开源协议</a>
</p>
<p align="center">macOS 14 及以上 · 支持 Apple 芯片和 Intel · 免费开源 · 简体中文界面</p>

开着视频会议、文档和一堆浏览器窗口时，想回一条消息，得先去程序坞里找应用。偶尔要用一个没固定的软件，又要去「应用程序」里翻。蜂窝提醒把这两个入口放在菜单栏。常用应用的位置固定，谁有提醒一眼就能看到，临时要用的应用也能直接搜出来打开。

![从菜单栏查看蜂窝，按角标数量排列应用，搜索邮件，再展开当前屏幕上的全屏蜂窝。](docs/assets/preview-zh-CN.gif)

<sub>动图演示的是 v0.5.0，使用模拟角标。实际显示取决于各应用在程序坞中提供的角标。</sub>

## 菜单栏图标怎么看

| 图标 | 含义 |
|:--:|---|
| <img src="docs/assets/favorite.png" width="48" alt="左侧六边形变红"> | **常用应用有提醒。** 对应位置的六边形变红。鼠标停在菜单栏图标上，可以看到有提醒的常用应用名。 |
| <img src="docs/assets/other.png" width="48" alt="右上角有独立圆点"> | **其他应用有提醒。** 右上角出现独立的圆形红点。点开列表就能看到具体应用。 |
| <img src="docs/assets/both.png" width="48" alt="六边形和圆点同时变红"> | **两边都有提醒。** 比如左边固定了 Outlook，邮件应用没有固定。两者都有角标时，左侧六边形和右上角圆点会同时变红。 |
| <img src="docs/assets/idle.png" width="48" alt="没有红色标记"> | **没有检测到角标。** 未授权或系统无法提供角标时也会这样显示。 |

常用应用也出现在列表里，但不会重复触发右上角的红点。程序坞角标消失后，对应的红色标记会在下一次刷新时消失。

## 打开应用

![点开菜单栏蜂窝，按位置找到常用应用，切换列表查看角标，或在列表中按 ⌘F 搜索。点击应用即可启动或切到前台。](docs/assets/workflow-zh-CN.png)

- **常用蜂窝**　点一下图标就能启动应用，已经打开的应用会切到前台。按住图标或空白处拖动可以平移视角。新提醒不会打乱位置。
- **应用列表**　从 v0.5.1 起，列表和搜索结果都把星标应用排在最前面。星标和非星标两组内各自按数字角标从多到少排列，其次是只有红点的应用，最后是没有角标或读不到角标的应用。同档按名称排列。超过 999 时显示为 `999+`，排序仍用原始数字。
- **快速搜索**　在列表点放大镜或按 **⌘F**，输入部分名称、英文文件名或拼音。比如「微信」「WeChat」「weixin」都能找到微信。按**回车**打开第一项，按 **Esc** 收起搜索。
- **全屏蜂窝**　点右上角的斜向双箭头，在当前屏幕上展开磨砂浮层。常用应用居中，其他应用向外排列。即使正在搜索，全屏也会显示完整列表。悬停看名称，拖动平移，按 **Esc** 回到原面板。

列表会自动汇集标准应用程序文件夹、正在运行的应用和能从程序坞发现的应用，合并重复项，并跳过[已识别的浏览器](Sources/Activity.swift)。临时用一次的应用无需先添加到常用蜂窝。

<details>
<summary><strong>怎么调整常用蜂窝</strong></summary>

首次打开时，蜂窝会从微信、Outlook、Teams、Notion、T3 Code、Slack 和腾讯会议中选出本机已安装的应用。如果一个都没装，点星标进入列表即可。

- 点 **☆** 加入常用。中心和内圈共 7 个位置，外圈可再放 12 个。列表和全屏蜂窝没有这个数量上限。
- 右键点新应用的 **☆** 可以直接替换任一位置。满 19 个时，再添加会自动进入替换模式。超过 7 个时，点 **★** 可以移除。
- 选 **… → 调整蜂窝位置…**，把一个图标拖到另一个上面，或依次点击两个图标来换位。点对勾完成。

</details>

## 安装

1. 从[发布页](https://github.com/Wenxuan52/MenuHive/releases/latest)下载 DMG 或 ZIP。要校验文件，在终端输入 `shasum -a 256` 加一个空格，把文件拖进去并按回车，与同一版本的 `SHA256SUMS.txt` 对照。
2. 打开 DMG，把 **蜂窝提醒.app** 拖进「应用程序」。如果下载的是 ZIP，解压后把应用移进去。
3. 双击打开，在菜单栏找到蜂窝图标。它不占用程序坞位置。需要退出时，点 **… → 退出蜂窝提醒**。

下载包使用本地临时签名，未经 Apple 公证。首次打开时 macOS 可能拦截，请先看 [Apple 的安全打开说明](https://support.apple.com/zh-cn/102445)，确认信任来源后再继续。也可以[自行编译](#从源码编译)。

## 唯一可选的系统权限

**打开应用、管理常用、搜索和全屏都无需额外授权。** 如果希望菜单栏自动提示、面板显示角标、列表按数量排序，需要开启「辅助功能」。

点 **… → 打开辅助功能设置…**，或进入 **系统设置 → 隐私与安全性 → 辅助功能**，为「蜂窝提醒」打开开关。随时可以在原处关闭。更新或重新编译后，系统可能需要重新授权。

[辅助功能的授权范围较广](https://support.apple.com/zh-cn/guide/mac-help/mh43185/mac)。蜂窝提醒只用它来[识别程序坞中的应用并读取角标](Sources/Badges.swift)。面板收起时约每 15 秒刷新，展开时约每 2 秒刷新。角标状态只保存在内存里，常用应用和排列偏好保存在本机。

蜂窝提醒不读取聊天、邮件正文或通知中心历史。无需账号、网络服务、屏幕录制、麦克风或完全磁盘访问权限。

**看不到提醒？** 先确认程序坞里的应用图标确实有角标，再检查「系统设置 → 通知」里是否允许该应用标记图标。只发横幅、没有出现在程序坞或系统未提供角标的应用，可能无法显示提醒。应用图标上的单个红点表示有动态，但没有可靠的数字。

## 从源码编译

使用 Xcode 26 和 macOS 26 SDK。应用以 Swift、SwiftUI 和 AppKit 编写，运行时没有第三方依赖。

```sh
git clone https://github.com/Wenxuan52/MenuHive.git
cd MenuHive
./build.sh test
./build.sh
open ./蜂窝提醒.app
```

更多信息请看[贡献指南](CONTRIBUTING.md)和[更新日志](CHANGELOG.md)。遇到问题或有新想法，欢迎在 [Issues](https://github.com/Wenxuan52/MenuHive/issues) 提交反馈。

## 开源协议

[MIT](LICENSE) © 2026 Wenxuan52。演示中的应用名与图标归各自权利人所有。运行时从本机应用加载图标。

感谢 [BadgeBar](https://github.com/hk-vk/badgebar) 对通过辅助功能读取程序坞角标的说明。
