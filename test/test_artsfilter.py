"""Hvilke arter som faar en linje paa veggen, og hva de heter."""

import json
import pathlib

import artsstatistikk
import bird_names
import render_daily_panel as panel

DATA = pathlib.Path(__file__).parent / "data" / "birds-2026-08-28.json"


def art(navn: str, sikkerhet: float, oekter: int = 1) -> dict:
    return {"scientific_name": navn, "confidence": sikkerhet, "sessions": oekter,
            "detections": oekter}


def navn(arter: list[dict]) -> list[str]:
    return [a["scientific_name"] for a in arter]


def test_svak_art_i_en_oekt_havner_i_fotnoten():
    sikre, mulige = panel.split_species([art("Parus major", 0.9), art("Pica pica", 0.4)])
    assert navn(sikre) == ["Parus major"]
    assert navn(mulige) == ["Pica pica"]


def test_to_oekter_holder_selv_om_scoren_er_lav():
    assert navn(panel.split_species([art("Pica pica", 0.4, 2)])[0]) == ["Pica pica"]


def test_blokkert_art_vises_ingen_steder():
    assert panel.split_species([art("Porzana porzana", 0.91, 80)]) == ([], [])


def test_sikkerhet_slaar_belegg():
    # Myrriksa la seg oeverst med fire svake treff da listen var sortert paa belegg.
    arter = [art("Pica pica", 0.58, 4), art("Parus major", 0.9, 1)]
    assert navn(panel.split_species(arter)[0])[0] == "Parus major"
    assert navn(panel.split_species(arter, sortering="belegg")[0])[0] == "Pica pica"


def test_arter_over_taket_gaar_til_fotnoten():
    arter = [art(f"Art nr{i}", 0.9 - i / 100) for i in range(5)]
    sikre, resten = panel.split_species(arter, max_rows=3)
    assert (len(sikre), len(resten)) == (3, 2)


def test_ingen_art_forsvinner_fra_en_ekte_dag():
    arter = json.loads(DATA.read_text(encoding="utf-8"))["species"]
    sikre, mulige = panel.split_species(arter)
    ventet = {a["scientific_name"] for a in arter} - panel.BLOKKERT
    assert set(navn(sikre + mulige)) == ventet


def test_norsk_navn_og_reserve():
    assert bird_names.norwegian_name("Larus argentatus") == "Gråmåke"
    assert bird_names.norwegian_name("Ukjentus fuglus", "Mystery bird") == "Mystery bird"
    assert bird_names.length_cm("Ukjentus fuglus") == bird_names.STANDARD_LENGDE


def test_statistikken_teller_ikke_arter_hoert_i_sus(tmp_path):
    def linje(dato, nr, rms, peak999, arter):
        return json.dumps({"date": dato, "recorded_at": f"{dato}T{nr:02d}:00:00",
                           "audio": {"rms": 10 ** (rms / 20), "rms_dbfs": rms,
                                     "peak999": 10 ** (peak999 / 20)},
                           "species": arter})
    spett = [{"scientific_name": "Dryobates minor", "confidence": 0.8}]
    meis = [{"scientific_name": "Parus major", "confidence": 0.9}]
    linjer = [linje("2026-10-10", i, -32, -20.5, spett) for i in range(5)]
    linjer += [linje("2026-10-02", i, -57, -42, meis) for i in range(5)]
    logg = tmp_path / "observations.jsonl"
    logg.write_text("\n".join([*linjer, "{avkuttet linje"]), encoding="utf-8")

    ut = artsstatistikk.regn(str(logg))
    assert ut["dager_med_opptak"] == 2
    assert list(ut["arter"]) == ["Parus major"]
    assert ut["arter"]["Parus major"]["dager"] == 1
