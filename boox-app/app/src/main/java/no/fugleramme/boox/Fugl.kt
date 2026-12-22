package no.fugleramme.boox

import android.app.WallpaperManager
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Point
import android.graphics.RectF
import android.hardware.display.DisplayManager
import android.util.Log
import android.view.Display
import java.io.IOException
import java.security.MessageDigest
import java.time.LocalDate

/** Henter dagens fuglebilde og setter det som bakgrunn. */
object Fugl {
    const val TAG = "DagensFugl"
    private const val BASE = "https://sonwit.github.io/Bilderamme/bilder/dager"
    private const val DAGER_TILBAKE = 7

    @Synchronized
    fun oppdater(ctx: Context): String {
        val (dato, data) = hentNyeste()
        val lager = ctx.getSharedPreferences("fugl", Context.MODE_PRIVATE)
        val sum = MessageDigest.getInstance("SHA-256").digest(data)
            .joinToString("") { "%02x".format(it) }
        // Samme bilde skal ikke settes på nytt: det gir et unødig blink på e-ink.
        if (lager.getString("sum", null) == sum) return "Uendret: $dato".also { Log.i(TAG, it) }

        val kilde = BitmapFactory.decodeByteArray(data, 0, data.size)
            ?: throw IOException("Kunne ikke lese bildet for $dato")
        val bilde = tilpass(ctx, kilde)
        val wm = WallpaperManager.getInstance(ctx)
        wm.setBitmap(bilde, null, false, WallpaperManager.FLAG_SYSTEM)
        wm.setBitmap(bilde, null, false, WallpaperManager.FLAG_LOCK)
        lager.edit().putString("sum", sum).apply()
        return "Ny bakgrunn: $dato".also { Log.i(TAG, it) }
    }

    /** Dagens side kommer om morgenen, så før det brukes den nyeste som finnes. */
    private fun hentNyeste(): Pair<LocalDate, ByteArray> {
        val iDag = LocalDate.now()
        for (i in 0..DAGER_TILBAKE) {
            val dato = iDag.minusDays(i.toLong())
            Nett.hent("$BASE/$dato.webp")?.let { return dato to it }
        }
        throw IOException("Fant ingen bilder de siste $DAGER_TILBAKE dagene")
    }

    /** Skjermens mål i stående format. */
    fun skjerm(ctx: Context): Point {
        val p = Point()
        @Suppress("DEPRECATION")
        ctx.getSystemService(DisplayManager::class.java)
            .getDisplay(Display.DEFAULT_DISPLAY).getRealSize(p)
        return Point(minOf(p.x, p.y), maxOf(p.x, p.y))
    }

    /** Fyller skjermen i stående format på hvit bunn. */
    private fun tilpass(ctx: Context, kilde: Bitmap): Bitmap {
        val skjerm = skjerm(ctx)
        val b = skjerm.x
        val h = skjerm.y
        val skala = maxOf(b.toFloat() / kilde.width, h.toFloat() / kilde.height)
        val vb = kilde.width * skala
        val vh = kilde.height * skala
        val x = (b - vb) / 2
        val y = (h - vh) / 2
        return Bitmap.createBitmap(b, h, Bitmap.Config.ARGB_8888).also {
            Canvas(it).apply {
                drawColor(Color.WHITE)
                drawBitmap(kilde, null, RectF(x, y, x + vb, y + vh), Paint(Paint.FILTER_BITMAP_FLAG))
            }
        }
    }
}
