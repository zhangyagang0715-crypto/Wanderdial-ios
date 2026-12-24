# 世界之声 · WanderDial iOS

原生 SwiftUI 复刻版，功能对应网页播放器：发现电台（搜索、地区与分类筛选、分页加载）、播放器（上一台/下一台、播放/停止、多线路自动切换与手动选源、随机收听、睡眠定时）、我的收藏、最近收听（仅成功播放后记录）、自建电台（添加地址、导入 M3U/M3U8、移除）、中英双语、后台播放与锁屏控制。

电台目录来自 [Radio Browser](https://www.radio-browser.info) 公开社区数据，播放源归各电台所有，仅供个人收听。收藏、最近与自建电台只保存在本机。

## 用云端 Mac 编译 IPA（推荐，无需 Mac）

1. 在 GitHub 新建一个仓库，把本文件夹全部内容推送上去（注意 `.github/workflows/build-ipa.yml` 要一起推）。
2. 打开仓库的 **Actions** 页，点 **Build IPA (unsigned)**，再点 **Run workflow**。
3. 等流程跑完（会先在模拟器上跑单元测试，再编译打包），在运行结果页底部下载 **WanderDial-unsigned-ipa**，解压得到 `WanderDial-unsigned.ipa`。
4. 这个 IPA 未签名，iPhone 不能直接安装。用你自己的 Apple ID 签名后侧载：
   - Windows / Mac：用 Sideloadly 或 AltStore，登录你的 Apple ID，选择 IPA 和你的 iPhone 安装。
   - 免费 Apple ID 签名的 app 7 天后过期，需要重新签名安装；付费开发者账号（99 美元/年）有效期 1 年。
   - 首次打开若提示不受信任，在 iPhone「设置 → 通用 → VPN 与设备管理」里信任你的开发者证书。

## 有 Mac 时本地运行

```bash
brew install xcodegen
xcodegen generate
open WanderDial.xcodeproj
```

在 Xcode 里选中 WanderDial target，把 Signing & Capabilities 的 Team 改成你的 Apple ID，连接 iPhone 后点运行即可。Bundle ID 默认 `com.yagang.wanderdial`，如与已有 app 冲突可自行修改 `project.yml` 后重新生成。

## 工程结构

- `project.yml`：XcodeGen 工程定义，生成 `WanderDial.xcodeproj`
- `WanderDial/`：SwiftUI 源码（Models / Services / Player / Views）
- `WanderDialTests/`：单元测试（线路合并、M3U 解析、分类等）
- `.github/workflows/build-ipa.yml`：云端 Mac 测试 + 编译 + 打包未签名 IPA

## 说明

- 部分电台源站限制地区或格式，个别台可能播不了，换一条线路或换个台试试。
- 本项目为个人学习复刻，未使用原网站的代码与素材；原项目未指定开源许可证，如需公开发布请先取得原作者授权，并核对电台与商标权利。

<!-- build trigger 2026-12-24 -->
<!-- build trigger 2 2026-12-24 -->
<!-- build trigger 3 2026-12-24 -->
<!-- build trigger 4 2026-12-24 -->
<!-- build trigger 5 2026-12-24 -->

<!-- build trigger 6 2026-12-24 -->

<!-- build trigger 7 2026-12-24 -->

<!-- build trigger 8 2026-12-24 -->

<!-- build trigger 9 2026-12-24 -->

<!-- build trigger 10 2026-12-24 -->

<!-- build trigger 11 2026-12-24 -->

<!-- build trigger 12 2026-12-24 -->

<!-- build trigger 13 2026-12-24 -->

## App 图标

WanderDial 2.0 使用复古木质收音机图标。图标主文件位于 `WanderDial/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png`，并通过 `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` 配置给 iOS 应用目标。
