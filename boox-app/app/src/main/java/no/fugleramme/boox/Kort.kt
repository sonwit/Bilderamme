package no.fugleramme.boox

import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.util.Log
import org.json.JSONObject
import java.time.LocalDate

/** Lager hvilebildet (tilfeldig fugl) og avslått-bildet (mest hørt), og gir dem til Boox. */
object Kort {
    private const val DAGER = "https://raw.githubusercontent.com/sonwit/bilderamme/main/nettside/dager"
    private const val FUGLER = "https://sonwit.github.io/Bilderamme/bilder/fugler"

    // Boox sin egen startskjerm tar imot dette signalet, det samme som galleriet deres bruker.
    private const val HVILE = 16
    private const val AVSLAATT = 17

    private class Art(val norsk: String, val latin: String, val ganger: Int)

    /** Én gang i døgnet, eller med en gang når appen åpnes (nyTrekning). */
    @Synchronized
    fun oppdater(ctx: Context, nyTrekning: Boolean): String? {
        val lager = ctx.getSharedPreferences("fugl", Context.MODE_PRIVATE)
        val iDag = LocalDate.now()
        if (!nyTrekning && lager.getString("kortdato", null) == iDag.toString()) return null

        val dager = (0L until 30L).mapNotNull { i ->
            Nett.hent("$DAGER/${iDag.minusDays(i)}.json")?.let { i to JSONObject(String(it)) }
        }
        val uke = tell(dager.filter { it.first < 7 }.map { it.second })
        val måned = tell(dager.map { it.second })

        val mest = førsteMedBilde(uke.sortedByDescending { it.ganger })
        val tilfeldig = førsteMedBilde(måned.filter { it.latin != mest?.first?.latin }.shuffled())

        mest?.let { (art, bilde) ->
            val ganger = if (art.ganger == 1) "én gang" else "${art.ganger} ganger"
            // Ikke alle arter har tegning, så arten her er ikke alltid den som er hørt mest.
            val linje = if (art.ganger == uke.maxOf { it.ganger }) "Mest hørt siste uke, $ganger" else "Hørt $ganger siste uke"
            send(ctx, AVSLAATT, "avslaatt.png", tegn(ctx, bilde, art, linje))
        }
        tilfeldig?.let { (art, bilde) ->
            // Boox kopierer hvilebildet én gang per filnavn, så hver art må ha sitt eget.
            val fil = "hvile-${art.latin.lowercase().replace(' ', '-')}.png"
            send(ctx, HVILE, fil, tegn(ctx, bilde, art, "Hørt i hagen siste måned"))
        }
        lager.edit().putString("kortdato", iDag.toString()).apply()
        return "Hvile: ${tilfeldig?.first?.norsk ?: "ingen"}\nAvslått: ${mest?.first?.norsk ?: "ingen"}"
            .also { Log.i(Fugl.TAG, it.replace('\n', ' ')) }
    }

    /** Teller opptak hver art er hørt i. */
    private fun tell(dager: List<JSONObject>): List<Art> {
        val navn = HashMap<String, String>()
        val antall = HashMap<String, Int>()
        for (dag in dager) {
            val døgn = dag.optJSONArray("doegn") ?: continue
            for (i in 0 until døgn.length()) {
                val arter = døgn.getJSONObject(i).getJSONArray("arter")
                for (j in 0 until arter.length()) {
                    val a = arter.getJSONArray(j)
                    navn[a.getString(1)] = a.getString(0)
                    antall.merge(a.getString(1), 1, Int::plus)
                }
            }
        }
        return antall.map { (latin, n) -> Art(navn.getValue(latin), latin, n) }
    }

    private fun førsteMedBilde(arter: List<Art>): Pair<Art, Bitmap>? = arter.firstNotNullOfOrNull { art ->
        Nett.hent("$FUGLER/${art.latin.lowercase().replace(' ', '-')}-stor.webp")
            ?.let { BitmapFactory.decodeByteArray(it, 0, it.size) }
            ?.let { art to it }
    }

    private fun tegn(ctx: Context, fugl: Bitmap, art: Art, linje: String): Bitmap {
        val skjerm = Fugl.skjerm(ctx)
        val b = skjerm.x.toFloat()
        val h = skjerm.y.toFloat()
        return Bitmap.createBitmap(skjerm.x, skjerm.y, Bitmap.Config.ARGB_8888).also {
            Canvas(it).apply {
                drawColor(Color.WHITE)
                val skala = minOf(b * 0.78f / fugl.width, h * 0.56f / fugl.height)
                val fb = fugl.width * skala
                val fh = fugl.height * skala
                val midt = h * 0.41f
                drawBitmap(
                    fugl, null,
                    RectF((b - fb) / 2, midt - fh / 2, (b + fb) / 2, midt + fh / 2),
                    Paint(Paint.FILTER_BITMAP_FLAG),
                )
                skriv(art.norsk, h * 0.80f, h * 0.056f, Typeface.NORMAL)
                skriv(art.latin, h * 0.84f, h * 0.025f, Typeface.ITALIC)
                skriv(linje, h * 0.94f, h * 0.019f, Typeface.NORMAL)
            }
        }
    }

    private fun Canvas.skriv(tekst: String, y: Float, størrelse: Float, stil: Int) {
        drawText(tekst, width / 2f, y, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.BLACK
            textSize = størrelse
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create(Typeface.SERIF, stil)
        })
    }

    private fun send(ctx: Context, type: Int, fil: String, bilde: Bitmap) {
        val sti = Fil.lagre(ctx, fil, bilde)
        ctx.sendBroadcast(
            Intent("onyx.action.SCREENSAVER")
                .putExtra("type", type)
                .putExtra("file", sti)
                .putExtra("show_result_hint", false),
        )
    }
}
