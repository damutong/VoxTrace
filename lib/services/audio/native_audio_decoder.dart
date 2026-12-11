import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';

/// 零 APK 体积膨胀的原生音频解码桥接（Android MediaExtractor + MediaCodec）
/// 将导入的 .m4a / .mp3 / .aac / 非标 .wav 解码并重采样为 16kHz 单声道 16-bit PCM WAV
class NativeAudioDecoder {
  const NativeAudioDecoder();

  static const MethodChannel _channel =
      MethodChannel('com.voxtrace.app/audio_decoder');

  /// 若输入本身已是 16kHz 单声道 16-bit PCM WAV，则直接复用避免重复解码
  static Future<bool> isAlready16kMonoPcmWav(String filePath) async {
    final File file = File(filePath);
    if (!filePath.toLowerCase().endsWith('.wav') || !file.existsSync()) {
      return false;
    }
    if (file.lengthSync() <= 44) {
      return false;
    }
    final RandomAccessFile raf = await file.open();
    try {
      final Uint8List header = await raf.read(44);
      if (header.length < 44) {
        return false;
      }
      final ByteData bd = ByteData.sublistView(header);
      final bool isRiff = header[0] == 0x52 &&
          header[1] == 0x49 &&
          header[2] == 0x46 &&
          header[3] == 0x46;
      if (!isRiff) {
        return false;
      }
      final int audioFormat = bd.getUint16(20, Endian.little);
      final int channels = bd.getUint16(22, Endian.little);
      final int sampleRate = bd.getUint32(24, Endian.little);
      final int bitsPerSample = bd.getUint16(34, Endian.little);
      return audioFormat == 1 &&
          channels == 1 &&
          sampleRate == 16000 &&
          bitsPerSample == 16;
    } finally {
      await raf.close();
    }
  }

  /// 解码任意受支持音频为 16kHz Mono PCM WAV，返回 `{wavPath, durationSec}`
  Future<DecodedWavResult> decodeTo16kMonoWav({
    required String inputPath,
    required String tempOutputWavPath,
  }) async {
    if (await isAlready16kMonoPcmWav(inputPath)) {
      final int bytes = await File(inputPath).length();
      final int durationSec = ((bytes - 44) / 32000).round().clamp(1, 86400);
      return DecodedWavResult(
        wavPath: inputPath,
        durationSec: durationSec,
        isTemporaryFile: false,
      );
    }

    if (!Platform.isAndroid && !Platform.isIOS) {
      throw UnsupportedError('原生音频解码仅在 Android 与 iOS 平台启用');
    }

    final Map<Object?, Object?>? res =
        await _channel.invokeMethod<Map<Object?, Object?>>(
      'decodeTo16kMonoWav',
      <String, Object?>{
        'inputPath': inputPath,
        'outputPath': tempOutputWavPath,
      },
    );

    if (res == null) {
      throw StateError('原生音频解码未返回结果');
    }
    final int durationSec = ((res['durationSec'] as num?)?.toInt() ?? 1).clamp(
      1,
      86400,
    );
    return DecodedWavResult(
      wavPath: tempOutputWavPath,
      durationSec: durationSec,
      isTemporaryFile: true,
    );
  }
}

class DecodedWavResult {
  const DecodedWavResult({
    required this.wavPath,
    required this.durationSec,
    required this.isTemporaryFile,
  });

  final String wavPath;
  final int durationSec;
  final bool isTemporaryFile;
}
