"""Lytteplanen bestemmer naar utedelen vaakner. Feil her merkes foerst som et
tomt batteri eller et tapt morgenkor, saa reglene er spikret fast."""

import datetime as dt

import pytest

import lytteplan

OSLO = (59.91, 10.75)


def minutter(t: dt.time) -> int:
    return t.hour * 60 + t.minute


@pytest.mark.parametrize("dato, fasit", [
    (dt.date(2026, 6, 21), dt.time(3, 54)),
    (dt.date(2026, 12, 21), dt.time(9, 18)),
])
def test_soloppgang_i_oslo_treffer_almanakken(dato, fasit):
    assert abs(minutter(lytteplan.soloppgang(dato, *OSLO)) - minutter(fasit)) <= 5


def test_soloppgang_taaler_polarnatt_og_midnattssol():
    tromsoe = (69.65, 18.96)
    assert lytteplan.soloppgang(dt.date(2026, 12, 21), *tromsoe) == dt.time(11, 0)
    assert lytteplan.soloppgang(dt.date(2026, 6, 21), *tromsoe) == dt.time(0, 0)


@pytest.mark.parametrize("dato, timer", [
    (dt.date(2026, 3, 28), 1), (dt.date(2026, 3, 29), 2),
    (dt.date(2026, 10, 24), 2), (dt.date(2026, 10, 25), 1),
])
def test_sommertid_skifter_paa_siste_soendag(dato, timer):
    assert lytteplan._utc_offset_timer(dato) == timer


@pytest.mark.parametrize("volt, fint, grovt", [
    (4.06, 10, 20), (3.80, 10, 20), (3.79, 15, 30), (3.65, 15, 30),
    (3.64, 30, 60), (None, 30, 60),
])
def test_planen_trappes_ned_med_batteriet(volt, fint, grovt):
    assert lytteplan.trapp(volt)[1:] == (fint, grovt)


def test_intervallet_er_tettest_i_finvinduet():
    sol = dt.datetime.combine(dt.date(2026, 8, 29),
                              lytteplan.soloppgang(dt.date(2026, 8, 29)))
    start = sol - dt.timedelta(minutes=lytteplan.FOER_SOL_MIN)
    slutt = start + dt.timedelta(hours=lytteplan.VINDU_TIMER)
    minutt = dt.timedelta(minutes=1)

    def intervall(naa):
        return lytteplan.plan(naa, 4.0)["dawn_interval_min"]

    assert intervall(start - minutt) == 20
    assert intervall(start) == 10
    assert intervall(slutt - minutt) == 10
    assert intervall(slutt) == 20


def test_rev_roeper_dag_intervall_og_vindu():
    # 29. august er dag 241; 20 minutter, utenfor finvinduet.
    assert lytteplan.plan(dt.datetime(2026, 8, 29, 15, 0), 4.0)["rev"] == 241202


def test_lavere_spenning_gir_aldri_flere_oppvaakninger():
    for maaned in range(1, 13):
        dato = dt.date(2026, maaned, 15)
        n = [lytteplan.oekter_per_doegn(dato, v) for v in (4.0, 3.7, 3.5)]
        assert n == sorted(n, reverse=True)
