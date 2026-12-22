package no.fugleramme.boox

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Spiller ett opptak om gangen. Alt her kjører på hovedtråden. */
class Spiller(ctx: Context, private val server: Server) {
    /** Opptaket som spiller nå. */
    var fil by mutableStateOf<String?>(null)
        private set

    private var avspiller: MediaPlayer? = null
    /** Opptaket avspilleren har lastet, også når den står på pause. */
    private var lastet: String? = null
    /** Det siste som ble bedt om. Nedlastingen tar tid, og brukeren kan ha gått videre imens. */
    private var ønsket: String? = null

    private val lydtype = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()
    private val lyd = ctx.getSystemService(AudioManager::class.java)
    private val fokus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
        .setAudioAttributes(lydtype)
        .setOnAudioFocusChangeListener { if (it < 0) pause() }
        .build()

    suspend fun veksle(ny: String) {
        if (fil == ny) return pause()
        pause()
        ønsket = ny
        if (lastet != ny) {
            val f = withContext(Dispatchers.IO) { server.fil("lyd/$ny.wav") }
            if (ønsket != ny) return
            avspiller?.release()
            avspiller = null
            lastet = null
            avspiller = MediaPlayer().apply {
                setAudioAttributes(lydtype)
                setDataSource(f.path)
                setOnCompletionListener { pause() }
                prepare()
            }
            lastet = ny
        }
        if (lyd.requestAudioFocus(fokus) != AudioManager.AUDIOFOCUS_REQUEST_GRANTED) return
        avspiller!!.start()
        fil = ny
    }

    /** Neste trykk på samme opptak fortsetter der det slapp. */
    fun pause() {
        ønsket = null
        if (fil == null) return
        fil = null
        avspiller?.run { if (isPlaying) pause() }
        lyd.abandonAudioFocusRequest(fokus)
    }

    fun lukk() {
        pause()
        avspiller?.release()
        avspiller = null
        lastet = null
    }
}
