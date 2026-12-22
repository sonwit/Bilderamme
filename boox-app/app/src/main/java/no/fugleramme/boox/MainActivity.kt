package no.fugleramme.boox

import android.app.Activity
import android.os.Bundle
import android.util.Log
import android.view.Gravity
import android.widget.TextView
import kotlin.concurrent.thread

/** Åpnes én gang for å starte den faste jobben, og ellers for å hente med en gang og trekke en ny fugl. */
class MainActivity : Activity() {
    private lateinit var tekst: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        tekst = TextView(this).apply {
            textSize = 22f
            gravity = Gravity.CENTER
        }
        setContentView(tekst)
        HentJobb.planlegg(this)
    }

    override fun onStart() {
        super.onStart()
        tekst.text = "Henter dagens fugl …"
        thread {
            val svar = try {
                Fugl.oppdater(applicationContext) + "\n\n" +
                    Kort.oppdater(applicationContext, nyTrekning = true).orEmpty()
            } catch (e: Exception) {
                Log.w(Fugl.TAG, "Henting feilet", e)
                "Fikk det ikke til: ${e.message}"
            }
            runOnUiThread { tekst.text = svar }
        }
    }
}
