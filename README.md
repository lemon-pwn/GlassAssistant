# Glass Assistant

English | [简体中文](README.zh-CN.md)

Glass Assistant 2.0.0 (build 32) is an iOS utility for managing Liquid Glass interface settings in supported third-party apps. It is based on [WCDuoGlass](https://github.com/PIE-xu/WCDuoGlass).

Supported apps include QQ, Bilibili (mainland China and international editions), TikTok, Instagram, Facebook, WeChat, X, JD.com, Weibo, and Taobao. Each app module manages its own settings, backups, and restoration. Feature availability and appearance depend on the iOS version, device, and target app.

The interface supports Simplified Chinese, Traditional Chinese, English, Japanese, and Korean. It follows your system language preferences by default and falls back to English when none of the supported languages match. Use the settings button in the upper-right corner of the home screen to select a language manually. Changes take effect immediately and are saved for future launches. Version 2.0.0 includes fixes for feature badges and list text that previously retained the old language.

The current app requires **iOS 26.0 or later**. Before making changes, fully close the target app from the app switcher. Open Glass Assistant, select the relevant app module and account or configuration, apply your settings, then reopen the target app. On first launch, wait for the usage notice countdown to finish before confirming it.

To build the project, you need macOS, a full Xcode installation with the iOS 26 SDK or later, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
git clone https://github.com/ssdsl0126/GlassAssistant.git
cd GlassAssistant
xcodegen generate
open QQGlassHelper.xcodeproj
```

Configure your own signing team and bundle identifier in Xcode. This repository contains no signing certificates, private keys, or provisioning profiles. Cross-app access uses worse_query and hotd0g, whose availability depends on the system version, signing configuration, and device state. The worse_query route requires the App Groups entitlement. Its template is provided in `QQGlassHelper.entitlements`. When upgrading an existing installation, keep the same signing identity and bundle identifier to retain access to its data and backups.

Run the following command to generate a local IPA for re-signing with a sideloading tool. The default output is `dist/GlassAssistant-2.0.0.ipa`.

```sh
./build.sh
```

Set `QQGLASS_BUILD_ROOT` to override the build directory, or `QQGLASS_IPA_OUTPUT` to override the output IPA path. Building locally does not upload anything to GitHub. This repository does not provide IPA downloads or GitHub Releases.

The local tests use temporary fixtures and stand-ins for the authorization interfaces. The language rendering test uses a native macOS SwiftUI host view to switch through all five languages. It does not start an iOS simulator or operate a phone.

```sh
./test.sh
./test-localization.sh
./test-localization-rendering.sh
```

| Path | Contents |
| --- | --- |
| `Sources/` | SwiftUI views, state models, configuration handling, and access adapters |
| `Sources/Upstream/` | Upstream code with its original attribution notices |
| `Sources/Vendor/Zstd/` | Zstandard and its BSD license |
| `Resources/Localization/` | Interface strings and app display names for all five languages |
| `Assets.xcassets/`, `Resources/` | Icons, animations, and resource manifests needed to build the app |
| `Tests/` | Configuration transactions, restoration, format compatibility, and language switching tests |
| `project.yml` | XcodeGen project definition |
| [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md) | Implementation details and historical verification notes, in Simplified Chinese |
| `UpstreamManifest.json` | Upstream sources, versions, and file hashes |

The complete project is distributed under **GPL-3.0-or-later**. See [LICENSE](LICENSE) for the full license text and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for upstream and third-party attribution. The attribution document is currently in Simplified Chinese. Third-party icons, animations, and trademarks remain the property of their respective rights holders and are not relicensed under the project's code license.
