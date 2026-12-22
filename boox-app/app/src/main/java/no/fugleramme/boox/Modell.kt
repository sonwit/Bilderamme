package no.fugleramme.boox

import android.app.Application
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.util.Log
import android.util.LruCache
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.time.LocalDate

/** Det appen viser. Overlever at skjermen roteres. */
class Modell(app: Application) : AndroidViewModel(app) {
    val server = Server(app)
    val spiller = Spiller(app, server)

    var logg by mutableStateOf<Logg?>(null)
        private set
    /** Bildene som er laget til rammen, nyeste først. */
    var arkiv by mutableStateOf<List<Bilde>?>(null)
        private set
    /** Dagen Veggen og Fugler viser. null er det nyeste. */
    var valgt by mutableStateOf<LocalDate?>(null)
        private set
    var feil by mutableStateOf<String?>(null)
        private set
    var henter by mutableStateOf(false)
        private set
    /** Hva som sist skjedde med bakgrunnen og hvilebildet på et Boox-brett. */
    var brett by mutableStateOf<String?>(null)
        private set

    val første get() = listOfNotNull(logg?.første, arkiv?.lastOrNull()?.dato).minOrNull() ?: LocalDate.now()
    val dag: LocalDate get() = valgt ?: LocalDate.now()
    val vegg get() = if (valgt == null) arkiv?.firstOrNull() else arkiv?.firstOrNull { it.dato == valgt }
    /** Før morgenens første fugl vises gårsdagen, med datoen i overskriften. */
    val fugledag get() = valgt ?: logg?.siste

    private val småbilder = LruCache<String, Bitmap>(60)

    init {
        // Det som ble hentet sist, vises til serveren har svart.
        try {
            fil(LOGG).takeIf { it.exists() }?.let { logg = Logg(it.readText()) }
            fil(ARKIV).takeIf { it.exists() }?.let { arkiv = lesArkiv(it.readText()) }
        } catch (e: Exception) {
            Log.w(Fugl.TAG, "Kunne ikke lese det lagrede", e)
        }
    }

    fun velg(d: LocalDate) {
        spiller.pause()
        valgt = d.takeIf { it < LocalDate.now() }?.coerceAtLeast(første)
    }

    fun hent() {
        if (henter || server.adresse.isEmpty()) return
        henter = true
        viewModelScope.launch {
            try {
                val (l, a) = withContext(Dispatchers.IO) {
                    val l = String(server.hent("api/fugler"))
                    val a = String(server.hent("api/images"))
                    // Leses før de lagres, så et ødelagt svar ikke blir liggende.
                    (Logg(l) to lesArkiv(a)).also {
                        fil(LOGG).writeText(l)
                        fil(ARKIV).writeText(a)
                    }
                }
                logg = l
                arkiv = a
                feil = null
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.w(Fugl.TAG, "Henting feilet", e)
                feil = melding(e)
            } finally {
                henter = false
            }
        }
    }

    fun spill(opptak: String) = viewModelScope.launch {
        try {
            spiller.veksle(opptak)
            feil = null
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.w(Fugl.TAG, "Avspilling feilet", e)
            feil = "Fikk ikke spilt av: ${melding(e)}"
        }
    }

    /** Bakgrunn og hvilebilde gjelder bare Boox. På en telefon er de eierens egne. */
    fun oppdaterBrett() {
        if (!Build.MANUFACTURER.equals("ONYX", ignoreCase = true)) return
        val app = getApplication<Application>()
        HentJobb.planlegg(app)
        viewModelScope.launch(Dispatchers.IO) {
            brett = try {
                Fugl.oppdater(app) + "\n" + Kort.oppdater(app, nyTrekning = true).orEmpty()
            } catch (e: Exception) {
                Log.w(Fugl.TAG, "Henting feilet", e)
                // Bakgrunnen hentes fra internett, ikke fra serveren.
                "Fikk ikke hentet ny bakgrunn. Er brettet på nett?"
            }
        }
    }

    /** Tegningen av en fugl, eller null hvis arten ikke har noen. */
    suspend fun tegning(slug: String, stor: Boolean): Bitmap? {
        if (!stor) småbilder[slug]?.let { return it }
        val b = bilde("plansje/$slug.png", if (stor) 900 else 240) ?: return null
        if (!stor) småbilder.put(slug, b)
        return b
    }

    /** Bildet, forminsket til omtrent så mange punkter på den lengste siden. */
    suspend fun bilde(sti: String, side: Int): Bitmap? = withContext(Dispatchers.IO) {
        try {
            val fil = server.fil(sti).path
            val mål = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(fil, mål)
            var del = 1
            while (maxOf(mål.outWidth, mål.outHeight) / (del * 2) >= side) del *= 2
            BitmapFactory.decodeFile(fil, BitmapFactory.Options().apply { inSampleSize = del })
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            Log.i(Fugl.TAG, "Fikk ikke $sti: ${e.message}")
            null
        }
    }

    override fun onCleared() = spiller.lukk()

    private fun fil(navn: String) = File(getApplication<Application>().filesDir, navn)

    private fun melding(e: Exception) = when (e) {
        is java.net.SocketTimeoutException, is java.net.ConnectException, is java.net.UnknownHostException,
        is java.net.NoRouteToHostException -> "Fikk ikke kontakt med serveren. Er du på samme nett?"
        else -> e.message ?: e.javaClass.simpleName
    }

    private companion object {
        const val LOGG = "fugler.json"
        const val ARKIV = "bilder.json"
    }
}
