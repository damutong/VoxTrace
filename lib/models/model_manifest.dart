enum ModelMirrorSource {
  modelScope('modelscope', '国内高速源', 'ModelScope 魔搭'),
  globalFallback('hf', '全球备用源', 'Cloudflare R2 / HF');

  const ModelMirrorSource(this.id, this.title, this.subtitle);
  final String id;
  final String title;
  final String subtitle;

  ModelMirrorSource get alternate => this == ModelMirrorSource.modelScope
      ? ModelMirrorSource.globalFallback
      : ModelMirrorSource.modelScope;
}

/// 单个离线模型组件文件的下载源与 SHA-256 校验契约
class ModelFileEntry {
  const ModelFileEntry({
    required this.fileName,
    required this.primaryUrl,
    required this.fallbackUrl,
    required this.expectedBytes,
    required this.acceptedSha256,
  });

  final String fileName;
  final String primaryUrl;
  final String fallbackUrl;
  final int expectedBytes;

  /// 允许匹配的合法小写 SHA-256 集合（支持主备镜像不同 LFS commit 指纹）
  final Set<String> acceptedSha256;

  String urlFor(ModelMirrorSource mirror) {
    return mirror == ModelMirrorSource.modelScope ? primaryUrl : fallbackUrl;
  }
}

/// 离线语音引擎包总清单（存放于 getApplicationSupportDirectory()/models/asr_int4/）
class ModelManifest {
  const ModelManifest({
    required this.version,
    required this.displaySizeBadge,
    required this.quantizationBadge,
    required this.directoryName,
    required this.files,
  });

  final String version;
  final String displaySizeBadge;
  final String quantizationBadge;
  final String directoryName;
  final List<ModelFileEntry> files;

  int get totalExpectedBytes =>
      files.fold<int>(0, (int sum, ModelFileEntry f) => sum + f.expectedBytes);

  double get totalExpectedMB => totalExpectedBytes / (1024 * 1024);

  /// 默认生产级中英粤日韩多语种离线量化模型包（SenseVoice 量化 ONNX + Silero VAD）
  static const ModelManifest defaultOfflinePack = ModelManifest(
    version: '1.0.0-sensevoice-q',
    displaySizeBadge: '290 MB · INT4',
    quantizationBadge: 'INT4 量化',
    directoryName: 'asr_int4',
    files: <ModelFileEntry>[
      ModelFileEntry(
        fileName: 'model.int8.onnx',
        primaryUrl:
            'https://www.modelscope.cn/models/mariolux/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/master/model.int8.onnx',
        fallbackUrl:
            'https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/main/model.int8.onnx',
        expectedBytes: 239233841,
        acceptedSha256: <String>{
          'c71f0ce00bec95b07744e116345e33d8cbbe08cef896382cf907bf4b51a2cd51',
          'ecb4fc1f94df005d851ca3e72f966fd04bd69b2eb25025727b10c162d3df096e',
        },
      ),
      ModelFileEntry(
        fileName: 'tokens.txt',
        primaryUrl:
            'https://www.modelscope.cn/models/mariolux/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/master/tokens.txt',
        fallbackUrl:
            'https://hf-mirror.com/csukuangfj/sherpa-onnx-sense-voice-zh-en-ja-ko-yue-2024-07-17/resolve/main/tokens.txt',
        expectedBytes: 315894,
        acceptedSha256: <String>{
          'f449eb28dc567533d7fa59be34e2abca8784f771850c78a47fb731a31429a1dc',
        },
      ),
      ModelFileEntry(
        fileName: 'silero_vad.onnx',
        primaryUrl:
            'https://hf-mirror.com/csukuangfj/vad/resolve/main/silero_vad.onnx',
        fallbackUrl:
            'https://huggingface.co/csukuangfj/vad/resolve/main/silero_vad.onnx',
        expectedBytes: 1807522,
        acceptedSha256: <String>{
          'a35ebf52fd3ce5f1469b2a36158dba761bc47b973ea3382b3186ca15b1f5af28',
        },
      ),
    ],
  );
}
