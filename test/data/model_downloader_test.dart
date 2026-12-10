import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:voxtrace/data/model_downloader.dart';
import 'package:voxtrace/models/model_manifest.dart';

void main() {
  group('ModelDownloader HTTP 206 断点续传、主备自动切换与流式 SHA-256 测试', () {
    late HttpServer server;
    late Directory tempSupportDir;
    late Uint8List fakeWeights;
    late String expectedSha256;
    bool failPrimary = false;
    final List<String?> receivedRangeHeaders = <String?>[];

    setUp(() async {
      tempSupportDir =
          await Directory.systemTemp.createTemp('voxtrace_dl_test_');
      fakeWeights = Uint8List.fromList(
        List<int>.generate(64 * 1024, (int i) => (i * 31 + 7) & 0xFF),
      );
      expectedSha256 = sha256.convert(fakeWeights).toString().toLowerCase();
      failPrimary = false;
      receivedRangeHeaders.clear();

      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest req) async {
        final String path = req.uri.path;
        if (path.startsWith('/primary/') && failPrimary) {
          req.response.statusCode = HttpStatus.badGateway;
          await req.response.close();
          return;
        }

        final String? range = req.headers.value('range');
        receivedRangeHeaders.add(range);

        if (range != null && range.startsWith('bytes=')) {
          final int offset =
              int.parse(range.substring('bytes='.length).replaceAll('-', ''));
          req.response.statusCode = HttpStatus.partialContent;
          req.response.headers.set(
            'content-range',
            'bytes $offset-${fakeWeights.length - 1}/${fakeWeights.length}',
          );
          req.response.add(Uint8List.sublistView(fakeWeights, offset));
        } else {
          req.response.statusCode = HttpStatus.ok;
          req.response.add(fakeWeights);
        }
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      if (tempSupportDir.existsSync()) {
        await tempSupportDir.delete(recursive: true);
      }
    });

    test('已有部分 .tmp 文件时发送 Range 头 206 断点续传，且主源 502 时无缝切备源', () async {
      failPrimary = true;
      final String baseUrl = 'http://127.0.0.1:${server.port}';
      final ModelManifest manifest = ModelManifest(
        version: 'test-1.0',
        displaySizeBadge: '64 KB',
        quantizationBadge: 'INT4 量化',
        directoryName: 'asr_test',
        files: <ModelFileEntry>[
          ModelFileEntry(
            fileName: 'model.int8.onnx',
            primaryUrl: '$baseUrl/primary/model.int8.onnx',
            fallbackUrl: '$baseUrl/fallback/model.int8.onnx',
            expectedBytes: fakeWeights.length,
            acceptedSha256: <String>{expectedSha256},
          ),
        ],
      );

      final ModelDownloader downloader = ModelDownloader(
        manifest: manifest,
        supportDirProvider: () async => tempSupportDir,
      );

      // 预写入前 16KB 到 .tmp 模拟上次断网残留
      final Directory modelDir = await downloader.resolveModelDir();
      await modelDir.create(recursive: true);
      final File partialTmp =
          File(p.join(modelDir.path, 'model.int8.onnx.tmp'));
      await partialTmp.writeAsBytes(
        Uint8List.sublistView(fakeWeights, 0, 16 * 1024),
        flush: true,
      );

      bool sawFallbackFlag = false;
      await downloader.downloadAndVerify(
        preferredMirror: ModelMirrorSource.modelScope,
        onProgress: (ModelDownloadProgress p) {
          if (p.didFallbackSwitch) {
            sawFallbackFlag = true;
          }
        },
      );

      expect(sawFallbackFlag, isTrue);
      expect(receivedRangeHeaders, contains('bytes=16384-'));
      expect(await downloader.isModelReadyQuick(), isTrue);
      expect(await downloader.verifyInstalledModelIntegrity(), isTrue);

      final File marker =
          File(p.join(modelDir.path, ModelDownloader.readyMarkerName));
      final Map<String, dynamic> meta =
          jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
      expect(meta['version'], 'test-1.0');
    });

    test('SHA-256 不匹配时自动删除损坏的 .tmp 文件并抛出 ModelChecksumException', () async {
      final String baseUrl = 'http://127.0.0.1:${server.port}';
      final ModelManifest badManifest = ModelManifest(
        version: 'test-bad',
        displaySizeBadge: '64 KB',
        quantizationBadge: 'INT4 量化',
        directoryName: 'asr_bad',
        files: <ModelFileEntry>[
          ModelFileEntry(
            fileName: 'corrupt.onnx',
            primaryUrl: '$baseUrl/primary/corrupt.onnx',
            fallbackUrl: '$baseUrl/fallback/corrupt.onnx',
            expectedBytes: fakeWeights.length,
            acceptedSha256: const <String>{
              '0000000000000000000000000000000000000000000000000000000000000000',
            },
          ),
        ],
      );

      final ModelDownloader downloader = ModelDownloader(
        manifest: badManifest,
        supportDirProvider: () async => tempSupportDir,
      );

      await expectLater(
        () => downloader.downloadAndVerify(
          preferredMirror: ModelMirrorSource.modelScope,
          onProgress: (_) {},
        ),
        throwsA(isA<ModelChecksumException>()),
      );

      final Directory dir = await downloader.resolveModelDir();
      final File tmpFile = File(p.join(dir.path, 'corrupt.onnx.tmp'));
      expect(tmpFile.existsSync(), isFalse);
    });
  });
}
