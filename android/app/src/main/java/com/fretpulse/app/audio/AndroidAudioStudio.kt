package com.fretpulse.app.audio

import android.annotation.SuppressLint
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import com.fretpulse.app.domain.PitchAndSynth
import com.fretpulse.app.domain.PitchReading
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

class AndroidAudioStudio(private val scope: CoroutineScope) {
    private var micJob: Job? = null
    private val activeTracks = ArrayDeque<AudioTrack>()

    fun playPcm16(pcm: ShortArray) {
        if (pcm.isEmpty()) return
        scope.launch(Dispatchers.Default) {
            try {
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(44100)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(pcm.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()

                track.write(pcm, 0, pcm.size)
                track.play()

                synchronized(activeTracks) {
                    activeTracks.addLast(track)
                    while (activeTracks.size > 8) {
                        val old = activeTracks.removeFirst()
                        runCatching { old.stop(); old.release() }
                    }
                }
            } catch (_: Throwable) {
            }
        }
    }

    @SuppressLint("MissingPermission")
    fun startMicCapture(a4Provider: () -> Double, onReading: (PitchReading) -> Unit): Boolean {
        stopMicCapture()
        val sr = 44100
        val minBuf = AudioRecord.getMinBufferSize(sr, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
        if (minBuf <= 0) return false
        val frameSamples = 4096

        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sr,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                maxOf(minBuf, frameSamples * 2)
            )
        } catch (_: Throwable) {
            return false
        }

        if (record.state != AudioRecord.STATE_INITIALIZED) {
            record.release()
            return false
        }

        record.startRecording()
        micJob = scope.launch(Dispatchers.Default) {
            val shortBuf = ShortArray(frameSamples)
            val floatBuf = FloatArray(frameSamples)
            try {
                while (isActive) {
                    val read = record.read(shortBuf, 0, frameSamples)
                    if (read >= 2048) {
                        for (i in 0 until read) floatBuf[i] = shortBuf[i] / 32768.0f
                        val sampleSlice = if (read == frameSamples) floatBuf else floatBuf.copyOf(read)
                        PitchAndSynth.detectPitch(sampleSlice, sr.toDouble(), a4Provider())?.let(onReading)
                    }
                }
            } finally {
                runCatching { record.stop(); record.release() }
            }
        }
        return true
    }

    fun stopMicCapture() {
        micJob?.cancel()
        micJob = null
    }

    fun releaseAll() {
        stopMicCapture()
        synchronized(activeTracks) {
            while (activeTracks.isNotEmpty()) {
                runCatching { activeTracks.removeFirst().release() }
            }
        }
    }
}
