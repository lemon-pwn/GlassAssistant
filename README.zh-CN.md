# 玻璃助手

[English](README.md) | 简体中文

Glass Assistant 2.1.0（构建 35）是用于管理第三方应用液态玻璃界面配置的 iOS 工具，基于 [WCDuoGlass](https://github.com/PIE-xu/WCDuoGlass) 开发。

支持 QQ、哔哩哔哩国内版与国际版、TikTok、Instagram、Facebook、WeChat、X、京东、微博和淘宝。各模块独立管理配置、备份与恢复。具体可用效果取决于 iOS、设备和目标应用的实现。

界面提供简体中文、繁体中文、英语、日语和韩语，默认跟随系统，不匹配时使用英语。首页右上角的设置按钮可以手动切换语言，选择会立即生效并保存。2.1.0 包含 TikTok 配置与缓存兼容修复、完整诊断导出、Messenger 模块，以及 X 的七项液态玻璃灰度和官方高光入口。

每个 App 页面右上角都有“导出诊断文件”按钮。也可以从首页“设置 → 导出诊断文件”选择 App，无需先运行检测。诊断 ZIP 包含设备信息、助手版本、选填的目标 App 版本和脱敏日志，检测失败仍可导出。

配置样本默认关闭。开启后默认选择“直接读取目标 App”：复用助手现有的跨应用访问方式定位目标容器，只读白名单配置文件，无需先用 WQ Files 导出副本。也可以改选“已导出的配置副本”，通过系统文件选择器选择例如 WQ Files 等工具导出的文件夹；助手不会启动 WQ Files。Instagram 副本可选择账号 `.data` 文件夹、`mobileconfig` 文件夹或导出的共享容器根目录，其他模块选择包含 `Documents`、`Library` 的导出根目录。未知 Instagram 映射不需要通过现有配置解析器也能打包。目标 App 未安装或访问失败时仍会生成基础报告和收集提示。文件范围及限制见 [docs/DIAGNOSTICS.md](docs/DIAGNOSTICS.md)。

日志脱敏属于尽力处理，原始配置样本仍可能含有账号信息。分享前请检查内容，并私下发送给维护者。导出只读来源配置，不修改配置或自动上传；直接读取使用的访问令牌在收集结束后立即释放。

当前工程最低支持 iOS 26.0。安装后先从后台完全退出目标应用，再打开助手选择对应模块、账号或配置，完成设置后重新打开目标应用。首次使用需等待使用提示倒计时结束并确认。

开发需要 macOS、完整 Xcode、iOS 26 或更新 SDK，以及 [XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```sh
git clone https://github.com/ssdsl0126/GlassAssistant.git
cd GlassAssistant
xcodegen generate
open QQGlassHelper.xcodeproj
```

在 Xcode 中为自己的设备配置签名团队和应用标识。仓库不包含证书、私钥或描述文件。跨应用访问使用 worse_query 与 hotd0g，实际可用性取决于系统版本、签名和设备状态。使用 worse_query 时需保留 App Groups 权限，相关模板见 `QQGlassHelper.entitlements`。覆盖升级时沿用原签名身份和应用标识，以便迁移原有数据与备份。

运行以下命令可在本地生成供侧载工具重签的 IPA。输出默认位于 `dist/GlassAssistant-2.1.0.ipa`，不会上传到 GitHub。

```sh
./build.sh
```

`QQGLASS_BUILD_ROOT` 可指定构建目录，`QQGLASS_IPA_OUTPUT` 可指定 IPA 输出路径。本仓库不提供 IPA 或 GitHub Releases。

本地测试使用临时配置和授权接口替身。语言渲染测试使用 macOS 原生 SwiftUI 主机视图，连续切换五种语言，不启动 iOS 模拟器，也不操作手机。

```sh
./test.sh
./test-localization.sh
./test-localization-rendering.sh
./test-diagnostics.sh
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
