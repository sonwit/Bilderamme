package no.fugleramme.boox

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import android.provider.MediaStore
import android.util.Log
import java.io.IOException

/** Bildefiler i Pictures/Dagens fugl, der også Boox sin startskjerm kan lese dem. */
object Fil {
    /** Skriver over samme fil hver gang, og gir stien til den. */
    fun lagre(ctx: Context, navn: String, bilde: Bitmap): String {
        val lager = ctx.getSharedPreferences("fugl", Context.MODE_PRIVATE)
        lager.getString("fil:$navn", null)?.let(Uri::parse)?.let { gammel ->
            try {
                return skriv(ctx, gammel, bilde)
            } catch (e: Exception) {
                Log.w(Fugl.TAG, "$navn er borte, lager en ny", e)
            }
        }
        val ny = ctx.contentResolver.insert(
            MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
            ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, navn)
                put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                put(MediaStore.Images.Media.RELATIVE_PATH, "Pictures/Dagens fugl")
            },
        ) ?: throw IOException("Fikk ikke laget $navn")
        return skriv(ctx, ny, bilde).also { lager.edit().putString("fil:$navn", ny.toString()).apply() }
    }

    private fun skriv(ctx: Context, uri: Uri, bilde: Bitmap): String {
        val ut = ctx.contentResolver.openOutputStream(uri, "wt") ?: throw IOException("Fikk ikke åpnet $uri")
        ut.use { bilde.compress(Bitmap.CompressFormat.PNG, 100, it) }
        ctx.contentResolver.query(uri, arrayOf(MediaStore.Images.Media.DATA), null, null, null)!!.use {
            it.moveToFirst()
            return it.getString(0)
        }
    }
}
