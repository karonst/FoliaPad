# FoliaPad — 把 Folia 装进 iPad 的原生外壳（可生成 IPA）

把 [chthollyphile/folia-major](https://github.com/chthollyphile/folia-major) 的网页版封装成一个原生 iOS / iPadOS 应用：Swift + WKWebView，全屏、支持后台播放，可侧载到 iPad mini 7（iPadOS 27）。

## 先看结论

1. **Folia 官方没有 iOS 原生版**，官方对手机 / 平板的建议是 Web 版 + PWA。本工程用原生 WKWebView 壳承载 Folia 网页版，这是目前唯一现实、可维护的「移植到 iOS」方式。
2. **当前这台机器是 Windows，没有 macOS / Xcode 工具链，无法在这里直接产出 IPA 二进制**（iOS 应用只能在 macOS 上编译）。工程已配好 GitHub Actions 的 macOS 构建流水线：把本目录推到 GitHub，点一下就能在几分钟内下载 `FoliaPad-unsigned.ipa`，再用 Sideloadly / AltStore 等签名安装。有 Mac 的话也可以本地一条命令构建。
3. **汽水音乐**：Folia 从 0.8.3 起已移除内置汽水音源；现有的「汽水音乐（存档版）」`qishui@1.0.2` 是 **桌面端 Electron 模组**，无法在 iOS 的 WKWebView 里运行。iPad 上唯一可尝试的路径是自部署已接入汽水试验代码的网页分支（见第 5 节），属实验性质，播放尚未验收。

---

## 1. 目录结构

```
FoliaPad/
├── FoliaPad/
│   ├── AppDelegate.swift          # 入口；配置 AVAudioSession(.playback)
│   ├── SceneDelegate.swift        # 创建窗口，挂载 WebViewController
│   ├── WebViewController.swift    # WKWebView 主体、加载失败页、服务器地址设置
│   ├── ServerConfig.swift         # 服务器地址持久化与规范化
│   ├── Info.plist                 # 场景、后台音频、ATS、方向、深色
│   └── Assets.xcassets/           # App 图标
├── project.yml                    # 可选：XcodeGen 工程描述（想用 Xcode IDE 时再生成 .xcodeproj）
├── scripts/
│   ├── build-unsigned-ipa.sh      # macOS 本地构建未签名 IPA（仅需 Xcode 命令行工具）
│   ├── make_icon.py               # 重新生成 1024 图标
│   └── make_webclip.py            # 重新生成 Web Clip 描述文件
├── .github/workflows/build-ipa.yml# GitHub Actions 自动出 IPA
└── dist/Folia-WebClip.mobileconfig# 免签名的过渡方案：主屏幕 Web Clip
```

## 2. 获取 IPA

### 方式 A：GitHub Actions（无需 Mac，推荐）

1. 在 GitHub 新建一个仓库（公开或私有都行）。
2. 把 `FoliaPad/` **里面的内容**推到仓库的 `main` 分支（`FoliaPad/` 本身作为仓库根目录）。
3. 打开仓库的 **Actions → Build unsigned IPA → Run workflow**。
4. 等任务变绿（约 2–5 分钟，脚本只用 Xcode 自带的 `swiftc` / `actool` / `zip`，不装 Homebrew 依赖），在该次运行页面底部 **Artifacts** 下载 `FoliaPad-unsigned-ipa`。
5. 解压得到 `FoliaPad-unsigned.ipa`。

> 工作流固定使用 `runs-on: macos-26-intel`：2026 年 11 月起 GitHub 的 arm64 macOS 池（`macos-latest` / `macos-15` / `macos-26`）容量紧张，任务常排队约 15 分钟后被自动取消；Intel 池（`macos-26-intel` / `macos-15-intel`）可立即接单。`macos-14` 已于 2026-11-02 退役，不要使用。

产物是**未签名 IPA**，交给下一步的签名工具处理。

### 方式 B：有 Mac 时本地构建

```bash
cd FoliaPad
bash scripts/build-unsigned-ipa.sh
# 产物：build/FoliaPad-unsigned.ipa
```

只需要 Xcode 命令行工具，不依赖 XcodeGen / Homebrew。若想用 Xcode IDE 打开工程：`brew install xcodegen && xcodegen generate && open FoliaPad.xcodeproj`，选自己的 Team 可真机运行或 Archive。

## 3. 安装到 iPad mini 7（iPadOS 27）

1. **开启开发者模式**：先用数据线把 iPad 连到电脑并信任，iPad 上「设置 → 隐私与安全性 → 开发者模式」会解锁；打开并按提示重启。
2. **签名并安装**（Windows 电脑即可）：
   - **Sideloadly**：把 `FoliaPad-unsigned.ipa` 拖进去，填 Apple ID（免费账号可用；建议先在 appleid.apple.com 生成 App 专用密码），点 Start。
   - 或 **AltStore / SideStore / Feather / ESign** 等任意 IPA 签名工具。
3. **首次打开**：若提示「未受信任的开发者」，到「设置 → 通用 → VPN 与设备管理」信任对应证书。
4. **有效期**：免费 Apple ID 签名 7 天到期，需要重签；付费开发者账号（$99/年）为 1 年。TrollStore 不适用于 iPadOS 27 这类新系统。第三方签名工具对 iPadOS 27 的支持以其当时版本为准。

> 无法使用 IPA 时的即时替代：把 `dist/Folia-WebClip.mobileconfig` 隔空投送 / 发到 iPad 上打开，到「设置」安装描述文件，主屏幕会出现一个全屏的 Folia Web Clip 图标（无需签名，但本质是网页快捷方式）。

## 4. 使用说明与壳的能力

- **首次启动**弹出服务器地址输入框，默认 `https://folia-ce.cn`（Folia 官方 README 列出的社区演示站）。输入自己的部署地址即可切换。
- **更换服务器**：摇一摇设备，或用三根手指长按屏幕约 0.8 秒；加载失败页上也有「更换服务器地址」按钮。
- 已实现：
  - 后台 / 静音键下继续播放（`AVAudioSession.playback` + `UIBackgroundModes: audio`）
  - 内联播放、免手势自动播放、画中画
  - `target="_blank"` / `window.open` 在当前 WebView 内打开，避免登录流程跳出
  - 原生 `alert` / `confirm` / `prompt` 弹窗桥接
  - 横竖屏、iPad 分屏（Split View）、深色状态栏
  - 加载进度条、失败重试页、WebContent 进程崩溃自动重载
  - 远程 Safari 调试（`isInspectable`，iOS 16.4+）
- 限制（由 WebKit / 网页版本身决定，不是壳能补的）：
  - 本地音乐文件夹导入不可用（依赖 File System Access API，WKWebView 不支持）
  - 不支持 Folium 模组系统（仅桌面 Electron）
  - 锁屏控制 / 锁屏歌词取决于网页自身的 MediaSession 实现程度
  - 音源与登录能力取决于所连接的服务器是否部署了对应后端

## 5. 关于「链接汽水音乐源」

核查到的事实（2026-12）：

- Folia **0.8.3 起不再内置汽水音源**（上游依赖 `qishui-music-api` 已删库）；官方 Web 版自带酷狗、QQ 音乐，网易云靠外部网页音源模块。
- 官方主线保留的汽水方案是模组市场里的 **「汽水音乐（存档版）」`qishui@1.0.2`**，由官方签名、**仅桌面版可用**（Electron 的 Node 入口 + 本机回环代理解密音频），并声明不再维护。
- 其他社区方案（`soda-music` 接本机汽水 PC 客户端、`soda-stage`、`polyphonia` 等）同样都是桌面 Folium 模组或依赖桌面客户端，不能进 iOS。
- 本工程没有把任何汽水相关代码打进 App：网页版的音源由**服务器端**决定，App 只负责加载网页。

因此按你的目标，有三条路：

| 路径 | 能否在 iPad 上听汽水 | 说明 |
| --- | --- | --- |
| A. 桌面版 + 存档版模组 | 否（仅 Windows/macOS/Linux 电脑） | 最稳：装 Folia 0.8.4 桌面版 → 设置 → 模组 → 打开「社区模组」→ 模组市场搜「汽水音乐（存档版）」`qishui@1.0.2` → 启用 → 音源列表选汽水 → 抖音扫码 |
| B. 自部署接入汽水试验代码的 Web 分支 | **试验性，播放未验收** | 社区分支 [`xiangda233/folia-web-edgeone`](https://github.com/xiangda233/folia-web-edgeone) 把汽水试验代码并入了 main。按仓库文档部署到腾讯云 EdgeOne Pages，并设置环境变量 `VITE_FOLIA_QISHUI_PREVIEW=true`、`QISHUI_WEB_PREVIEW=true`、`QISHUI_SESSION_SECRET=<64 位随机十六进制>`。该分支自述：搜索、歌词、二维码登录已验证；**登录后能否在 EdgeOne 供应可播音频尚未验证**。部署完成后在 App 的服务器地址里填你的 EdgeOne 站点地址即可，无需重装 App |
| C. 等待社区网页音源模块 | 未来可能 | 网页版支持 `VITE_FOLIA_WEB_SOURCES` 外部音源模块接口；一旦有人提供汽水模块，部署到你的服务器后，本 App 换个服务器地址就能用 |

路径 B 是第三方实验分支，能否播放取决于汽水账号权益、接口与部署环境；请自行评估合规与稳定性。本工程与 Folia 官方、汽水音乐均无关联。

## 6. 注意事项

- **默认服务器** `https://folia-ce.cn` 是社区演示站，可用性和内容可能随时变化；长期使用建议按官方文档部署自己的 Vercel / Cloudflare / Docker 实例。
- **自建服务器**可以是局域网地址（如 `http://192.168.1.10:18080`）；Info.plist 已放开 Web 内容的 ATS 与本地网络，首次访问局域网会弹本地网络权限。
- **后台播放**若被系统中断，检查低电量模式与后台 App 刷新；网络类音源切到后台时若暂停，多为浏览器媒体会话限制。
- **许可证**：Folia 采用 AGPL-3.0；本壳工程仅为个人侧载使用准备，若再分发请自行确认合规；在线音乐内容的版权与各平台条款由使用者自行负责。

## 7. 常见自定义

| 想改什么 | 改哪里 |
| --- | --- |
| Bundle ID / 版本号 | `project.yml` 的 `PRODUCT_BUNDLE_IDENTIFIER`、`MARKETING_VERSION` |
| 默认服务器地址 | `FoliaPad/ServerConfig.swift` 的 `fallbackURLString` |
| App 图标 | 改 `scripts/make_icon.py` 后 `python scripts/make_icon.py` |
| Web Clip 指向的网址 | `scripts/make_webclip.py` 的 `TARGET_URL` 后重新运行 |
| 最低系统版本 | `project.yml` 的 `deploymentTarget.iOS`（当前 16.0，兼容 iPad mini 7 与 iPadOS 27） |
