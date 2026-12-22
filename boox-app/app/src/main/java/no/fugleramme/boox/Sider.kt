package no.fugleramme.boox

import android.content.Intent
import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.detectTransformGestures
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import androidx.core.content.FileProvider
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.time.YearMonth

private val KANT = PaddingValues(16.dp, 8.dp, 16.dp, 24.dp)

// ---------------------------------------------------------------- Veggen

@Composable
fun Veggside(m: Modell, åpne: () -> Unit) {
    val vegg = m.vegg
    val bilde = veggbilde(m, vegg)
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(KANT), Arrangement.spacedBy(12.dp)) {
        Dagvelger(m)
        when {
            bilde != null && vegg != null -> {
                Image(
                    bilde.asImageBitmap(), "${vegg.emne}, vis i full skjerm",
                    Modifier.fillMaxWidth().clip(RoundedCornerShape(12.dp)).clickable(onClick = åpne),
                    contentScale = ContentScale.FillWidth,
                )
                Column {
                    Text(vegg.emne, style = MaterialTheme.typography.titleMedium)
                    Text("${vegg.dato?.kort()?.stor() ?: ""} ${vegg.naar.drop(11)}", color = MaterialTheme.colorScheme.onSurfaceVariant)
                }
            }
            vegg != null || (m.arkiv == null && m.henter) -> Tomt("Henter bildet …")
            m.valgt != null -> Tomt("Ikke noe bilde denne dagen")
            else -> Tomt("Ikke noe bilde ennå")
        }
    }
}

@Composable
private fun veggbilde(m: Modell, vegg: Bilde?): Bitmap? {
    // key: et nytt bilde skal ikke vise det gamle mens det lastes.
    return key(vegg?.navn) {
        produceState<Bitmap?>(null, m.arkiv) { value = vegg?.let { m.bilde("arkiv/${it.navn}", 1600) } }.value
    }
}

@Composable
fun Fullskjerm(m: Modell, vegg: Bilde, lukk: () -> Unit) {
    val ctx = LocalContext.current
    val kø = rememberCoroutineScope()
    val bilde = veggbilde(m, vegg)
    var skala by remember { mutableFloatStateOf(1f) }
    var flytt by remember { mutableStateOf(Offset.Zero) }
    Dialog(lukk, DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false)) {
        Box(Modifier.fillMaxSize().background(Color.Black)) {
            bilde?.let {
                Image(
                    it.asImageBitmap(), vegg.emne,
                    Modifier.fillMaxSize()
                        .pointerInput(Unit) {
                            detectTransformGestures { _, pan, zoom, _ ->
                                skala = (skala * zoom).coerceIn(1f, 5f)
                                val x = size.width * (skala - 1) / 2
                                val y = size.height * (skala - 1) / 2
                                flytt = Offset((flytt.x + pan.x).coerceIn(-x, x), (flytt.y + pan.y).coerceIn(-y, y))
                            }
                        }
                        .pointerInput(Unit) {
                            detectTapGestures(onDoubleTap = { skala = if (skala > 1f) 1f else 2.5f; flytt = Offset.Zero })
                        }
                        .graphicsLayer { scaleX = skala; scaleY = skala; translationX = flytt.x; translationY = flytt.y },
                    contentScale = ContentScale.Fit,
                )
            }
            Row(
                Modifier.align(Alignment.BottomCenter).safeDrawingPadding().padding(24.dp, 12.dp),
                Arrangement.spacedBy(12.dp), Alignment.CenterVertically,
            ) {
                Button(lukk, Modifier.weight(1f).height(52.dp), colors = ButtonDefaults.buttonColors(Color.White, Color.Black)) {
                    Icon(painterResource(R.drawable.lukk), null)
                    Spacer(Modifier.width(8.dp))
                    Text("Lukk", style = MaterialTheme.typography.titleMedium)
                }
                FilledIconButton(
                    {
                        kø.launch {
                            // Bildet er alt vist, så filen ligger der. Er den ryddet bort, hentes den på nytt.
                            val fil = withContext(Dispatchers.IO) { runCatching { m.server.fil("arkiv/${vegg.navn}") }.getOrNull() } ?: return@launch
                            val uri: Uri = FileProvider.getUriForFile(ctx, "${ctx.packageName}.filer", fil)
                            val send = Intent(Intent.ACTION_SEND).setType("image/png").putExtra(Intent.EXTRA_STREAM, uri)
                                .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            send.clipData = android.content.ClipData.newRawUri(null, uri)
                            ctx.startActivity(Intent.createChooser(send, null))
                        }
                    },
                    Modifier.size(52.dp),
                    colors = IconButtonDefaults.filledIconButtonColors(Color(0xFF444444), Color.White),
                ) { Icon(painterResource(R.drawable.del), "Del") }
            }
        }
    }
}

// ---------------------------------------------------------------- Fugler

@Composable
fun Fugleside(m: Modell, åpne: (Art) -> Unit) {
    val dag = m.fugledag
    val fugler = remember(m.logg, dag) { dag?.let { m.logg?.paa(it) }.orEmpty() }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = KANT) {
        item { Dagvelger(m) }
        if (fugler.isEmpty()) item {
            Tomt(if (m.logg == null && m.henter) "Henter fuglene …" else if (m.valgt != null) "Ingen fugler hørt denne dagen" else "Ingen fugler ennå")
        }
        items(fugler, key = { it.latin }) { a ->
            Row(Modifier.fillMaxWidth().clickable { åpne(a) }.padding(vertical = 10.dp), Arrangement.spacedBy(14.dp), Alignment.CenterVertically) {
                Fuglebilde(m, a.slug, 84.dp)
                Column(Modifier.weight(1f)) {
                    Text(a.norsk, style = MaterialTheme.typography.titleMedium)
                    Text(a.latin, fontStyle = FontStyle.Italic, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodyMedium)
                    Text("Hørt ${liste(a.paa(dag!!).map { it.tid }.distinct())}", style = MaterialTheme.typography.bodySmall)
                    Text(
                        a.forrige(dag)?.let { "Før det ${it.kort()}" } ?: "Første gang i hagen",
                        color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall,
                    )
                }
                a.lydfil(dag!!)?.let { Lydknapp(m, it, a.norsk) }
            }
            HorizontalDivider()
        }
    }
}

private fun liste(ord: List<String>) =
    if (ord.size < 2) ord.joinToString() else ord.dropLast(1).joinToString() + " og " + ord.last()

@Composable
fun Artside(m: Modell, art: Art) {
    val stor by produceState<Bitmap?>(null, art.slug) { value = m.tegning(art.slug, stor = true) }
    val nett = androidx.compose.ui.platform.LocalUriHandler.current
    LazyColumn(Modifier.fillMaxSize(), contentPadding = KANT) {
        item {
            Column(Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
                stor?.let {
                    Image(
                        it.asImageBitmap(), "Tegning av ${art.norsk}",
                        Modifier.fillMaxWidth().height(300.dp).clip(RoundedCornerShape(20.dp)).background(Color.White).padding(12.dp),
                        contentScale = ContentScale.Fit,
                    )
                } ?: Icon(painterResource(R.drawable.fugl), null, Modifier.size(160.dp), MaterialTheme.colorScheme.outline)
                Text(art.latin, fontStyle = FontStyle.Italic, color = MaterialTheme.colorScheme.onSurfaceVariant)
            }
        }
        overskrift("I hagen")
        item { art.opptak.last().let { Linje("Hørt sist", "${it.dato.kort()} ${it.tid}") } }
        item { Linje("Første gang", art.dager.first().lang()) }
        item { Linje("Hørt på", dager(art.dager.size)) }
        overskrift("Når på døgnet")
        item { Døgngraf(art.timer) }
        overskrift("Siste opptak")
        items(art.opptak.takeLast(20).reversed()) { h ->
            Row(Modifier.fillMaxWidth().heightIn(min = 56.dp), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("${h.dato.kort()} ${h.tid}")
                    Text("${Math.round(h.sikkerhet * 100)} % sikker", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
                }
                h.lydfil?.let { Lydknapp(m, it, "opptaket ${h.dato.kort()} ${h.tid}") }
            }
            HorizontalDivider()
        }
        item { Text("Lyden finnes i 21 dager.", Modifier.padding(vertical = 8.dp), MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall) }
        item {
            // Søket går rett til artikkelen når det latinske navnet finnes der.
            TextButton({ runCatching { nett.openUri("https://no.wikipedia.org/w/index.php?search=" + Uri.encode(art.latin)) } }) {
                Text("Les om arten på Wikipedia")
            }
        }
    }
}

// ---------------------------------------------------------------- Statistikk

@Composable
fun Statistikkside(m: Modell, åpne: (Art) -> Unit) {
    val logg = m.logg
    var valgt by rememberSaveable { mutableStateOf(YearMonth.now().toString()) }
    val måned = YearMonth.parse(valgt)
    if (logg == null) {
        // Rullbar, så det går an å dra for å hente på nytt.
        Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) { Tomt(if (m.henter) "Henter fuglene …" else "Ingen fugler ennå") }
        return
    }
    val s = remember(logg, måned) { Statistikk(logg, måned) }
    val måneder = remember(logg) { Statistikk.måneder(logg) }
    val borte = remember(logg) { Statistikk.borte(logg) }
    LazyColumn(Modifier.fillMaxSize(), contentPadding = KANT) {
        item {
            Velger(
                måned.lang(),
                "Forrige måned" to { valgt = måned.minusMonths(1).toString() }.takeIf { måneder.isNotEmpty() && måned > måneder.first().first },
                "Neste måned" to { valgt = måned.plusMonths(1).toString() }.takeIf { måned < YearMonth.now() },
            )
        }
        if (s.rader.isEmpty()) {
            item { Tomt("Ingen fugler hørt denne måneden") }
        } else {
            item { Spacer(Modifier.height(8.dp)) }
            item { Linje("Arter", "${s.rader.size}") }
            item { Linje("Opptak med fugl", "${s.antallOpptak}") }
            s.travlest?.let { (dag, antall) -> item { Linje("Flest arter på én dag", "$antall, ${dag.kort()}") } }
            if (s.nye.isNotEmpty()) {
                overskrift("Nye i hagen")
                items(s.nye) { Artsrad(m, it.art, "Første gang ${it.art.dager.first().kort()}", åpne = åpne) }
            }
            overskrift("Oftest hørt")
            items(s.rader) { Artsrad(m, it.art, "${it.opptak.size} opptak på ${dager(it.dager)}", it.opptak.size.toFloat() / s.rader[0].opptak.size, åpne) }
            overskrift("Når på døgnet")
            item { Døgngraf(s.timer) }
        }
        overskrift("Arter per måned")
        item { Månedsgraf(måneder, måned) }
        if (borte.isNotEmpty()) {
            overskrift("Ikke hørt på over en måned")
            items(borte) { Artsrad(m, it, "Sist ${it.dager.last().kort()}", åpne = åpne) }
        }
    }
}

private fun dager(n: Int) = if (n == 1) "1 dag" else "$n dager"

private fun LazyListScope.overskrift(tekst: String) = item {
    Text(tekst, Modifier.padding(top = 24.dp, bottom = 8.dp), style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
}

@Composable
private fun Linje(navn: String, verdi: String) {
    Row(Modifier.fillMaxWidth().padding(vertical = 10.dp)) {
        Text(navn, Modifier.weight(1f))
        Text(verdi, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
    HorizontalDivider()
}

@Composable
private fun Artsrad(m: Modell, art: Art, tekst: String, andel: Float? = null, åpne: (Art) -> Unit) {
    Row(Modifier.fillMaxWidth().clickable { åpne(art) }.padding(vertical = 6.dp), Arrangement.spacedBy(12.dp), Alignment.CenterVertically) {
        Fuglebilde(m, art.slug, 48.dp)
        Column(Modifier.weight(1f), Arrangement.spacedBy(3.dp)) {
            Text(art.norsk)
            andel?.let { Box(Modifier.fillMaxWidth(it.coerceAtLeast(0.02f)).height(6.dp).clip(RoundedCornerShape(3.dp)).background(MaterialTheme.colorScheme.primary)) }
            Text(tekst, color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
        }
    }
}

/** Opptak time for time gjennom døgnet. */
@Composable
private fun Døgngraf(timer: List<Int>) {
    val farge = MaterialTheme.colorScheme.primary
    val strek = MaterialTheme.colorScheme.outlineVariant
    val topp = timer.max().coerceAtLeast(1)
    Column {
        Text("Flest: ${timer.max()} opptak kl. ${"%02d".format(timer.indexOf(timer.max()))}", color = MaterialTheme.colorScheme.onSurfaceVariant, style = MaterialTheme.typography.bodySmall)
        Canvas(Modifier.fillMaxWidth().height(110.dp).padding(top = 8.dp)) {
            val b = size.width / 24
            for (t in 0..24 step 6) drawLine(strek, Offset(t * b, 0f), Offset(t * b, size.height))
            timer.forEachIndexed { t, n ->
                val h = size.height * n / topp
                drawRoundRect(farge, Offset(t * b + b * 0.15f, size.height - h), Size(b * 0.7f, h), CornerRadius(3.dp.toPx()))
            }
            drawLine(strek, Offset(0f, size.height), Offset(size.width, size.height), 1.dp.toPx())
        }
        Row(Modifier.fillMaxWidth()) {
            for (t in listOf("00", "06", "12", "18")) Text(t, Modifier.weight(1f), style = MaterialTheme.typography.labelSmall)
        }
    }
}

@Composable
private fun Månedsgraf(måneder: List<Pair<YearMonth, Int>>, valgt: YearMonth) {
    val topp = måneder.maxOfOrNull { it.second } ?: return
    Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp), Alignment.Bottom) {
        måneder.takeLast(12).forEach { (måned, antall) ->
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                Text("$antall", style = MaterialTheme.typography.labelMedium)
                Box(
                    Modifier.fillMaxWidth().height((110f * antall / topp).dp).clip(RoundedCornerShape(4.dp))
                        .background(MaterialTheme.colorScheme.primary.copy(alpha = if (måned == valgt) 1f else 0.4f)),
                )
                Text(måned.kort(), textAlign = TextAlign.Center, maxLines = 1, style = MaterialTheme.typography.labelSmall)
            }
        }
    }
}
