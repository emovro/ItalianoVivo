package com.ren.italianovivo

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * What only the phone does, for lib/data/device.dart: speaking, preparing a
 * photo, keeping the AI settings encrypted, and handing over what the app
 * kept before its data moved to Dart. The iOS app answers the same channel
 * in AppDelegate.swift.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var speaker: Speaker? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val voice = Speaker(applicationContext)
        speaker = voice
        val settings = SecretFile(File(noBackupFilesDir, "ai_settings.json"))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, reply ->
                when (call.method) {
                    "play" -> voice.play(call.text("path"), call.rate()) { reply.success(it) }
                    "say" -> voice.say(call.text("text"), call.rate(), call.text("language")) {
                        reply.success(it)
                    }
                    "stopSpeaking" -> {
                        voice.stop()
                        reply.success(null)
                    }
                    "prepareJpeg" -> inBackground(reply) { NoteImage.prepareJpeg(File(call.text("path"))) }
                    "readSettings" -> inBackground(reply) { settings.read() }
                    "writeSettings" -> inBackground(reply) {
                        settings.write(call.text("value"))
                        null
                    }
                    "legacyData" -> inBackground(reply) { legacyData(applicationContext) }
                    else -> reply.notImplemented()
                }
            }
    }

    /** Runs [work] off the main thread and answers with what it gives, or why it failed. */
    private fun inBackground(reply: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            val result = runCatching(work)
            main.post {
                result.fold(
                    { reply.success(it) },
                    { reply.error("native_error", it.message ?: "操作失败", null) },
                )
            }
        }
    }

    override fun onDestroy() {
        speaker?.release()
        speaker = null
        worker.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val CHANNEL = "com.ren.italianovivo/app"
    }
}

private fun MethodCall.text(name: String) = argument<String>(name).orEmpty()

private fun MethodCall.rate() = argument<Number>("rate")?.toFloat() ?: 1f

/**
 * What the app kept in SharedPreferences before its data moved to Dart, as
 * it was, for the one copy over on the first start since. Left in place.
 */
private fun legacyData(context: Context): Map<String, Any?> {
    fun prefs(name: String) = context.getSharedPreferences(name, Context.MODE_PRIVATE)
    val main = prefs("italiano_vivo")
    val confusables = prefs("ai_confusables")
    return mapOf(
        "study" to main.getString("study_data_v1", null),
        "words" to main.getString("custom_words_v1", null),
        "practice" to prefs("ai_practice").getString("misses", null),
        "confusables" to mapOf(
            "key" to confusables.getString("key", null),
            "version" to confusables.getString("version", null),
            "value" to confusables.getString("value", null),
        ),
    )
}
