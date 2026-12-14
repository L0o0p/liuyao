package com.example.liuyao

import android.media.AudioAttributes
import android.media.SoundPool
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private var soundPool: SoundPool? = null
    private val soundIds = mutableMapOf<String, Int>()
    private val loadedIds = mutableSetOf<Int>()
    private val pendingPlay = mutableMapOf<Int, Pair<Float, Float>>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val pool = SoundPool.Builder()
            .setMaxStreams(6)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            .build()
        pool.setOnLoadCompleteListener { sp, sampleId, status ->
            if (status == 0) {
                loadedIds.add(sampleId)
                val pending = pendingPlay.remove(sampleId)
                if (pending != null) {
                    sp.play(sampleId, pending.second, pending.second, 1, 0, pending.first)
                }
            }
        }
        soundPool = pool

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "liuyao/sfx")
            .setMethodCallHandler { call, result ->
                if (call.method == "play") {
                    val id = call.argument<String>("id")
                    if (id == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    val rate = (call.argument<Double>("rate") ?: 1.0).toFloat().coerceIn(0.5f, 2.0f)
                    val volume = (call.argument<Double>("volume") ?: 1.0).toFloat().coerceIn(0.0f, 1.0f)
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes != null && !soundIds.containsKey(id)) {
                        val file = File(cacheDir, "sfx_$id.wav")
                        file.writeBytes(bytes)
                        val sampleId = pool.load(file.absolutePath, 1)
                        soundIds[id] = sampleId
                        pendingPlay[sampleId] = Pair(rate, volume)
                        result.success("ok")
                        return@setMethodCallHandler
                    }
                    val existing = soundIds[id]
                    if (existing == null) {
                        result.success("need_bytes")
                    } else {
                        if (loadedIds.contains(existing)) {
                            pool.play(existing, volume, volume, 1, 0, rate)
                        } else {
                            pendingPlay[existing] = Pair(rate, volume)
                        }
                        result.success("ok")
                    }
                } else {
                    result.notImplemented()
                }
            }
    }

    override fun onDestroy() {
        soundPool?.release()
        soundPool = null
        super.onDestroy()
    }
}
