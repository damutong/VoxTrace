import 'dart:io';
import 'dart:typed_data';

/// 16kHz · 16-bit · 单声道标准 RIFF/WAVE 流式写盘与断电头修复器
class WavFileWriter {
  WavFileWriter({
    required this.filePath,
    this.sampleRate = 16000,
    this.numChannels = 1,
    this.bitsPerSample = 16,
  });

  final String filePath;
  final int sampleRate;
  final int numChannels;
  final int bitsPerSample;

  RandomAccessFile? _raf;
  int _pcmBytesWritten = 0;
  bool _closed = false;

  int get pcmBytesWritten => _pcmBytesWritten;

  int get byteRate => sampleRate * numChannels * (bitsPerSample ~/ 8);

  int get durationSec =>
      byteRate == 0 ? 0 : (_pcmBytesWritten / byteRate).round();

  Future<void> open() async {
    final File file = File(filePath);
    await file.parent.create(recursive: true);
    _raf = await file.open(mode: FileMode.write);
    _pcmBytesWritten = 0;
    _closed = false;
    await _raf!.writeFrom(
      buildWavHeader(
        pcmDataLength: 0,
        sampleRate: sampleRate,
        numChannels: numChannels,
        bitsPerSample: bitsPerSample,
      ),
    );
  }

  Future<void> writePcmChunk(Uint8List pcmBytes) async {
    if (_closed || _raf == null || pcmBytes.isEmpty) {
      return;
    }
    await _raf!.writeFrom(pcmBytes);
    _pcmBytesWritten += pcmBytes.length;
  }

  /// 刷新当前 RIFF 与 data chunk 长度（用于暂停或周期性防断电保护）
  Future<void> flushHeader() async {
    if (_closed || _raf == null) {
      return;
    }
    final int endPos = await _raf!.position();
    final Uint8List header = buildWavHeader(
      pcmDataLength: _pcmBytesWritten,
      sampleRate: sampleRate,
      numChannels: numChannels,
      bitsPerSample: bitsPerSample,
    );
    await _raf!.setPosition(0);
    await _raf!.writeFrom(header);
    await _raf!.setPosition(endPos);
    await _raf!.flush();
  }

  Future<int> close() async {
    if (_closed) {
      return durationSec;
    }
    await flushHeader();
    _closed = true;
    await _raf?.close();
    _raf = null;
    return durationSec;
  }

  /// 构造 44 字节标准 PCM RIFF/WAVE 头
  static Uint8List buildWavHeader({
    required int pcmDataLength,
    int sampleRate = 16000,
    int numChannels = 1,
    int bitsPerSample = 16,
  }) {
    final int byteRate = sampleRate * numChannels * (bitsPerSample ~/ 8);
    final int blockAlign = numChannels * (bitsPerSample ~/ 8);
    final ByteData bd = ByteData(44);

    // "RIFF"
    bd.setUint8(0, 0x52);
    bd.setUint8(1, 0x49);
    bd.setUint8(2, 0x46);
    bd.setUint8(3, 0x46);
    bd.setUint32(4, 36 + pcmDataLength, Endian.little);

    // "WAVE"
    bd.setUint8(8, 0x57);
    bd.setUint8(9, 0x41);
    bd.setUint8(10, 0x56);
    bd.setUint8(11, 0x45);

    // "fmt "
    bd.setUint8(12, 0x66);
    bd.setUint8(13, 0x6D);
    bd.setUint8(14, 0x74);
    bd.setUint8(15, 0x20);
    bd.setUint32(16, 16, Endian.little); // Subchunk1Size (PCM = 16)
    bd.setUint16(20, 1, Endian.little); // AudioFormat (PCM = 1)
    bd.setUint16(22, numChannels, Endian.little);
    bd.setUint32(24, sampleRate, Endian.little);
    bd.setUint32(28, byteRate, Endian.little);
    bd.setUint16(32, blockAlign, Endian.little);
    bd.setUint16(34, bitsPerSample, Endian.little);

    // "data"
    bd.setUint8(36, 0x64);
    bd.setUint8(37, 0x61);
    bd.setUint8(38, 0x74);
    bd.setUint8(39, 0x61);
    bd.setUint32(40, pcmDataLength, Endian.little);

    return bd.buffer.asUint8List();
  }

  /// 冷启动断电恢复：根据磁盘实际文件字节数回填 RIFF 与 data chunk 长度并返回音频秒数
  static Future<int> repairHeaderIfNeeded(
    File wavFile, {
    int defaultSampleRate = 16000,
    int defaultChannels = 1,
    int defaultBitsPerSample = 16,
  }) async {
    if (!wavFile.existsSync()) {
      return 0;
    }
    final int totalLen = await wavFile.length();
    if (totalLen <= 44) {
      return 0;
    }
    final int actualPcmLen = totalLen - 44;
    final RandomAccessFile raf = await wavFile.open(mode: FileMode.append);
    try {
      await raf.setPosition(0);
      final Uint8List currentHeader = await raf.read(44);
      final ByteData bd = ByteData.sublistView(currentHeader);

      final bool isRiff = currentHeader.length == 44 &&
          currentHeader[0] == 0x52 &&
          currentHeader[1] == 0x49 &&
          currentHeader[2] == 0x46 &&
          currentHeader[3] == 0x46;

      final int sr = isRiff ? bd.getUint32(24, Endian.little) : defaultSampleRate;
      final int ch = isRiff ? bd.getUint16(22, Endian.little) : defaultChannels;
      final int bps =
          isRiff ? bd.getUint16(34, Endian.little) : defaultBitsPerSample;

      final int validSr = sr > 0 ? sr : defaultSampleRate;
      final int validCh = ch > 0 ? ch : defaultChannels;
      final int validBps = bps > 0 ? bps : defaultBitsPerSample;

      final int recordedDataLen = isRiff ? bd.getUint32(40, Endian.little) : 0;
      if (!isRiff || recordedDataLen != actualPcmLen) {
        final Uint8List repaired = buildWavHeader(
          pcmDataLength: actualPcmLen,
          sampleRate: validSr,
          numChannels: validCh,
          bitsPerSample: validBps,
        );
        await raf.setPosition(0);
        await raf.writeFrom(repaired);
        await raf.flush();
      }

      final int byteRate = validSr * validCh * (validBps ~/ 8);
      return byteRate > 0 ? (actualPcmLen / byteRate).round() : 0;
    } finally {
      await raf.close();
    }
  }
}
