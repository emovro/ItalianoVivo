package com.ren.italianovivo

import android.content.Context
import android.media.MediaPlayer
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import java.util.Locale

/**
 * Plays a kept recording, or says words with the phone's own voice for their
 * language. Each call answers once whether it worked; one cut off by the next
 * is not a failure. Everything here runs on the main thread.
 */
class Speaker(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null

    // The answer of a recording not playing yet.
    private var playing: ((Boolean) -> Unit)? = null

    private var engine: TextToSpeech? = null
    private var state = State.NONE

    // The language the engine was last set to speak.
    private var spoken: Locale? = null

    // What the phone's voice says once it has started.
    private var waiting: Speech? = null

    fun play(path: String, rate: Float, done: (Boolean) -> Unit) {
        stop()
        val mp = MediaPlayer()
        player = mp
        playing = done
        try {
            mp.setDataSource(path)
            mp.setOnPreparedListener {
                if (player !== it) return@setOnPreparedListener
                runCatching { it.playbackParams = it.playbackParams.setSpeed(rate.coerceIn(0.5f, 2f)) }
                val started = runCatching { it.start() }.isSuccess
                if (!started) release(it)
                answer(started)
            }
            mp.setOnCompletionListener { release(it) }
            mp.setOnErrorListener { failed, _, _ ->
                if (player === failed) {
                    release(failed)
                    answer(false)
                }
                true
            }
            mp.prepareAsync()
        } catch (_: Exception) {
            release(mp)
            answer(false)
        }
    }

    /** Says [text] in [language], a BCP 47 tag such as de-DE. */
    fun say(text: String, rate: Float, language: String, done: (Boolean) -> Unit) {
        stop()
        val speech = Speech(text.trim(), rate, Locale.forLanguageTag(language.ifEmpty { "it-IT" }), done)
        when (state) {
            State.READY -> speak(speech)
            State.STARTING -> waiting = speech
            State.NONE -> {
                waiting = speech
                state = State.STARTING
                lateinit var created: TextToSpeech
                created = TextToSpeech(context) { status -> main.post { started(created, status) } }
                engine = created
            }
        }
    }

    fun stop() {
        answer(true)
        player?.let {
            runCatching { it.stop() }
            release(it)
        }
        waiting?.done?.invoke(true)
        waiting = null
        if (state == State.READY) runCatching { engine?.stop() }
    }

    /** As the app goes: lets the phone's voice go too. */
    fun release() {
        stop()
        runCatching { engine?.shutdown() }
        engine = null
        spoken = null
        state = State.NONE
    }

    private fun answer(ok: Boolean) {
        val done = playing
        playing = null
        done?.invoke(ok)
    }

    private fun release(mp: MediaPlayer) {
        runCatching { mp.release() }
        if (player === mp) player = null
    }

    private fun started(tts: TextToSpeech, status: Int) {
        if (engine !== tts) return
        val next = waiting
        waiting = null
        if (status == TextToSpeech.SUCCESS) {
            state = State.READY
            next?.let { speak(it) }
        } else {
            // No speech engine: tried afresh the next time.
            runCatching { tts.shutdown() }
            engine = null
            state = State.NONE
            next?.done?.invoke(false)
        }
    }

    private fun speak(speech: Speech) {
        val voice = engine ?: return speech.done(false)
        if (speech.language != spoken) {
            // No voice for the language: asked again the next time, in case
            // one has been installed since.
            if (voice.setLanguage(speech.language) < TextToSpeech.LANG_AVAILABLE) {
                spoken = null
                return speech.done(false)
            }
            spoken = speech.language
        }
        voice.setSpeechRate(speech.rate.coerceIn(0.5f, 2f))
        speech.done(voice.speak(speech.text, TextToSpeech.QUEUE_FLUSH, null, "speak") == TextToSpeech.SUCCESS)
    }

    private class Speech(val text: String, val rate: Float, val language: Locale, val done: (Boolean) -> Unit)

    private enum class State { NONE, STARTING, READY }
}
