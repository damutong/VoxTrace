import AVFoundation
import CoreMedia
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let workerQueue = DispatchQueue(label: "com.voxtrace.app.native_worker", qos: .userInitiated)

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    registerVoxTraceChannels()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  private func registerVoxTraceChannels() {
    guard let messenger = registrar(forPlugin: "VoxTraceNativeBridge")?.messenger()
      ?? (window?.rootViewController as? FlutterViewController)?.binaryMessenger
    else {
      return
    }

    // 1. 零额外依赖原生音频解码通道（.m4a / .mp3 / .aac / .wav -> 16kHz 16-bit Mono WAV）
    let decoderChannel = FlutterMethodChannel(
      name: "com.voxtrace.app/audio_decoder",
      binaryMessenger: messenger
    )
    decoderChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "decodeTo16kMonoWav" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any],
            let inputPath = args["inputPath"] as? String,
            let outputPath = args["outputPath"] as? String,
            !inputPath.isEmpty,
            !outputPath.isEmpty
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "inputPath / outputPath 不能为空", details: nil))
        return
      }

      self?.workerQueue.async {
        do {
          let durationSec = try Self.decodeTo16kMonoWav(inputPath: inputPath, outputPath: outputPath)
          DispatchQueue.main.async {
            result([
              "wavPath": outputPath,
              "durationSec": durationSec,
            ])
          }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "DECODE_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    }

    // 2. iOS 本地导出文件直存通道（保存至 iPhone「文件」App -> 我的 iPhone -> 聆微 -> VoxTrace）
    let saverChannel = FlutterMethodChannel(
      name: "com.voxtrace.app/file_saver",
      binaryMessenger: messenger
    )
    saverChannel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "saveToDownloads" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any],
            let fileName = args["fileName"] as? String,
            !fileName.isEmpty
      else {
        result(FlutterError(code: "INVALID_ARGS", message: "fileName 不能为空", details: nil))
        return
      }
      let content = (args["content"] as? String) ?? ""

      self?.workerQueue.async {
        do {
          let displayPath = try Self.saveTextToDocuments(fileName: fileName, content: content)
          DispatchQueue.main.async {
            result(displayPath)
          }
        } catch {
          DispatchQueue.main.async {
            result(FlutterError(code: "SAVE_FAILED", message: error.localizedDescription, details: nil))
          }
        }
      }
    }
  }

  private static func decodeTo16kMonoWav(inputPath: String, outputPath: String) throws -> Int {
    let targetSampleRate = 16000
    let inputUrl = URL(fileURLWithPath: inputPath)
    guard FileManager.default.fileExists(atPath: inputPath) else {
      throw NSError(
        domain: "VoxTraceDecoder",
        code: 404,
        userInfo: [NSLocalizedDescriptionKey: "输入音频文件不存在: \(inputPath)"]
      )
    }

    let outputUrl = URL(fileURLWithPath: outputPath)
    let parentDir = outputUrl.deletingLastPathComponent()
    try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)
    if FileManager.default.fileExists(atPath: outputPath) {
      try FileManager.default.removeItem(atPath: outputPath)
    }

    let asset = AVURLAsset(url: inputUrl)
    guard let audioTrack = asset.tracks(withMediaType: .audio).first else {
      throw NSError(
        domain: "VoxTraceDecoder",
        code: 422,
        userInfo: [NSLocalizedDescriptionKey: "未找到有效的音频轨道"]
      )
    }

    let reader = try AVAssetReader(asset: asset)
    let outputSettings: [String: Any] = [
      AVFormatIDKey: kAudioFormatLinearPCM,
      AVSampleRateKey: targetSampleRate,
      AVNumberOfChannelsKey: 1,
      AVLinearPCMBitDepthKey: 16,
      AVLinearPCMIsFloatKey: false,
      AVLinearPCMIsBigEndianKey: false,
      AVLinearPCMIsNonInterleaved: false,
    ]

    let trackOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: outputSettings)
    trackOutput.alwaysCopiesSampleData = false
    guard reader.canAdd(trackOutput) else {
      throw NSError(
        domain: "VoxTraceDecoder",
        code: 500,
        userInfo: [NSLocalizedDescriptionKey: "无法附加 AVAssetReader 音频输出"]
      )
    }
    reader.add(trackOutput)

    guard FileManager.default.createFile(atPath: outputPath, contents: buildWavHeader(pcmDataLen: 0)),
          let fileHandle = FileHandle(forUpdatingAtPath: outputPath)
    else {
      throw NSError(
        domain: "VoxTraceDecoder",
        code: 500,
        userInfo: [NSLocalizedDescriptionKey: "无法创建输出 WAV 文件"]
      )
    }

    defer {
      fileHandle.closeFile()
    }
    fileHandle.seekToEndOfFile()

    guard reader.startReading() else {
      let msg = reader.error?.localizedDescription ?? "AVAssetReader 启动失败"
      throw NSError(domain: "VoxTraceDecoder", code: 500, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    var totalPcmBytes = 0
    while reader.status == .reading {
      guard let sampleBuffer = trackOutput.copyNextSampleBuffer() else {
        break
      }
      if let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) {
        let length = CMBlockBufferGetDataLength(blockBuffer)
        if length > 0 {
          var chunk = Data(count: length)
          let copyStatus = chunk.withUnsafeMutableBytes { rawBuf -> OSStatus in
            guard let baseAddress = rawBuf.baseAddress else { return -1 }
            return CMBlockBufferCopyDataBytes(
              blockBuffer,
              atOffset: 0,
              dataLength: length,
              destination: baseAddress
            )
          }
          if copyStatus == kCMBlockBufferNoErr {
            fileHandle.write(chunk)
            totalPcmBytes += length
          }
        }
      }
      CMSampleBufferInvalidate(sampleBuffer)
    }

    if reader.status == .failed {
      let msg = reader.error?.localizedDescription ?? "音频解码中途失败"
      throw NSError(domain: "VoxTraceDecoder", code: 500, userInfo: [NSLocalizedDescriptionKey: msg])
    }

    fileHandle.seek(toFileOffset: 0)
    fileHandle.write(buildWavHeader(pcmDataLen: totalPcmBytes))

    let byteRate = targetSampleRate * 2
    let durationSec = max(1, Int((Double(totalPcmBytes) / Double(byteRate)).rounded()))
    return durationSec
  }

  private static func buildWavHeader(pcmDataLen: Int) -> Data {
    let sampleRate: UInt32 = 16000
    let byteRate: UInt32 = sampleRate * 2
    let dataSize = UInt32(max(0, pcmDataLen))
    let chunkSize = UInt32(36) &+ dataSize

    var header = Data(capacity: 44)
    header.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
    header.append(uint32LE(chunkSize))
    header.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
    header.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
    header.append(uint32LE(16))                         // Subchunk1Size
    header.append(uint16LE(1))                          // PCM = 1
    header.append(uint16LE(1))                          // Mono = 1
    header.append(uint32LE(sampleRate))
    header.append(uint32LE(byteRate))
    header.append(uint16LE(2))                          // blockAlign
    header.append(uint16LE(16))                         // bitsPerSample
    header.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
    header.append(uint32LE(dataSize))
    return header
  }

  private static func uint16LE(_ value: UInt16) -> Data {
    var le = value.littleEndian
    return Data(bytes: &le, count: MemoryLayout<UInt16>.size)
  }

  private static func uint32LE(_ value: UInt32) -> Data {
    var le = value.littleEndian
    return Data(bytes: &le, count: MemoryLayout<UInt32>.size)
  }

  private static func saveTextToDocuments(fileName: String, content: String) throws -> String {
    guard let docsUrl = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
      throw NSError(
        domain: "VoxTraceSaver",
        code: 500,
        userInfo: [NSLocalizedDescriptionKey: "无法定位 iOS Documents 目录"]
      )
    }
    let exportDir = docsUrl.appendingPathComponent("VoxTrace", isDirectory: true)
    try FileManager.default.createDirectory(at: exportDir, withIntermediateDirectories: true)
    let targetUrl = exportDir.appendingPathComponent(fileName)
    guard let utf8Data = content.data(using: .utf8) else {
      throw NSError(
        domain: "VoxTraceSaver",
        code: 422,
        userInfo: [NSLocalizedDescriptionKey: "文本 UTF-8 编码失败"]
      )
    }
    try utf8Data.write(to: targetUrl, options: .atomic)
    return "「文件」App/我的 iPhone/聆微/VoxTrace/\(fileName)"
  }
}
