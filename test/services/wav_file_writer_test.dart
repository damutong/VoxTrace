import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voxtrace/services/audio/wav_file_writer.dart';

void main() {
  group('WavFileWriter 44B RIFF 头生成与断电自愈测试', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('voxtrace_wav_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('正常流式写入 2 秒 16kHz 16-bit 单声道 PCM 并封口校验 RIFF 头', () async {
      final String wavPath = p.join(tempDir.path, 'normal.wav');
      final WavFileWriter writer = WavFileWriter(filePath: wavPath);
      await writer.open();

      // 2 秒 = 16000 * 2 bytes * 2s = 64000 bytes
      final Uint8List oneSecPcm = Uint8List(32000);
      await writer.writePcmChunk(oneSecPcm);
      await writer.writePcmChunk(oneSecPcm);
      final int sec = await writer.close();

      expect(sec, 2);
      final File outFile = File(wavPath);
      expect(await outFile.length(), 44 + 64000);

      final Uint8List bytes = await outFile.readAsBytes();
      final ByteData bd = ByteData.sublistView(bytes, 0, 44);
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(bd.getUint32(4, Endian.little), 36 + 64000);
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      expect(bd.getUint16(20, Endian.little), 1); // PCM
      expect(bd.getUint16(22, Endian.little), 1); // Mono
      expect(bd.getUint32(24, Endian.little), 16000);
      expect(bd.getUint32(40, Endian.little), 64000);
    });

    test('模拟录音中途手机断电未调用 close() 时，repairHeaderIfNeeded 自动修复头长度', () async {
      final String crashWavPath = p.join(tempDir.path, 'crashed.wav');
      final File crashFile = File(crashWavPath);

      // 写入初始占位 0 长度 WAV 头 + 3 秒原始 PCM 数据（96,000 bytes），不调用 close
      final BytesBuilder raw = BytesBuilder();
      raw.add(WavFileWriter.buildWavHeader(pcmDataLength: 0));
      raw.add(Uint8List(96000));
      await crashFile.writeAsBytes(raw.toBytes(), flush: true);

      final int repairedDuration =
          await WavFileWriter.repairHeaderIfNeeded(crashFile);
      expect(repairedDuration, 3);

      final Uint8List repairedBytes = await crashFile.readAsBytes();
      final ByteData bd = ByteData.sublistView(repairedBytes, 0, 44);
      expect(bd.getUint32(4, Endian.little), 36 + 96000);
      expect(bd.getUint32(40, Endian.little), 96000);
    });
  });
}
