import '../../models/transcript_segment.dart';

/// 离线语音识别引擎抽象接口（严格对齐 specs/voxtrace.md §2.1）
abstract class AsrEngine {
  Future<bool> isModelReady();

  Future<void> loadModel(String modelDirPath);

  /// 实时流式片段识别（录音中接收 16kHz 16-bit Mono PCM 字节流）
  Stream<String> transcribeStream(Stream<List<int>> pcm16kStream);

  /// 实时流式带时间戳片段识别（默认兼容封装 transcribeStream，真实引擎可输出精确起始秒数）
  Stream<TranscriptSegment> transcribeSegmentStream(
    Stream<List<int>> pcm16kStream, {
    required String memoId,
  }) {
    final Stopwatch watch = Stopwatch()..start();
    int order = 0;
    return transcribeStream(pcm16kStream).map((String text) {
      final double sec = (watch.elapsedMilliseconds / 1000.0).clamp(1.0, 86400.0);
      return TranscriptSegment(
        memoId: memoId,
        startSec: sec,
        text: text,
        sortOrder: order++,
      );
    });
  }

  /// 离线音频文件整段转写（录音结束补跑或本地导入）
  Future<List<TranscriptSegment>> transcribeFile(String audioFilePath);

  Future<void> dispose();
}
