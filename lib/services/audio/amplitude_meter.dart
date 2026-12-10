import 'dart:math' as math;
import 'dart:typed_data';

/// 实时麦克风 PCM 16-bit 分贝计算与 30 根动态声波条高度生成器
/// 几何范围严格对齐 specs/voxtrace_ui.html:397-411, 1244-1255 (30 根，8px..62px，暂停 6px)
class AmplitudeMeter {
  AmplitudeMeter({this.barCount = 30});

  final int barCount;
  final math.Random _jitter = math.Random();
  final List<double> _history = <double>[];

  static List<double> pausedBars({int count = 30}) =>
      List<double>.filled(count, 6.0);

  static List<double> idleBars({int count = 30}) =>
      List<double>.filled(count, 8.0);

  /// 计算 16-bit Little-Endian PCM 块的归一化振幅 [0.0 .. 1.0]
  double computeNormalizedLevel(Uint8List pcm16LeBytes) {
    if (pcm16LeBytes.length < 2) {
      return 0.0;
    }
    final int sampleCount = pcm16LeBytes.length ~/ 2;
    final ByteData bd = ByteData.sublistView(pcm16LeBytes);
    double sumSquares = 0.0;
    // 抽样步长 2 兼顾高精度与极低 CPU 开销
    int counted = 0;
    for (int i = 0; i < sampleCount; i += 2) {
      final int sample = bd.getInt16(i * 2, Endian.little);
      final double norm = sample / 32768.0;
      sumSquares += norm * norm;
      counted++;
    }
    if (counted == 0) {
      return 0.0;
    }
    final double rms = math.sqrt(sumSquares / counted);
    if (rms <= 1e-5) {
      return 0.0;
    }
    // 映射 [-48 dBFS .. -3 dBFS] -> [0.0 .. 1.0]
    final double db = 20.0 * (math.log(rms) / math.ln10);
    return ((db + 48.0) / 45.0).clamp(0.0, 1.0);
  }

  /// 输入最新 PCM 块，输出 30 根声波条的像素高度数组 [8.0 .. 62.0]
  List<double> nextBarHeights(Uint8List pcm16LeBytes) {
    final double level = computeNormalizedLevel(pcm16LeBytes);
    _history.add(level);
    if (_history.length > barCount) {
      _history.removeAt(0);
    }

    final double mid = (barCount - 1) / 2.0;
    return List<double>.generate(barCount, (int idx) {
      final double centerBoost =
          (1.0 - (idx - mid).abs() / (mid + 1.5)).clamp(0.25, 1.0);
      final int histIdx =
          (_history.length - 1 - (idx - mid).abs().round()).clamp(
        0,
        math.max(0, _history.length - 1),
      );
      final double baseLevel = _history.isEmpty ? 0.0 : _history[histIdx];
      final double organicJitter = 0.78 + _jitter.nextDouble() * 0.36;
      final double height =
          8.0 + (54.0 * baseLevel * centerBoost * organicJitter);
      return height.clamp(8.0, 62.0);
    });
  }

  void reset() {
    _history.clear();
  }
}
