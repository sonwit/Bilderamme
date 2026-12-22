package no.fugleramme.boox

import android.content.Context
import android.net.Uri
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/** Webappen på hjemmeserveren (tools/frame_server.py). Adresse og token er bakt inn (lokal.properties) eller lagt inn i appen. */
class Server(private val ctx: Context) {
    private val lager = ctx.getSharedPreferences("server", Context.MODE_PRIVATE)
    val adresse get() = lager.getString("adresse", BuildConfig.ADRESSE)!!
    val token get() = lager.getString("token", BuildConfig.TOKEN)!!

    fun lagre(adresse: String, token: String) {
        val ren = adresse.trim().trimEnd('/')
        lager.edit()
            .putString("adresse", if (ren.isEmpty() || "://" in ren) ren else "http://$ren")
            .putString("token", token.trim())
            .apply()
    }

    fun hent(sti: String): ByteArray {
        if (adresse.isEmpty()) throw IOException("Legg inn adressen til serveren.")
        val c = URL(adresse + "/" + Uri.encode(sti, "/")).openConnection() as HttpURLConnection
        c.connectTimeout = 10_000
        c.readTimeout = 60_000
        // Tokenet skal ikke følge med videre til en annen adresse.
        c.instanceFollowRedirects = false
        if (token.isNotEmpty()) c.setRequestProperty("X-Token", token)
        try {
            return when (val kode = c.responseCode) {
                200 -> c.inputStream.use { it.readBytes() }
                401 -> throw IOException("Serveren godtok ikke tokenet.")
                else -> throw IOException("Serveren svarte med feil $kode.")
            }
        } finally {
            c.disconnect()
        }
    }

    /** Hentes én gang. Android rydder i mappen når det trengs. */
    fun fil(sti: String): File {
        val fil = File(ctx.cacheDir, "server/$sti")
        if (fil.exists()) return fil
        val data = hent(sti)
        fil.parentFile!!.mkdirs()
        val halv = File.createTempFile("henter", null, fil.parentFile)
        halv.writeBytes(data)
        if (!halv.renameTo(fil)) throw IOException("Fikk ikke lagret $sti")
        return fil
    }
}
