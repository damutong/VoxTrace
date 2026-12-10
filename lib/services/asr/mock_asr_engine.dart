import 'dart:async';

import '../../models/memo.dart';
import '../../models/transcript_segment.dart';
import 'asr_engine.dart';

/// 高拟真离线 Mock 引擎（用于无模型测试、UI 联调及示例数据初始化）
/// 语料 1:1 取自 specs/voxtrace_ui.html:1068-1115
class MockAsrEngine extends AsrEngine {
  MockAsrEngine({bool initialReady = true}) : _ready = initialReady;

  bool _ready;

  static const List<String> livePhrases = <String>[
    '好的，现在我们开启了飞行模式，测试一下完全断网情况下的本地识别效果。',
    '可以看到手机不联网、不上传任何音频到服务器，文字依然在本地实时蹦出来。',
    '开会时直接锁屏放桌上也没关系，前台服务保活可以保证两小时不断录。',
    '散会后一键复制全文，或者直接导出 Markdown 发到知识库里整理纪要。',
    '这套 290MB 的轻量化引擎只需要首次下载一次，之后永久免费使用。',
  ];

  void setReady(bool ready) {
    _ready = ready;
  }

  @override
  Future<bool> isModelReady() async => _ready;

  @override
  Future<void> loadModel(String modelDirPath) async {
    _ready = true;
  }

  @override
  Stream<String> transcribeStream(Stream<List<int>> pcm16kStream) async* {
    int index = 0;
    int accumulatedBytes = 0;
    // 16kHz 16-bit mono = 32,000 bytes/sec; ~3.2s 出一段与原型节奏一致
    const int bytesPerPhrase = 32000 * 3;
    await for (final List<int> chunk in pcm16kStream) {
      accumulatedBytes += chunk.length;
      if (accumulatedBytes >= bytesPerPhrase) {
        accumulatedBytes = 0;
        yield livePhrases[index % livePhrases.length];
        index++;
      }
    }
  }

  @override
  Future<List<TranscriptSegment>> transcribeFile(String audioFilePath) async {
    await Future<void>.delayed(const Duration(milliseconds: 350));
    return const <TranscriptSegment>[
      TranscriptSegment(
        memoId: '',
        startSec: 4,
        text: '这是从手机本地导入并在本机完全离线转写生成的语音段落。',
        sortOrder: 0,
      ),
      TranscriptSegment(
        memoId: '',
        startSec: 26,
        text: '全程未消耗任何网络流量，音频与文本均保存在本地 SQLite 数据库中。',
        sortOrder: 1,
      ),
    ];
  }

  @override
  Future<void> dispose() async {}

  /// 原型内置的 3 条演示会议纪要（用于首次空库开箱体验，可随时左滑删除）
  static List<Memo> buildDemoMemos({int? nowMs}) {
    final int base = nowMs ?? DateTime.now().millisecondsSinceEpoch;
    return <Memo>[
      Memo(
        id: 'demo-memo-1',
        title: 'Q4 产品复盘周会',
        createdAtMs: base - 1000 * 60 * 45,
        durationSec: 1842,
        audioPath: '',
        sourceType: MemoSourceType.record,
        status: MemoStatus.done,
        segments: const <TranscriptSegment>[
          TranscriptSegment(
            memoId: 'demo-memo-1',
            startSec: 8,
            text: '大家下午好，今天主要复盘一下第四季度的留存数据，重点看新用户的首周转化。',
            sortOrder: 0,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-1',
            startSec: 45,
            text: '从后台看，移动端用户打开工具后，如果超过 30 秒还没出结果，流失率会直接飙升到 60% 以上。',
            sortOrder: 1,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-1',
            startSec: 112,
            text: '所以我们下个版本的核心目标就一个：把首次引导和离线加载进度做透明，让用户明确知道只需等一次。',
            sortOrder: 2,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-1',
            startSec: 198,
            text: '另外关于隐私合规这块，很多企业客户明确提出录音不能上传云端，纯本地离线方案正好是我们的差异化卖点。',
            sortOrder: 3,
          ),
        ],
      ),
      Memo(
        id: 'demo-memo-2',
        title: '与设计师沟通极简 UI 方案',
        createdAtMs: base - 1000 * 60 * 60 * 22,
        durationSec: 745,
        audioPath: '',
        sourceType: MemoSourceType.record,
        status: MemoStatus.done,
        segments: const <TranscriptSegment>[
          TranscriptSegment(
            memoId: 'demo-memo-2',
            startSec: 5,
            text: '整体视觉我们不要做成传统开源软件那种蓝白程序员风格，参考博朗硬件和苹果语音备忘录。',
            sortOrder: 0,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-2',
            startSec: 38,
            text: '底色用暖纸白，卡片用 1 像素极细描边代替厚重阴影。全屏只把朱砂红留给录音按钮和声波，这样视觉焦点绝对唯一。',
            sortOrder: 1,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-2',
            startSec: 92,
            text: '数字部分非常关键：计时器、时间戳和文件大小全部强制用等宽字体，精密仪器的感觉一下就出来了。',
            sortOrder: 2,
          ),
        ],
      ),
      Memo(
        id: 'demo-memo-3',
        title: '地铁上的选题灵感随记',
        createdAtMs: base - 1000 * 60 * 60 * 52,
        durationSec: 168,
        audioPath: '',
        sourceType: MemoSourceType.record,
        status: MemoStatus.done,
        segments: const <TranscriptSegment>[
          TranscriptSegment(
            memoId: 'demo-memo-3',
            startSec: 3,
            text: '刚刷到一条很有意思的思路：普通人根本不关心什么大模型参数，他们只关心开会录音转文字能不能免费、别泄密。',
            sortOrder: 0,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-3',
            startSec: 34,
            text: '下期短视频可以直接在画面里演示开启飞行模式，手机锁屏放在会议桌上，散会后直接看完整文字纪要。',
            sortOrder: 1,
          ),
          TranscriptSegment(
            memoId: 'demo-memo-3',
            startSec: 78,
            text: '结尾顺带提一句苹果用户如果想要的话评论区扣 1，这样既照顾了受众，又能把互动率拉起来。',
            sortOrder: 2,
          ),
        ],
      ),
    ];
  }
}
