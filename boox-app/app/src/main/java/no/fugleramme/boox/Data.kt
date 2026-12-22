package no.fugleramme.boox

import org.json.JSONArray
import org.json.JSONObject
import java.time.DateTimeException
import java.time.LocalDate
import java.time.YearMonth
import java.time.format.DateTimeFormatter
import java.time.format.TextStyle
import java.util.Locale

/** Ett opptak en art er hørt i. */
class Hort(val dato: LocalDate, val tid: String, val sikkerhet: Double, val lydfil: String?) {
    val time get() = tid.take(2).toIntOrNull()?.takeIf { it in 0..23 }
}

/** Alt hagen vet om én art. Opptakene står i rekkefølge, eldste først. */
class Art(val latin: String, val norsk: String, val opptak: List<Hort>) {
    val slug get() = slug(latin)
    val dager = opptak.map { it.dato }.distinct()
    val timer = døgn(opptak)

    fun paa(dag: LocalDate) = opptak.filter { it.dato == dag }
    fun forrige(dag: LocalDate) = dager.lastOrNull { it < dag }

    /** Opptaket der den er sikrest, så lenge serveren har lyden (21 dager). */
    fun lydfil(dag: LocalDate) = paa(dag).filter { it.lydfil != null }.maxByOrNull { it.sikkerhet }?.lydfil
}

class Bilde(val navn: String, val emne: String, val naar: String) {
    val dato get() = dato(naar.take(10))
}

/** Svaret fra /api/fugler, ordnet per art. */
class Logg(json: String) {
    val arter: List<Art>

    init {
        val rot = JSONObject(json)
        val navn = rot.getJSONObject("arter")
        val treff = HashMap<String, MutableList<Hort>>()
        for (o in rot.getJSONArray("opptak").objekter()) {
            val dato = dato(o.optString("d")) ?: continue
            val a = o.getJSONArray("a")
            for (i in 0 until a.length()) {
                val t = a.getJSONArray(i)
                if (t.getDouble(1) < SIKKER) continue
                treff.getOrPut(t.getString(0)) { mutableListOf() } +=
                    Hort(dato, o.optString("t"), t.getDouble(1), o.getString("f").takeIf { o.optBoolean("lyd") })
            }
        }
        arter = treff.map { (latin, h) ->
            Art(latin, navn.optJSONObject(latin)?.optString("norsk") ?: latin, h.sortedWith(compareBy({ it.dato }, { it.tid })))
        }
    }

    val første = arter.minOfOrNull { it.dager.first() }

    /** I dag, eller i går før morgenens første fugl. */
    val siste = arter.maxOfOrNull { it.dager.last() }

    /** Den som ble hørt sist, står øverst. */
    fun paa(dag: LocalDate) = arter.filter { dag in it.dager }
        .sortedWith(compareByDescending<Art> { it.paa(dag).last().tid }.thenBy { it.norsk })

    companion object {
        /** Samme grense som dagsoversikten på serveren (SIKKER i dag.py). */
        const val SIKKER = 0.5
    }
}

/** Tallene for én måned. */
class Statistikk(logg: Logg, val måned: YearMonth) {
    class Rad(val art: Art, val opptak: List<Hort>) {
        val dager = opptak.map { it.dato }.distinct().size
    }

    val rader = logg.arter.map { a -> Rad(a, a.opptak.filter { YearMonth.from(it.dato) == måned }) }
        .filter { it.opptak.isNotEmpty() }
        .sortedWith(compareByDescending<Rad> { it.opptak.size }.thenByDescending { it.dager }.thenBy { it.art.norsk })

    /** Opptak med minst én sikker fugl. To arter i samme opptak teller én gang. */
    private val opptak = rader.flatMap { it.opptak }.distinctBy { it.dato to it.tid }
    val antallOpptak = opptak.size
    val timer = døgn(opptak)

    /** Den første måneden er alt nytt, og da sier listen ingenting. */
    val nye = if (logg.første?.let(YearMonth::from) == måned) emptyList()
        else rader.filter { YearMonth.from(it.art.dager.first()) == måned }.sortedBy { it.art.dager.first() }

    val travlest = rader.flatMap { r -> r.opptak.map { it.dato }.distinct() }
        .groupingBy { it }.eachCount().maxWithOrNull(compareBy({ it.value }, { it.key }))

    companion object {
        /** Antall arter i hver måned med fugl, eldste først. */
        fun måneder(logg: Logg) = logg.arter
            .flatMap { a -> a.dager.map(YearMonth::from).distinct() }
            .groupingBy { it }.eachCount().toSortedMap().toList()

        /**
         * Faste gjester som har vært stille i over en måned. Hørt minst fem
         * dager, ellers blir listen full av arter som bare fløy forbi.
         */
        fun borte(logg: Logg, iDag: LocalDate = LocalDate.now()) = logg.arter
            .filter { it.dager.size >= 5 && it.dager.last() < iDag.minusDays(30) }
            .sortedByDescending { it.dager.last() }
    }
}

fun lesArkiv(json: String) = JSONObject(json).getJSONArray("images").objekter()
    .map { Bilde(it.getString("name"), it.getString("subject"), it.getString("when")) }

fun slug(latin: String) = latin.lowercase(Locale.ROOT).replace(' ', '-')

private fun døgn(opptak: List<Hort>) = IntArray(24).also { t -> opptak.forEach { h -> h.time?.let { t[it]++ } } }.toList()

private fun JSONArray.objekter() = (0 until length()).map(::getJSONObject)

private val NORSK: Locale = Locale.forLanguageTag("nb-NO")

fun dato(iso: String): LocalDate? = try { LocalDate.parse(iso) } catch (_: DateTimeException) { null }

/** «i dag», «i går» eller «19. des.» */
fun LocalDate.kort(): String = when (this) {
    LocalDate.now() -> "i dag"
    LocalDate.now().minusDays(1) -> "i går"
    else -> "$dayOfMonth. ${month.getDisplayName(TextStyle.SHORT, NORSK)}"
}

/** «27. juli 2026» */
fun LocalDate.lang(): String = format(DateTimeFormatter.ofPattern("d. MMMM yyyy", NORSK))

/** «Desember 2026» */
fun YearMonth.lang() = format(DateTimeFormatter.ofPattern("LLLL yyyy", NORSK)).stor()
fun YearMonth.kort(): String = month.getDisplayName(TextStyle.SHORT, NORSK)

fun String.stor() = replaceFirstChar { it.titlecase(NORSK) }
