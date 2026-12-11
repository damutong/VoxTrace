# 聆微 (VoxTrace)

> **聆微语迹，留住每一句转瞬即逝的想法**  
> **轻量极简、100% 本地离线的移动端语音转文字（ASR）开源工具（Flutter · Android & iOS · MIT License）。**

[![Build & Release Mobile Packages](https://github.com/damutong/VoxTrace/actions/workflows/release.yml/badge.svg)](https://github.com/damutong/VoxTrace/actions/workflows/release.yml)
[![Latest Release](https://img.shields.io/github/v/release/damutong/VoxTrace?label=APK%20%2F%20IPA&color=E5484D)](https://github.com/damutong/VoxTrace/releases/latest)

> **安装包直接下载**：前往 [**GitHub Releases**](https://github.com/damutong/VoxTrace/releases/latest)
> - **Android（64 位直装）**：下载 `VoxTrace-v*-arm64-v8a.apk`（约 `23.7 MB`）直接安装。
> - **iOS（免越狱免费自签）**：下载 `VoxTrace-v*-ios-unsigned.ipa`，在 Windows 或 macOS 上通过 **Sideloadly** / **AltStore** 使用个人免费 Apple ID 签名安装至 iPhone（详见下方 iOS 安装说明）。

---

## 真机演示与界面预览

### 真机离线转写实录

https://github.com/user-attachments/assets/25d59127-807f-446f-85bb-83a8928d8e6c

### 核心页面截图

| 离线引擎引导页 | 首页与悬浮操作坞 | 紧凑 SRT 审阅结果页 | 分享与直存导出抽屉 | 关于与外观切换 |
| :---: | :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/01_onboarding.png" width="172" alt="首次无模型引导页" /> | <img src="docs/screenshots/02_home.png" width="172" alt="首页与毛玻璃悬浮坞" /> | <img src="docs/screenshots/03_detail_srt.png" width="172" alt="紧凑 SRT 转写结果页" /> | <img src="docs/screenshots/04_share_export.png" width="172" alt="分享与导出抽屉" /> | <img src="docs/screenshots/05_about_sheet.png" width="172" alt="关于与外观模式切换" /> |

---

## 核心特性

- **100% 本地离线 · 0 云端上传**：录音文件、SQLite 元数据与转写文字**全程仅保存在手机本机**；`INTERNET` 权限仅限首次按需拉取离线语音模型（全仓仅 `lib/data/model_downloader.dart` 含网络下载逻辑），模型就绪后可在**飞行模式**下永久免费使用。
- **安装包轻量化（实测 `~23.7 MB`）**：APK 本体绝不打包大模型权重；首次启动支持 **ModelScope 魔搭国内高速源 / 全球备用源**双节点切换、HTTP `Range` 断点续传与 `O(1)` 内存流式 `SHA-256` 完整性校验。
- **会议锁屏不断录 + 断电自愈**：基于 Android `microphone` 类型前台服务常驻通知保活 + 防息屏常亮开关（`WakeLock`）；采用 `16kHz 16-bit` 单声道 WAV 周期刷头机制，即便手机意外没电关机，下次冷启动也能自动修复 WAV 文件头并恢复已落盘的转写段落。
- **零体积膨胀本地音频导入**：通过 Android 原生 `MediaExtractor` + `MediaCodec` 将手机中的 `.m4a` / `.mp3` / `.aac` / `.wav` 解码重采样为 `16kHz` 单声道音频，交由独立 Dart `Isolate` 后台离线批量转写（0 额外编解码库体积，绝不阻塞 UI 帧率）。
- **Braun 工业风与淡雅耳廓视觉**：暖纸白（默认）/ 深炭黑双主题、`1px` 极细描边、耳廓微声波品牌徽标，全屏唯一高光色留给朱砂红录音主钮与动态声波，所有计时器、时间戳、网速、字数强制启用 `tabularFigures` 等宽数字。
- **紧凑 SRT 审阅与多格式流转**：左侧等宽时间戳与右侧正文同行紧凑排布，支持点击时间戳秒跳播放、`1.0x / 1.5x / 2.0x` 倍速切换、直接点击标题/正文内联改错字自动落库，以及 **纯文本 / Markdown / SRT 字幕**三格式一键直存手机 `Download/VoxTrace/` 或跨应用转发。

---

## 使用方法（User Guide）

### 1. 首次启动与下载本地语音引擎
1. 首次安装打开 **聆微**，应用自动进入「本地离线语音引擎」引导页。
2. 选择下载节点：国内网络推荐默认的 **「国内高速源（ModelScope 魔搭）」**；海外或连接受限时可切换 **「全球备用源（Cloudflare R2 / HF）」**（下载过程中若主节点超时，下载器也会自动无缝切换至备用节点续传）。
3. 点击 **「下载离线语音引擎」**，面板实时展示下载百分比、已下载 MB 与平滑网速；若中途网络断开，已下载分片会保留在本地，重新点击即可从断点续传。
4. 下载完成并通过 `SHA-256` 校验后自动进入首页，右上角状态胶囊变为绿色 **「本地引擎就绪」**。此后即可**开启手机飞行模式**离线使用。
   - *注：若点击「先逛逛，稍后下载」，可正常浏览已有转写记录；点击录音或导入时会自动提示跳回引导页完成引擎下载。*

### 2. 实时离线录音与锁屏后台保活
1. 在首页底部毛玻璃悬浮操作坞点击中央 **`64px` 朱砂红麦克风按钮**（首次使用请允许麦克风与通知栏权限）。
2. 进入录音专注页后：
   - **实时声波与离线字幕**：中部 `30` 根朱砂红声波条随说话音量实时跳动，下方渐隐滚动区随语音停顿实时离线生成文字段落并增量写入本地数据库。
   - **防息屏开关**：点击右上角 **太阳图标**（点亮为朱砂红）可保持屏幕常亮，方便开会时随时扫视实时字幕。
   - **锁屏不断录**：直接按电源键锁屏或切到其他应用，系统通知栏会常驻显示 `聆微正在本地离线录音` 持续采集。
   - **暂停 / 完成**：左下角圆钮可随时暂停/继续；点击右下角 **「完成并转写」** 立即封存音频并自动跳转至结果页。
   - *国产系统长会议提示（小米澎湃 OS / MIUI / 华为 / ColorOS）*：若需锁屏连续录音 1 小时以上，建议在系统「应用信息 → 省电策略」中将 **聆微** 设为 **「无限制」**。

### 3. 导入手机本地录音离线转写
1. 在首页悬浮操作坞点击左侧 **「导入」**。
2. 选择手机本地的 `.m4a`、`.mp3`、`.wav` 或 `.aac` 音频文件。
3. 应用会将原音频拷贝至本地安全目录供高音质回放，并在后台离线解码与批量分段转写，完成后自动生成转写卡片。

### 4. 紧凑 SRT 审阅、倍速回放与内联改错字
1. 在首页点击任意卡片进入转写结果页：
   - **极简播放器**：支持点击或左右拖拽 `6px` 进度条，点击右侧胶囊可在 `1.0x` → `1.5x` → `2.0x` 倍速间循环切换。
   - **时间戳联动跳转**：点击任意段落左侧的等宽时间戳（如 `00:45`），音频立即跳转至对应秒数；播放过程中也会自动高亮当前正在朗读的段落。
   - **直接改错字 / 改标题**：直接点击顶部标题或任意段落正文即可内联编辑修正错别字，停止输入或收起键盘后自动写入本地 SQLite，无需手动点保存。

### 5. 复制全文、导出文件（`.md` / `.srt` / `.txt`）与应用转发
- **复制全文**：点击结果页底栏左侧 **「复制全文」**，一键将标题与纯文本正文复制到剪贴板（带轻触觉反馈与绿勾状态提示）。
- **分享与导出**：点击结果页底栏右侧 **「分享与导出」** 打开统一抽屉：
  1. 在顶部分段开关选择输出格式：**`纯文本`**、**`Markdown`**（带时间戳列表）或 **`SRT 字幕`**（标准 `HH:MM:SS,mmm --> HH:MM:SS,mmm` 字幕时间轴），右上角实时计算总字数。
  2. **直存手机本地文件**：点击黑色主按钮，Android 端将直接写入公共存储 `Download/VoxTrace/` 目录；iOS 端将写入 **「文件」App → 我的 iPhone → 聆微 → VoxTrace** 目录（均无需重复弹出分享面板）。
  3. **跨应用快捷转发**：点击下方应用网格（微信、飞书、钉钉、Notion、备忘录、系统分享），自动按所选格式复制兜底并唤起系统分享发送给对应 App。

### 6. 主题外观切换、模型重校验与记录删除
- **切换浅色 / 深色模式**：点击首页悬浮坞右侧 **「关于」**，点击 **「暖纸白极简模式 / 深炭黑工业模式」** 卡片即可即时切换。
- **手动复检模型完整性**：点击首页右上角绿色 **「本地引擎就绪」** 胶囊，可随时对本地模型文件执行全量 `SHA-256` 完整性核验。
- **删除本地记录**：在首页将任意记录卡片**向左滑动**并确认，即可从本地 SQLite 级联移除该记录及对应的物理录音文件。

---

## iOS 版本安装说明（无 Mac / 免费 Apple ID 自签方案）

仓库通过 GitHub Actions `macos-latest` 自动构建未签名的 `VoxTrace-v*-ios-unsigned.ipa`（支持 iOS 13.0+，已开启 `UIBackgroundModes: audio` 锁屏后台录音与「文件」App 导出共享）：

1. 在电脑（Windows 或 macOS）安装免费自签工具 [**Sideloadly**](https://sideloadly.io/)（Windows 需同时安装官方非商店版 iTunes 与 iCloud 驱动）或 [**AltStore**](https://altstore.io/)。
2. 从 [**GitHub Releases**](https://github.com/damutong/VoxTrace/releases/latest)（或 `dev` 分支 GitHub Actions 构建产物的 `ios-unsigned-ipa`）下载 `VoxTrace-v*-ios-unsigned.ipa`。
3. 用数据线将 iPhone 连接电脑并在手机上点击「信任此电脑」，打开 Sideloadly：
   - 拖入 `VoxTrace-v*-ios-unsigned.ipa`；
   - 输入你的个人 Apple ID 账号点击 **Start** 完成自动签名与安装。
4. 首次安装在 iPhone 上打开：
   - 进入 **设置 → 通用 → VPN 与设备管理**，点击你的 Apple ID 开发者证书并选择 **「信任」**；
   - iOS 16+ 若提示需开启开发者模式，进入 **设置 → 隐私与安全性 → 开发者模式** 开启并重启即可。
   - *(注：Apple 免费个人证书有效期为 7 天，到期后用 Sideloadly / AltStore 原地覆盖重签即可，本地 SQLite 纪要、录音与已下载的 290MB 离线语音模型均完整保留不会丢失。)*

---

## 本地开发与编译构建

### 环境要求
- Flutter `>= 3.35.0`（Dart `^3.9.0`）
- Android SDK `compileSdk 35+` / `minSdk 24`（Android 7.0 – Android 16+）

### 常用命令

```bash
# 1. 拉取依赖
flutter pub get

# 2. 代码静态检查
flutter analyze

# 3. 运行全套单元与组件测试（SQLite FFI / WAV 断电修头 / 206 断点续传 / SRT 排版 / UI 拦截）
flutter test

# 4. 连接真机或模拟器调试运行
flutter run

# 5. 构建瘦身版 Android arm64-v8a Release 安装包（< 30MB）
flutter build apk --release --split-per-abi --tree-shake-icons --target-platform android-arm64

# 6. 构建 iOS 未签名 Release 应用包（需 macOS + Xcode 环境，或交由 GitHub Actions 自动构建）
flutter build ios --release --no-codesign --tree-shake-icons
```

构建产物位于：`build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`。

---

## 开源协议

本项目采用 [MIT License](LICENSE) 开源协议，源代码完全公开透明，欢迎自行审计、编译与提交 PR。
