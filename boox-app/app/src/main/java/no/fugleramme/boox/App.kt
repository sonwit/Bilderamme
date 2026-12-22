@file:OptIn(ExperimentalMaterial3Api::class)

package no.fugleramme.boox

import android.graphics.Bitmap
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneOffset

@Composable
fun Tema(innhold: @Composable () -> Unit) = MaterialTheme(
    if (isSystemInDarkTheme()) darkColorScheme(
        primary = Color(0xFF7EDB8F), onPrimary = Color(0xFF00390F),
        secondaryContainer = Color(0xFF1F4A2A), onSecondaryContainer = Color(0xFFD5F5DA),
    ) else lightColorScheme(
        primary = Color(0xFF1E7B34), onPrimary = Color.White,
        secondaryContainer = Color(0xFFDDF3E1), onSecondaryContainer = Color(0xFF0B4A1B),
        background = Color.White, surface = Color.White, surfaceContainer = Color(0xFFF3F6F3),
        surfaceContainerHigh = Color(0xFFF3F6F3), surfaceContainerHighest = Color(0xFFE6EBE6),
        onSurface = Color(0xFF111411), onSurfaceVariant = Color(0xFF4A524B),
    ),
    content = innhold,
)

private val FANER = listOf(
    "Veggen" to R.drawable.bilde, "Fugler" to R.drawable.fugl, "Statistikk" to R.drawable.statistikk,
)

@Composable
fun App(m: Modell, startfane: Int = 0, startart: String? = null, startfull: Boolean = false) {
    var fane by rememberSaveable { mutableIntStateOf(startfane) }
    var latin by rememberSaveable { mutableStateOf(startart) }
    var full by rememberSaveable { mutableStateOf(startfull) }
    var oppsett by rememberSaveable { mutableStateOf(m.server.adresse.isEmpty()) }
    val art = latin?.let { l -> m.logg?.arter?.firstOrNull { it.latin == l } }

    if (oppsett) return Oppsettside(m) { oppsett = false }

    fun lukkArt() { m.spiller.pause(); latin = null }
    BackHandler(art != null) { lukkArt() }

    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text(art?.norsk ?: if (fane == 1) m.fugledag?.let { "Fugler ${it.kort()}" } ?: "Fugler" else FANER[fane].first) },
                navigationIcon = { if (art != null) Ikonknapp(R.drawable.tilbake, "Tilbake") { lukkArt() } },
                actions = { if (art == null) Ikonknapp(R.drawable.oppsett, "Server") { m.spiller.pause(); oppsett = true } },
            )
        },
        bottomBar = {
            NavigationBar {
                FANER.forEachIndexed { i, (navn, ikon) ->
                    NavigationBarItem(
                        selected = fane == i,
                        onClick = { m.spiller.pause(); latin = null; fane = i },
                        icon = { Icon(painterResource(ikon), null) },
                        label = { Text(navn) },
                    )
                }
            }
        },
    ) { kant ->
        Column(Modifier.padding(kant).fillMaxSize()) {
            m.feil?.let { Text(it, Modifier.padding(16.dp, 8.dp), MaterialTheme.colorScheme.error) }
            if (art != null) {
                Artside(m, art)
            } else {
                PullToRefreshBox(m.henter, { m.hent() }, Modifier.fillMaxSize()) {
                    when (fane) {
                        0 -> Veggside(m) { full = true }
                        1 -> Fugleside(m) { m.spiller.pause(); latin = it.latin }
                        else -> Statistikkside(m) { latin = it.latin }
                    }
                }
            }
        }
    }
    val vegg = m.vegg
    if (full && vegg != null) Fullskjerm(m, vegg) { full = false }
}

@Composable
private fun Oppsettside(m: Modell, lukk: () -> Unit) {
    var adresse by rememberSaveable { mutableStateOf(m.server.adresse.removePrefix("http://")) }
    var token by remember { mutableStateOf(m.server.token) }
    BackHandler(onBack = lukk)
    Scaffold(topBar = {
        TopAppBar(title = { Text("Server") }, navigationIcon = { Ikonknapp(R.drawable.tilbake, "Tilbake", lukk) })
    }) { kant ->
        Column(
            Modifier.padding(kant).imePadding().verticalScroll(rememberScrollState()).padding(16.dp),
            Arrangement.spacedBy(16.dp),
        ) {
            OutlinedTextField(
                adresse, { adresse = it }, Modifier.fillMaxWidth(), label = { Text("Adresse og port") }, singleLine = true,
                keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = KeyboardType.Uri),
            )
            OutlinedTextField(
                token, { token = it }, Modifier.fillMaxWidth(), label = { Text("Token") }, singleLine = true,
                visualTransformation = PasswordVisualTransformation(),
                keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, keyboardType = KeyboardType.Password),
            )
            Text("Telefonen må være på samme nett som serveren, eller koblet til med VPN.", style = MaterialTheme.typography.bodyMedium)
            Button({ m.server.lagre(adresse, token); m.hent(); lukk() }, Modifier.fillMaxWidth(), enabled = adresse.isNotBlank()) { Text("Lagre") }
            m.brett?.let { Text(it, color = MaterialTheme.colorScheme.onSurfaceVariant) }
        }
    }
}

/** «‹ 19. des. ›», felles for Veggen og Fugler. Trykk på datoen åpner kalenderen. */
@Composable
fun Dagvelger(m: Modell) {
    var kalender by rememberSaveable { mutableStateOf(false) }
    Velger(
        tekst = m.dag.kort().stor(),
        forrige = "Forrige dag" to { m.velg(m.dag.minusDays(1)) }.takeIf { m.dag > m.første },
        neste = "Neste dag" to { m.velg(m.dag.plusDays(1)) }.takeIf { m.valgt != null },
        trykk = { kalender = true },
    )
    if (kalender) {
        val iDag = LocalDate.now()
        // Kalenderen regner i UTC, uansett hvor telefonen er.
        fun LocalDate.ms() = atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
        val valg = rememberDatePickerState(
            initialSelectedDateMillis = m.dag.ms(),
            yearRange = m.første.year..iDag.year,
            selectableDates = object : SelectableDates {
                override fun isSelectableDate(utcTimeMillis: Long) = utcTimeMillis in m.første.ms()..iDag.ms()
            },
        )
        DatePickerDialog(
            onDismissRequest = { kalender = false },
            confirmButton = {
                TextButton({
                    valg.selectedDateMillis?.let { m.velg(Instant.ofEpochMilli(it).atZone(ZoneOffset.UTC).toLocalDate()) }
                    kalender = false
                }) { Text("Vis dagen") }
            },
            dismissButton = { TextButton({ m.velg(iDag); kalender = false }) { Text("I dag") } },
        ) { DatePicker(valg, showModeToggle = false) }
    }
}

@Composable
fun Velger(tekst: String, forrige: Pair<String, (() -> Unit)?>, neste: Pair<String, (() -> Unit)?>, trykk: (() -> Unit)? = null) {
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(8.dp), Alignment.CenterVertically) {
        FilledTonalIconButton({ forrige.second?.invoke() }, enabled = forrige.second != null) {
            Icon(painterResource(R.drawable.venstre), forrige.first)
        }
        if (trykk != null) {
            FilledTonalButton(trykk, Modifier.weight(1f)) {
                Icon(painterResource(R.drawable.kalender), null, Modifier.size(20.dp))
                Spacer(Modifier.width(8.dp))
                Text(tekst, style = MaterialTheme.typography.titleMedium)
            }
        } else {
            Text(tekst, Modifier.weight(1f), textAlign = TextAlign.Center, style = MaterialTheme.typography.titleMedium)
        }
        FilledTonalIconButton({ neste.second?.invoke() }, enabled = neste.second != null) {
            Icon(painterResource(R.drawable.hoeyre), neste.first)
        }
    }
}

@Composable
fun Ikonknapp(ikon: Int, navn: String, trykk: () -> Unit) = IconButton(trykk) { Icon(painterResource(ikon), navn) }

@Composable
fun Lydknapp(m: Modell, opptak: String, navn: String) {
    val spiller = m.spiller.fil == opptak
    FilledTonalIconButton({ m.spill(opptak) }) {
        Icon(painterResource(if (spiller) R.drawable.pause else R.drawable.spill), if (spiller) "Pause $navn" else "Spill av $navn")
    }
}

/** Tegningen på hvit bunn, eller et fuglemerke for arter uten. */
@Composable
fun Fuglebilde(m: Modell, slug: String, side: Dp) {
    val b by produceState<Bitmap?>(null, slug, m.logg) { value = m.tegning(slug, stor = false) }
    Box(Modifier.size(side).clip(RoundedCornerShape(12.dp)).background(if (b == null) Color.Transparent else Color.White), Alignment.Center) {
        b?.let { Image(it.asImageBitmap(), null, Modifier.fillMaxSize().padding(4.dp), contentScale = ContentScale.Fit) }
            ?: Icon(painterResource(R.drawable.fugl), null, Modifier.size(side * 0.6f), MaterialTheme.colorScheme.outline)
    }
}

@Composable
fun Tomt(tekst: String) = Text(
    tekst, Modifier.fillMaxWidth().padding(vertical = 64.dp),
    MaterialTheme.colorScheme.onSurfaceVariant, textAlign = TextAlign.Center,
)
