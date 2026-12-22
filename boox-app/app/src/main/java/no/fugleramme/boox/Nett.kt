package no.fugleramme.boox

import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

object Nett {
    /** Innholdet, eller null hvis siden ikke finnes. */
    fun hent(adresse: String): ByteArray? {
        val c = URL(adresse).openConnection() as HttpURLConnection
        c.connectTimeout = 15_000
        c.readTimeout = 30_000
        try {
            return when (val kode = c.responseCode) {
                200 -> c.inputStream.use { it.readBytes() }
                404 -> null
                else -> throw IOException("HTTP $kode for $adresse")
            }
        } finally {
            c.disconnect()
        }
    }
}
