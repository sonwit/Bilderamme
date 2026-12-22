package no.fugleramme.boox

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels

class MainActivity : ComponentActivity() {
    private val modell: Modell by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        setContent { Tema { App(modell) } }
    }

    override fun onStart() {
        super.onStart()
        modell.hent()
        modell.oppdaterBrett()
    }

    override fun onStop() {
        super.onStop()
        modell.spiller.pause()
    }
}
