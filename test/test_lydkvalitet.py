"""Suset fra mikrofonen i oktober 2026 ga en uke med falsk dvergspett.
Tallene er medianene som ble maalt da, se tools/lydkvalitet.py."""

import pytest

import lydkvalitet as lk


def opptak(rms_dbfs: float, crest: float) -> dict:
    rms = 10 ** (rms_dbfs / 20)
    return {"rms_dbfs": rms_dbfs, "rms": rms, "peak999": rms * 10 ** (crest / 20)}


FRISK = opptak(-57, 15)
SUS = opptak(-32, 11.5)
REGN = opptak(-34, 19)


def test_crest_regnes_i_db():
    assert lk.crest_db(opptak(-40, 12)) == pytest.approx(12)
    assert lk.crest_db({}) is None
    assert lk.crest_db({"rms": 0, "peak999": 0.1}) is None


@pytest.mark.parametrize("lyd, ventet", [(FRISK, False), (SUS, True), (REGN, False)])
def test_en_hel_dag_av_samme_slag(lyd, ventet):
    assert lk.sus([lyd] * 6) == [ventet] * 6


def test_en_naer_fugl_mellom_stille_naboer_er_ikke_sus():
    # Dompapen 7. okt kl. 09:39: -41 dBFS og crest 12, med naboer paa -55.
    stille = opptak(-55, 15)
    assert not any(lk.sus([stille, stille, opptak(-41, 12), stille, stille]))


def test_opptak_uten_maalinger_forsvinner_ikke():
    assert lk.sus([None, SUS, SUS, SUS])[0] is False


@pytest.mark.parametrize("i_sus, rene, ventet", [
    (56, 2, True), (8, 2, True), (7, 3, False), (0, 3, False),
])
def test_art_hoert_i_suset(i_sus, rene, ventet):
    assert lk.hoert_i_suset(i_sus, rene) is ventet


def test_stoeygulv_krever_nok_opptak():
    assert lk.stoeygulv([{"audio": SUS}] * (lk.VAKT_N - 1)) is None
    assert lk.stoeygulv([{"audio": SUS}] * lk.VAKT_N)["hveser"] is True
    assert lk.stoeygulv([{"audio": FRISK}] * lk.VAKT_N)["hveser"] is False


def test_lyden_er_daarlig_fra_halvparten():
    assert lk.lyd_daarlig({"sessions_today": 10, "hvesende_opptak": 5})
    assert not lk.lyd_daarlig({"sessions_today": 10, "hvesende_opptak": 4})
    assert not lk.lyd_daarlig({"sessions_today": 0})
