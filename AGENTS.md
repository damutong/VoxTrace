# AGENTS.md — 聆微 (VoxTrace)

> **定位**：轻量极简、100% 本地离线的移动端语音转文字（ASR）开源工具（Flutter · Android 优先，MIT License）。  
> **Slogan**：聆微语迹，留住每一句转瞬即逝的想法  
> **本地参考源**（若存在）：详细规格见 `specs/voxtrace.md`，1:1 交互与视觉验收基准见 `specs/voxtrace_ui.html`（规格书中旧称 `offscribe_prototype.html` 即指该文件）。

---

## 1. 核心红线与产品约束（不可违背）

1. **100% 本地离线与零隐私上传**：
   - 录音文件、SQLite 元数据与转写文本**全程仅存储于本机**，严禁接入任何云端 ASR、统计埋点或后台上报请求。
   - `INTERNET` 权限**仅限**首次按需拉取离线语音模型文件（约 290MB），模型校验就绪后必须在飞行模式下完整可用。
2. **APK 轻量化（20MB–30MB 内）**：
   - **严禁**将 290MB 模型权重打包进 APK `assets/`。
   - Release 构建优先启用 `--split-per-abi`（主推 `arm64-v8a`）。
   - 模型在首次启动时引导下载至 `getApplicationSupportDirectory()/models/asr_int4/`，先写入 `.tmp` 临时文件，支持 HTTP `Range` 断点续传，**SHA-256 校验通过后**原子重命名生效。
3. **真实会议防翻车（后台与锁屏保活）**：
   - 录音期间必须启动 Android Foreground Service（`microphone` 类型）并展示常驻通知，确保锁屏或切后台 2 小时不断录。
   - 支持防息屏开关（`WakeLock`）及导入本地音频（`.m4a` / `.mp3` / `.wav` / `.aac`）离线批量转写。
4. **推理线程隔离**：
   - ONNX 离线推理（4-bit INT4 量化模型）**必须**运行在独立 Dart `Isolate` 中，严禁阻塞 Flutter UI 主线程。

---

## 2. 技术栈与目录结构

### 2.1 技术选型
- **框架 & 状态管理**：Flutter 3.x (Dart) + `flutter_riverpod`
- **本地存储**：`sqflite` + `path` + `path_provider`
- **录音 & 前台保活 & 常亮**：`record` + `flutter_foreground_task` + `wakelock_plus`
- **音频回放**：`just_audio`（拖拽进度、点击时间戳跳转、`1.0x / 1.5x / 2.0x` 倍速）
- **离线 ASR 推理**：`onnxruntime` 或 `sherpa_onnx` + Dart `Isolate`
- **模型下载 & 校验**：`dio`（`Range` 断点续传 + 进度/网速回调）+ `crypto`（SHA-256）
  - 主源：ModelScope（魔搭社区国内直连）
  - 备源：Cloudflare R2 / Hugging Face 镜像（主源 >10s 超时或非 `200/206` 自动或提示切换）
- **导入 & 分享导出**：`file_picker` + `share_plus`

### 2.2 核心抽象边界 (`AsrEngine`)
MVP 阶段先通过接口解耦，允许用 Mock 引擎跑通 UI 与录音/数据库全链路后再替换真实 ONNX 引擎：

```dart
abstract class AsrEngine {
  Future<bool> isModelReady();
  Future<void> loadModel(String modelDirPath);
  Stream<String> transcribeStream(Stream<List<int>> pcm16kStream);
  Future<List<TranscriptSegment>> transcribeFile(String audioFilePath);
  Future<void> dispose();
}
```

### 2.3 目标目录结构
```text
lib/
├── main.dart
├── theme/        # 严格映射 Design Tokens 的浅色/深色 ThemeData
├── models/       # Memo & TranscriptSegment 数据模型
├── data/         # SQLite Repository & ModelDownloader (Dio + SHA-256)
├── services/     # AudioRecorderService, AudioPlayerService, AsrEngine
└── ui/
    ├── onboarding/   # 首次无模型引导与节点下载页
    ├── home/         # 首页记录列表与底部毛玻璃 Floating Dock
    ├── recording/    # 录音专注页与 30 根实时声波条
    ├── detail/       # 结果页、极简播放器与段落内联编辑
    └── sheets/       # 模型管理 / 关于开源 / 转发抽屉
```

---

## 3. 视觉设计系统 (Braun 工业风 + Apple 语音备忘录暖灰极简)

> **拒绝默认 Material 蓝紫配色与厚重阴影**；采用暖纸白/深炭黑底色、`1px` 极细描边，全屏唯一高饱和视觉焦点为**朱砂红 (`accent`)**。

### 3.1 颜色 Tokens
| Token | Light（默认） | Dark | 用途 |
| :--- | :--- | :--- | :--- |
| `bgApp` | `#F7F7F5` | `#111113` | 全局页面背景 |
| `bgCard` | `#FFFFFF` | `#1C1C1F` | 卡片、底部抽屉背景 |
| `borderCard` | `#EAEAE6` | `#2A2A2E` | `1px` 极细边框（替代阴影） |
| `textPrimary` | `#18181B` | `#F4F4F5` | 标题与正文 |
| `textSecondary` | `#71717A` | `#A1A1AA` | Slogan、副标题、摘要预览 |
| `textTertiary` | `#A1A1AA` | `#63636B` | 时间戳、字数、辅助信息 |
| `accent` | `#E5484D` | `#FF5257` | **唯一高光色**：录音主钮、声波条、进度高亮 |
| `privacyText` | `#10B981` | `#34D399` | 「本地引擎就绪 / 0 上传」状态文字与勾选 |
| `privacyBg` | `#ECFDF5` | `rgba(52,211,153,0.15)` | 隐私就绪胶囊底色 |
| `warnText` | `#D97706` | `#FBBF24` | 「未下载模型 · 去下载」警告文字 |
| `warnBg` | `rgba(245,158,11,0.14)` | `rgba(245,158,11,0.18)` | 未就绪胶囊底色 |
| `btnContrastBg` | `#18181B` | `#F4F4F5` | 主操作胶囊按钮底色 |
| `btnContrastText` | `#FFFFFF` | `#111113` | 主操作胶囊按钮文字 |

### 3.2 排版与几何规范
- **正文**：系统无衬线字体（PingFang SC / Noto Sans SC），行高 `1.65–1.7`。
- **强制等宽数字（Monospace + `FontFeature.tabularFigures()`）**：所有计时器（`00:12:08`）、段落时间戳（`00:45`）、时长、下载进度/网速（`16.4 MB/s`）、字数统计、版本号必须启用等宽数字，杜绝跳动。
- **圆角与边距**：卡片圆角 `16px`；底部抽屉顶部圆角 `24px`；按钮与悬浮坞 `999px` 全胶囊；页面水平边距统一 `20px`。

---

## 4. 页面与交互契约

1. **`OnboardingScreen`（无模型引导页）**：
   - 模型缺失或校验失败时展示：硬件铭牌风规格卡（`290 MB · INT4` + 三项离线承诺）、双下载源切换（魔搭 / R2·HF）、展开式 `4px` 进度条（百分比、已下 MB、实时网速）、主按钮「下载离线语音引擎（290MB）」与次按钮「先逛逛，稍后下载」。
   - 若跳过进入首页，顶部胶囊呈琥珀色「未下载模型 · 去下载」，点击录音或导入时拦截并跳回引导页。
2. **`HomeScreen`（首页）**：
   - 顶栏：品牌名 + Slogan + 右侧引擎状态胶囊（点击打开模型状态抽屉）。
   - 列表：按时间倒序卡片（状态点、单行标题、等宽时长、2 行摘要、日期与段落数），支持左滑确认删除。
   - 底部居中毛玻璃悬浮坞（Floating Dock）：左「导入」、中 `64px` 朱砂红圆形录音钮、右「关于」。
3. **`RecordingScreen`（录音专注页）**：
   - 自底向上全屏滑入；顶栏居中 `🔒 离线处理中 · 锁屏不断录` 胶囊 + 右上防息屏开关。
   - 中部：呼吸红点状态、`48px` 等宽计时器、30 根绑定麦克风实时分贝的圆角朱砂红声波条、上下渐隐实时转写字幕滚动区。
   - 底部：左圆形「暂停/继续」，右高对比胶囊「完成并转写」（停止前台服务并跳结果页）。
4. **`DetailScreen`（转写结果页）**：
   - 顶栏：返回、可内联编辑标题、快捷分享按钮。
   - 播放器：播放/暂停、进度拖拽、当前/总时长等宽数字、`1.0x / 1.5x / 2.0x` 倍速胶囊。
   - 段落区：点击等宽时间戳跳转音频并高亮当前段；点击正文直接内联改错字，失焦自动写入 SQLite。
   - 底栏三按钮：「转发」（开抽屉）、「复制全文」（绿勾 + 触觉反馈）、「导出」（保存 `[标题].md`）。
5. **三大底部抽屉 (`Sheets`)**：
   - `ShareBottomSheet`：实时字数统计 + 双格式分段切换（`仅纯文本` / `带时间戳 Markdown`）+ 目标应用网格（微信、飞书、钉钉、Notion、备忘录、系统分享）。
   - `ModelBottomSheet`：查看 `INT4 量化` 状态、校验/重下进度。
   - `AboutBottomSheet`：版本与 MIT 开源仓库地址、`0 联网权限` 标签、创作者公众号复制入口。

---

## 5. 数据模型与 Android 权限

### 5.1 SQLite 表结构
- `memos`: `id (TEXT PK)`, `title (TEXT)`, `created_at (INTEGER ms)`, `duration_sec (INTEGER)`, `audio_path (TEXT)`, `source_type ('record'|'import')`, `status ('done'|'transcribing'|'failed')`
- `transcript_segments`: `id (INTEGER PK AUTOINCREMENT)`, `memo_id (TEXT FK ON DELETE CASCADE)`, `start_sec (REAL)`, `text (TEXT)`, `sort_order (INTEGER)`

### 5.2 Android 必配权限 (`AndroidManifest.xml`)
- `RECORD_AUDIO`
- `FOREGROUND_SERVICE` + `FOREGROUND_SERVICE_MICROPHONE`（Android 14+ 后台录音必需）
- `POST_NOTIFICATIONS`（Android 13+ 常驻通知）
- `WAKE_LOCK`
- `INTERNET`（仅模型下载器允许调用）

---

## 6. 分阶段开发里程碑

1. **Phase 1 — 脚手架与 1:1 UI 还原**：初始化 Flutter 工程，按原型完整实现浅/深色 `ThemeData`、4 大页面与 3 个抽屉，基于 Mock 数据跑通交互与动效。
2. **Phase 2 — 本地持久化与后台录音/回放**：打通 `sqflite`、`record`、`flutter_foreground_task`、`just_audio`、`wakelock_plus`、`file_picker`；通过「飞行模式 + 锁屏录音 5 分钟 + 时间戳跳转倍速回放」真机验收。
3. **Phase 3 — 模型下载器与分享导出**：完成双源断点续传 + SHA-256 校验下载器，以及双格式分享和 `.md` 文件导出。
4. **Phase 4 — 离线 ONNX 引擎集成与瘦身打包**：在 `Isolate` 内接入 290MB INT4 模型流式与文件转写，输出 `<30MB` 的 `arm64-v8a` Release APK。
