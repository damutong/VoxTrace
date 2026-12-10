package com.voxtrace.voxtrace

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.voxtrace.app/audio_decoder"
    private val fileSaverChannelName = "com.voxtrace.app/file_saver"
    private val decodeExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "decodeTo16kMonoWav" -> {
                        val inputPath = call.argument<String>("inputPath")
                        val outputPath = call.argument<String>("outputPath")
                        if (inputPath.isNullOrBlank() || outputPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "inputPath / outputPath 不能为空", null)
                            return@setMethodCallHandler
                        }
                        decodeExecutor.execute {
                            try {
                                val durationSec =
                                    NativeAudioDecoder.decodeTo16kMonoWav(inputPath, outputPath)
                                mainHandler.post {
                                    result.success(
                                        mapOf(
                                            "wavPath" to outputPath,
                                            "durationSec" to durationSec,
                                        ),
                                    )
                                }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error("DECODE_FAILED", e.message, null)
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, fileSaverChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveToDownloads") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val fileName = call.argument<String>("fileName")
                val mimeType = call.argument<String>("mimeType") ?: "text/plain"
                val content = call.argument<String>("content") ?: ""
                if (fileName.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "fileName 不能为空", null)
                    return@setMethodCallHandler
                }
                decodeExecutor.execute {
                    try {
                        val path = saveTextToDownloads(fileName, mimeType, content)
                        mainHandler.post { result.success(path) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("SAVE_FAILED", e.message, null) }
                    }
                }
            }
    }

    /** Android 10+ 通过 MediaStore 写入公共 Download/VoxTrace（无需存储权限）；低版本落入应用外部下载目录 */
    private fun saveTextToDownloads(fileName: String, mimeType: String, content: String): String {
        val bytes = content.toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    Environment.DIRECTORY_DOWNLOADS + "/VoxTrace",
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IllegalStateException("无法在下载目录创建文件")
            resolver.openOutputStream(uri)?.use { it.write(bytes) }
                ?: throw IllegalStateException("无法写入下载文件")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Download/VoxTrace/$fileName"
        }
        val dir = File(getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS), "VoxTrace")
        dir.mkdirs()
        val outFile = File(dir, fileName)
        outFile.writeBytes(bytes)
        return outFile.absolutePath
    }

    override fun onDestroy() {
        decodeExecutor.shutdown()
        super.onDestroy()
    }
}
