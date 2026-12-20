# 玻璃助手

[English](README.md) | 简体中文

Glass Assistant 2.0.0（构建 32）是用于管理第三方应用液态玻璃界面配置的 iOS 工具，基于 [WCDuoGlass](https://github.com/PIE-xu/WCDuoGlass) 开发。

支持 QQ、哔哩哔哩国内版与国际版、TikTok、Instagram、Facebook、WeChat、X、京东、微博和淘宝。各模块独立管理配置、备份与恢复。具体可用效果取决于 iOS、设备和目标应用的实现。

界面提供简体中文、繁体中文、英语、日语和韩语，默认跟随系统，不匹配时使用英语。首页右上角的设置按钮可以手动切换语言，选择会立即生效并保存。2.0.0 包含功能标签和列表文字的语言刷新修复。

当前工程最低支持 iOS 26.0。安装后先从后台完全退出目标应用，再打开助手选择对应模块、账号或配置，完成设置后重新打开目标应用。首次使用需等待使用提示倒计时结束并确认。

开发需要 macOS、完整 Xcode、iOS 26 或更新 SDK，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```sh
git clone https://github.com/ssdsl0126/GlassAssistant.git
cd GlassAssistant
xcodegen generate
open QQGlassHelper.xcodeproj
```

在 Xcode 中为自己的设备配置签名团队和应用标识。仓库不包含证书、私钥或描述文件。跨应用访问使用 worse_query 与 hotd0g，实际可用性取决于系统版本、签名和设备状态。使用 worse_query 时需保留 App Groups 权限，相关模板见 `QQGlassHelper.entitlements`。覆盖升级时沿用原签名身份和应用标识，以便迁移原有数据与备份。

运行以下命令可在本地生成供侧载工具重签的 IPA。输出默认位于 `dist/GlassAssistant-2.0.0.ipa`，不会上传到 GitHub。

```sh
./build.sh
```

`QQGLASS_BUILD_ROOT` 可指定构建目录，`QQGLASS_IPA_OUTPUT` 可指定 IPA 输出路径。本仓库不提供 IPA 或 GitHub Releases。

本地测试使用临时配置和授权接口替身。语言渲染测试使用 macOS 原生 SwiftUI 主机视图，连续切换五种语言，不启动 iOS 模拟器，也不操作手机。

```sh
./test.sh
./test-localization.sh
./test-localization-rendering.sh
```

| 路径 | 内容 |
| --- | --- |
| `Sources/` | SwiftUI 界面、状态模型、配置读写与访问适配 |
| `Sources/Upstream/` | 保留来源声明的上游代码 |
| `Sources/Vendor/Zstd/` | Zstandard 及其 BSD 许可证 |
| `Resources/Localization/` | 五种语言的界面与显示名称资源 |
| `Assets.xcassets/`、`Resources/` | 构建所需的图标、动画与资源清单 |
| `Tests/` | 配置事务、恢复、格式兼容及语言切换测试 |
| `project.yml` | XcodeGen 工程定义 |
| `docs/IMPLEMENTATION.md` | 模块实现及历史验证记录 |
| `UpstreamManifest.json` | 上游来源、版本和文件摘要 |

完整工程沿用 **GPL-3.0-or-later**，许可证全文见 [LICENSE](LICENSE)。上游及第三方声明见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)。第三方图标、动画及商标的相关权利仍归各自权利人，不因仓库的代码许可而重新授权。
