import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/model_manifest.dart';

class ModelDownloadCancelledException implements Exception {
  const ModelDownloadCancelledException();
}

class ModelChecksumException implements Exception {
  const ModelChecksumException(this.fileName, this.actualSha256);
  final String fileName;
  final String actualSha256;

  @override
  String toString() => '模型文件 $fileName SHA-256 校验未通过 ($actualSha256)';
}

class ModelDownloadProgress {
  const ModelDownloadProgress({
    required this.downloadedBytes,
    required this.totalBytes,
    required this.speedMBps,
    required this.statusText,
    required this.activeMirror,
    this.isVerifying = false,
    this.didFallbackSwitch = false,
  });

  final int downloadedBytes;
  final int totalBytes;
  final double speedMBps;
  final String statusText;
  final ModelMirrorSource activeMirror;
  final bool isVerifying;
  final bool didFallbackSwitch;

  double get fraction =>
      totalBytes <= 0 ? 0.0 : (downloadedBytes / totalBytes).clamp(0.0, 1.0);

  int get percentage => (fraction * 100).round().clamp(0, 100);

  double get downloadedMB => downloadedBytes / (1024 * 1024);

  double get totalMB => totalBytes / (1024 * 1024);
}

/// 唯一允许使用网络权限的模块：离线语音引擎双源断点续传与流式 SHA-256 校验器
class ModelDownloader {
  ModelDownloader({
    Dio? dio,
    this.manifest = ModelManifest.defaultOfflinePack,
    Future<Directory> Function()? supportDirProvider,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 15),
  })  : _supportDirProvider =
            supportDirProvider ?? getApplicationSupportDirectory,
        _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: connectTimeout,
                receiveTimeout: receiveTimeout,
                followRedirects: true,
                maxRedirects: 5,
              ),
            );

  final Dio _dio;
  final ModelManifest manifest;
  final Future<Directory> Function() _supportDirProvider;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  CancelToken? _activeCancelToken;

  static const String readyMarkerName = 'READY.json';

  Future<Directory> resolveModelDir() async {
    final Directory base = await _supportDirProvider();
    return Directory(p.join(base.path, 'models', manifest.directoryName));
  }

  /// 快速检查本地模型是否已下载且存在 READY.json 校验标记
  Future<bool> isModelReadyQuick() async {
    final Directory dir = await resolveModelDir();
    if (!dir.existsSync()) {
      return false;
    }
    final File marker = File(p.join(dir.path, readyMarkerName));
    if (!marker.existsSync()) {
      return false;
    }
    try {
      final Map<String, dynamic> meta =
          jsonDecode(await marker.readAsString()) as Map<String, dynamic>;
      if (meta['version'] != manifest.version) {
        return false;
      }
      for (final ModelFileEntry entry in manifest.files) {
        final File f = File(p.join(dir.path, entry.fileName));
        if (!f.existsSync() || f.lengthSync() <= 0) {
          return false;
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 完整流式 SHA-256 完整性重校验（O(1) 内存开销，供设置抽屉主动核验）
  Future<bool> verifyInstalledModelIntegrity() async {
    final Directory dir = await resolveModelDir();
    if (!dir.existsSync()) {
      return false;
    }
    for (final ModelFileEntry entry in manifest.files) {
      final File f = File(p.join(dir.path, entry.fileName));
      if (!f.existsSync()) {
        return false;
      }
      final String hash = await computeFileSha256(f);
      if (entry.acceptedSha256.isNotEmpty &&
          !entry.acceptedSha256.contains(hash)) {
        return false;
      }
    }
    return true;
  }

  void cancelActiveDownload() {
    _activeCancelToken?.cancel('用户暂停了离线引擎下载');
    _activeCancelToken = null;
  }

  /// 执行多文件顺序断点续传、主备自动容灾切换与 SHA-256 原子重命名
  Future<Directory> downloadAndVerify({
    required ModelMirrorSource preferredMirror,
    required void Function(ModelDownloadProgress progress) onProgress,
  }) async {
    cancelActiveDownload();
    final CancelToken cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    final Directory modelDir = await resolveModelDir();
    await modelDir.create(recursive: true);

    final int grandTotal = manifest.totalExpectedBytes;
    int completedFilesBytes = 0;
    ModelMirrorSource currentMirror = preferredMirror;
    bool switchedToFallback = false;
    final Map<String, String> verifiedHashes = <String, String>{};

    for (final ModelFileEntry entry in manifest.files) {
      final File finalFile = File(p.join(modelDir.path, entry.fileName));
      if (finalFile.existsSync()) {
        final String existingHash = await computeFileSha256(finalFile);
        if (entry.acceptedSha256.isEmpty ||
            entry.acceptedSha256.contains(existingHash)) {
          verifiedHashes[entry.fileName] = existingHash;
          completedFilesBytes += entry.expectedBytes;
          onProgress(
            ModelDownloadProgress(
              downloadedBytes: completedFilesBytes.clamp(0, grandTotal),
              totalBytes: grandTotal,
              speedMBps: 0.0,
              statusText: '已就绪 ${entry.fileName}',
              activeMirror: currentMirror,
              didFallbackSwitch: switchedToFallback,
            ),
          );
          continue;
        } else {
          await finalFile.delete();
        }
      }

      final File tmpFile = File(p.join(modelDir.path, '${entry.fileName}.tmp'));
      try {
        await _downloadSingleFileWithResume(
          entry: entry,
          tmpFile: tmpFile,
          mirror: currentMirror,
          cancelToken: cancelToken,
          completedBefore: completedFilesBytes,
          grandTotal: grandTotal,
          didFallbackSwitch: switchedToFallback,
          onProgress: onProgress,
        );
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) {
          throw const ModelDownloadCancelledException();
        }
        // 主源超时或非 200/206：保留已下载的 .tmp 文件，自动无缝切至备用源继续断点续传
        final ModelMirrorSource fallback = currentMirror.alternate;
        if (fallback == preferredMirror) {
          rethrow;
        }
        currentMirror = fallback;
        switchedToFallback = true;
        onProgress(
          ModelDownloadProgress(
            downloadedBytes: (completedFilesBytes +
                    (tmpFile.existsSync() ? tmpFile.lengthSync() : 0))
                .clamp(0, grandTotal),
            totalBytes: grandTotal,
            speedMBps: 0.0,
            statusText: '主节点响应异常，已自动切换至${currentMirror.title}续传…',
            activeMirror: currentMirror,
            didFallbackSwitch: true,
          ),
        );
        try {
          await _downloadSingleFileWithResume(
            entry: entry,
            tmpFile: tmpFile,
            mirror: currentMirror,
            cancelToken: cancelToken,
            completedBefore: completedFilesBytes,
            grandTotal: grandTotal,
            didFallbackSwitch: true,
            onProgress: onProgress,
          );
        } on DioException catch (e2) {
          if (CancelToken.isCancel(e2)) {
            throw const ModelDownloadCancelledException();
          }
          throw HttpException('主备下载源均连接失败: ${e2.message}');
        }
      }

      // 流式 SHA-256 校验（O(1) 内存，防 290MB 大文件 OOM）
      onProgress(
        ModelDownloadProgress(
          downloadedBytes:
              (completedFilesBytes + entry.expectedBytes).clamp(0, grandTotal),
          totalBytes: grandTotal,
          speedMBps: 0.0,
          statusText: '正在进行 SHA-256 完整性校验 (${entry.fileName})…',
          activeMirror: currentMirror,
          isVerifying: true,
          didFallbackSwitch: switchedToFallback,
        ),
      );

      final String sha = await computeFileSha256(tmpFile);
      if (entry.acceptedSha256.isNotEmpty &&
          !entry.acceptedSha256.contains(sha)) {
        if (tmpFile.existsSync()) {
          await tmpFile.delete();
        }
        throw ModelChecksumException(entry.fileName, sha);
      }

      if (finalFile.existsSync()) {
        await finalFile.delete();
      }
      await tmpFile.rename(finalFile.path);
      verifiedHashes[entry.fileName] = sha;
      completedFilesBytes += entry.expectedBytes;
    }

    final File marker = File(p.join(modelDir.path, readyMarkerName));
    await marker.writeAsString(
      jsonEncode(<String, Object?>{
        'version': manifest.version,
        'verifiedAtMs': DateTime.now().millisecondsSinceEpoch,
        'hashes': verifiedHashes,
      }),
      flush: true,
    );

    onProgress(
      ModelDownloadProgress(
        downloadedBytes: grandTotal,
        totalBytes: grandTotal,
        speedMBps: 0.0,
        statusText: '离线语音引擎已就绪',
        activeMirror: currentMirror,
        didFallbackSwitch: switchedToFallback,
      ),
    );
    return modelDir;
  }

  Future<void> _downloadSingleFileWithResume({
    required ModelFileEntry entry,
    required File tmpFile,
    required ModelMirrorSource mirror,
    required CancelToken cancelToken,
    required int completedBefore,
    required int grandTotal,
    required bool didFallbackSwitch,
    required void Function(ModelDownloadProgress progress) onProgress,
  }) async {
    int existingBytes = tmpFile.existsSync() ? tmpFile.lengthSync() : 0;
    if (entry.expectedBytes > 0 && existingBytes > entry.expectedBytes) {
      await tmpFile.delete();
      existingBytes = 0;
    }

    final Map<String, Object?> headers = <String, Object?>{};
    if (existingBytes > 0) {
      headers['Range'] = 'bytes=$existingBytes-';
    }

    final String url = entry.urlFor(mirror);
    final Response<ResponseBody> response = await _dio.get<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        headers: headers,
        sendTimeout: connectTimeout,
        receiveTimeout: receiveTimeout,
        validateStatus: (int? status) =>
            status == 200 || status == 206 || status == 416,
      ),
    );

    final int statusCode = response.statusCode ?? 0;
    if (statusCode == 416) {
      // 已下载完整
      return;
    }

    final bool appendMode = statusCode == 206 && existingBytes > 0;
    int fileReceived = appendMode ? existingBytes : 0;

    final IOSink sink = tmpFile.openWrite(
      mode: appendMode ? FileMode.append : FileMode.write,
    );

    double emaSpeedMBps = 0.0;
    DateTime lastTick = DateTime.now();
    int bytesSinceTick = 0;

    try {
      final Stream<List<int>> stream = response.data!.stream;
      await for (final List<int> chunk in stream) {
        if (cancelToken.isCancelled) {
          throw DioException.requestCancelled(
            requestOptions: response.requestOptions,
            reason: 'cancelled',
          );
        }
        sink.add(chunk);
        fileReceived += chunk.length;
        bytesSinceTick += chunk.length;

        final DateTime now = DateTime.now();
        final int elapsedMs = now.difference(lastTick).inMilliseconds;
        if (elapsedMs >= 220) {
          final double instMBps =
              (bytesSinceTick / (1024 * 1024)) / (elapsedMs / 1000.0);
          emaSpeedMBps = emaSpeedMBps <= 0.01
              ? instMBps
              : (0.7 * emaSpeedMBps + 0.3 * instMBps);
          bytesSinceTick = 0;
          lastTick = now;

          final String mirrorName = mirror == ModelMirrorSource.modelScope
              ? '正在从魔搭高速节点拉取…'
              : '正在从备用高速节点拉取…';
          onProgress(
            ModelDownloadProgress(
              downloadedBytes: (completedBefore + fileReceived).clamp(
                0,
                grandTotal > 0 ? grandTotal : completedBefore + fileReceived,
              ),
              totalBytes: grandTotal,
              speedMBps: emaSpeedMBps,
              statusText: mirrorName,
              activeMirror: mirror,
              didFallbackSwitch: didFallbackSwitch,
            ),
          );
        }
      }
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  /// O(1) 内存流式计算文件 SHA-256 小写十六进制摘要
  static Future<String> computeFileSha256(File file) async {
    Digest? finalDigest;
    final ChunkedConversionSink<Digest> digestSink =
        ChunkedConversionSink<Digest>.withCallback(
      (List<Digest> digests) {
        if (digests.isNotEmpty) {
          finalDigest = digests.single;
        }
      },
    );
    final ByteConversionSink byteSink =
        sha256.startChunkedConversion(digestSink);
    await for (final List<int> chunk in file.openRead()) {
      byteSink.add(chunk);
    }
    byteSink.close();
    if (finalDigest == null) {
      throw StateError('无法计算文件 SHA-256: ${file.path}');
    }
    return finalDigest.toString().toLowerCase();
  }
}
