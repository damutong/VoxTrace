package com.voxtrace.voxtrace

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.max
import kotlin.math.roundToInt

/**
 * 零第三方依赖原生音频解码器（0 KB 额外 APK 体积）
 * 使用系统 MediaExtractor + MediaCodec 将 .m4a / .mp3 / .aac / .wav 解码并重采样为 16kHz 16-bit 单声道 WAV
 */
object NativeAudioDecoder {
    private const val TARGET_SAMPLE_RATE = 16000
    private const val TIMEOUT_US = 10_000L

    fun decodeTo16kMonoWav(inputPath: String, outputPath: String): Int {
        val inFile = File(inputPath)
        require(inFile.exists()) { "输入音频文件不存在: $inputPath" }

        val outFile = File(outputPath)
        outFile.parentFile?.mkdirs()
        if (outFile.exists()) {
            outFile.delete()
        }

        val extractor = MediaExtractor()
        var codec: MediaCodec? = null
        val raf = RandomAccessFile(outFile, "rw")

        try {
            // 预写 44 字节 WAV 占位头
            raf.write(buildWavHeader(0))

            extractor.setDataSource(inputPath)
            var audioTrackIndex = -1
            var trackFormat: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: ""
                if (mime.startsWith("audio/")) {
                    audioTrackIndex = i
                    trackFormat = fmt
                    break
                }
            }
            require(audioTrackIndex >= 0 && trackFormat != null) { "未找到有效音频轨道" }

            extractor.selectTrack(audioTrackIndex)
            val mime = trackFormat.getString(MediaFormat.KEY_MIME)!!
            var srcSampleRate = if (trackFormat.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                trackFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
            } else {
                44100
            }
            var srcChannels = if (trackFormat.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                max(1, trackFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
            } else {
                1
            }

            codec = MediaCodec.createDecoderByType(mime)
            codec.configure(trackFormat, null, null, 0)
            codec.start()

            val bufferInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var outputDone = false
            var totalOutBytes = 0

            // 线性重采样状态
            var resamplePhase = 0.0
            var prevMonoSample: Short = 0
            var hasPrevSample = false
            val outChunkBuffer = ByteBuffer.allocate(32768).order(ByteOrder.LITTLE_ENDIAN)

            fun flushOutChunk() {
                val pos = outChunkBuffer.position()
                if (pos > 0) {
                    raf.write(outChunkBuffer.array(), 0, pos)
                    totalOutBytes += pos
                    outChunkBuffer.clear()
                }
            }

            fun emitTargetSample(sample: Short) {
                if (outChunkBuffer.remaining() < 2) {
                    flushOutChunk()
                }
                outChunkBuffer.putShort(sample)
            }

            while (!outputDone) {
                if (!inputDone) {
                    val inBufIdx = codec.dequeueInputBuffer(TIMEOUT_US)
                    if (inBufIdx >= 0) {
                        val inBuf = codec.getInputBuffer(inBufIdx)!!
                        val sampleSize = extractor.readSampleData(inBuf, 0)
                        if (sampleSize < 0) {
                            codec.queueInputBuffer(
                                inBufIdx,
                                0,
                                0,
                                0L,
                                MediaCodec.BUFFER_FLAG_END_OF_STREAM,
                            )
                            inputDone = true
                        } else {
                            val pts = extractor.sampleTime
                            codec.queueInputBuffer(inBufIdx, 0, sampleSize, pts, 0)
                            extractor.advance()
                        }
                    }
                }

                val outBufIdx = codec.dequeueOutputBuffer(bufferInfo, TIMEOUT_US)
                when {
                    outBufIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val newFmt = codec.outputFormat
                        if (newFmt.containsKey(MediaFormat.KEY_SAMPLE_RATE)) {
                            srcSampleRate = newFmt.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        }
                        if (newFmt.containsKey(MediaFormat.KEY_CHANNEL_COUNT)) {
                            srcChannels = max(1, newFmt.getInteger(MediaFormat.KEY_CHANNEL_COUNT))
                        }
                    }
                    outBufIdx >= 0 -> {
                        val outBuf = codec.getOutputBuffer(outBufIdx)
                        if (outBuf != null && bufferInfo.size > 0) {
                            outBuf.position(bufferInfo.offset)
                            outBuf.limit(bufferInfo.offset + bufferInfo.size)
                            outBuf.order(ByteOrder.LITTLE_ENDIAN)

                            val bytesPerFrame = 2 * srcChannels
                            val frameCount = bufferInfo.size / bytesPerFrame
                            val step = srcSampleRate.toDouble() / TARGET_SAMPLE_RATE.toDouble()

                            for (f in 0 until frameCount) {
                                var acc = 0
                                for (c in 0 until srcChannels) {
                                    acc += outBuf.getShort().toInt()
                                }
                                val currMono = (acc / srcChannels)
                                    .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt())
                                    .toShort()

                                if (!hasPrevSample) {
                                    prevMonoSample = currMono
                                    hasPrevSample = true
                                }

                                if (srcSampleRate == TARGET_SAMPLE_RATE) {
                                    emitTargetSample(currMono)
                                } else {
                                    while (resamplePhase <= 1.0) {
                                        val interp = prevMonoSample +
                                            ((currMono - prevMonoSample) * resamplePhase)
                                        emitTargetSample(
                                            interp.roundToInt()
                                                .coerceIn(
                                                    Short.MIN_VALUE.toInt(),
                                                    Short.MAX_VALUE.toInt(),
                                                )
                                                .toShort(),
                                        )
                                        resamplePhase += step
                                    }
                                    resamplePhase -= 1.0
                                }
                                prevMonoSample = currMono
                            }
                        }
                        codec.releaseOutputBuffer(outBufIdx, false)
                        if ((bufferInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0) {
                            outputDone = true
                        }
                    }
                }
            }

            flushOutChunk()
            raf.seek(0)
            raf.write(buildWavHeader(totalOutBytes))
            val byteRate = TARGET_SAMPLE_RATE * 2
            return max(1, (totalOutBytes.toDouble() / byteRate).roundToInt())
        } finally {
            try {
                raf.close()
            } catch (_: Exception) {}
            try {
                codec?.stop()
                codec?.release()
            } catch (_: Exception) {}
            try {
                extractor.release()
            } catch (_: Exception) {}
        }
    }

    private fun buildWavHeader(pcmDataLen: Int): ByteArray {
        val byteRate = TARGET_SAMPLE_RATE * 2
        val buf = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN)
        buf.put('R'.code.toByte())
        buf.put('I'.code.toByte())
        buf.put('F'.code.toByte())
        buf.put('F'.code.toByte())
        buf.putInt(36 + pcmDataLen)
        buf.put('W'.code.toByte())
        buf.put('A'.code.toByte())
        buf.put('V'.code.toByte())
        buf.put('E'.code.toByte())
        buf.put('f'.code.toByte())
        buf.put('m'.code.toByte())
        buf.put('t'.code.toByte())
        buf.put(' '.code.toByte())
        buf.putInt(16)
        buf.putShort(1) // PCM
        buf.putShort(1) // Mono
        buf.putInt(TARGET_SAMPLE_RATE)
        buf.putInt(byteRate)
        buf.putShort(2) // blockAlign
        buf.putShort(16) // bitsPerSample
        buf.put('d'.code.toByte())
        buf.put('a'.code.toByte())
        buf.put('t'.code.toByte())
        buf.put('a'.code.toByte())
        buf.putInt(pcmDataLen)
        return buf.array()
    }
}
