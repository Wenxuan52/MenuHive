# Contributing to MenuHive

English and Chinese reports are welcome. 欢迎使用中文或英文提交问题和改进建议。

## Report a problem

Search [existing issues](https://github.com/Wenxuan52/MenuHive/issues) first. Include the MenuHive version, macOS version, chip and steps to reproduce. For badge issues, tell us whether the same badge is visible in the Dock and whether MenuHive has Accessibility access. Please remove personal information from logs and screenshots.

反馈问题请附上应用版本、macOS 版本、芯片类型及复现步骤。若角标异常，请说明程序坞是否显示角标，以及蜂窝提醒是否获准使用辅助功能。提交前请遮挡个人信息。

## Develop

Use macOS with Xcode 26 selected. The test runner uses isolated preferences, simulated badge data and offscreen windows. It does not require Accessibility permission. It uses local application icons, so review screenshots before sharing them.

```sh
./build.sh test
./build.sh
```

The second command builds `蜂窝提醒.app` in the checkout for the current architecture. Use a separate clone if that path contains a copy you rely on. To save test snapshots, pass an existing output directory as the second argument to `./build.sh test`.

- Keep changes focused and cover new behavior in `Tests/`.
- For layout changes, check both appearances, the 7- and 19-app configurations and Reduce Motion.
- Keep launching and searching available without Accessibility. Use simulated badges in demos.
- Update [English](README.md) and [简体中文](README.zh-CN.md) together. Keep captions and diagrams in the language of their page.

## Package a release

GitHub Actions runs the tests and native build on Apple silicon only. The release package still includes both Apple silicon and Intel binaries.

GitHub Actions 只在 Apple 芯片的 Mac 上运行测试和原生构建。发布包仍同时支持 Apple 芯片和 Intel Mac。

Build from a clean checkout. Set the version and build number in [Info.plist](Support/Info.plist). Update the changelog and both download links. An optional Python package, `ds-store==1.3.1`, sets Finder icon positions in the DMG when available. The app never imports it.

```sh
./build.sh test
./build.sh release
(cd dist && shasum -a 256 -c SHA256SUMS.txt)
hdiutil verify dist/*.dmg
```

The release build compiles arm64 and x86_64, combines both with `lipo` and verifies the ad hoc signature. Compare the extracted ZIP and the mounted DMG contents before uploading the DMG, ZIP and checksum file to the matching GitHub tag. Clearly disclose the signing and notarization status.

## License

Contributions are welcome under the project's [MIT license](LICENSE).
