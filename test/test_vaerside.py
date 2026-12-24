"""Vaeret paa reservesiden: tekst og doegnsummer, uten nett."""

import datetime as dt

import pytest

import vaerside as v


@pytest.mark.parametrize("t, tekst", [(-0.4, "0°"), (0.4, "0°"), (-3.6, "-4°"), (12.2, "12°")])
def test_grader_skriver_aldri_minus_null(t, tekst):
    assert v.grader(t) == tekst


def test_nedboer_med_komma():
    assert v.mm_tekst(1.25 + 0.01) == "1,3 mm"


def test_torden_legges_til():
    assert v.beskrivelse("rainandthunder") == v.beskrivelse("rain") + " og torden"
    assert v.beskrivelse("tullball_day") == "Skiftende vær"


def punkt(tid: str, temp: float, **blokker) -> dict:
    return {"time": tid, "data": {
        "instant": {"details": {"air_temperature": temp, "wind_speed": 3.0,
                                "wind_from_direction": 180}},
        **{f"next_{k}_hours": {"summary": {"symbol_code": s},
                               "details": {"precipitation_amount": mm}}
           for k, (s, mm) in ((n.removeprefix("t"), b) for n, b in blokker.items())}}}


def test_doegnet_teller_ikke_nedboer_to_ganger():
    varsel = {"properties": {"timeseries": [
        punkt("2026-10-18T10:00:00Z", 6, t1=("rain", 1.0), t6=("rain", 5.0)),
        punkt("2026-10-18T11:00:00Z", 8, t1=("rain", 0.5), t6=("heavyrain", 5.0)),
        punkt("2026-10-18T12:00:00Z", 7, t6=("cloudy", 2.0)),
    ]}}
    ps = v.punkter(varsel)
    d = v.dagsoversikt(ps, ps[0]["t"].date())
    # Timesverdier der de finnes, seks-timersblokken bare der de mangler.
    assert d["mm"] == pytest.approx(3.5)
    assert (d["min"], d["maks"]) == (6, 8)
    assert v.dagsoversikt(ps, dt.date(2020, 1, 1)) is None
