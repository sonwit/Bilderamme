"""Regresjon for dobbeltopptakene 29. august 2026: utedelen vaaknet for tidlig
og tok opp det samme slottet to ganger. Simuleringen ligger i tools/."""

import importlib.util
import pathlib

import pytest

# Lastes paa sti: scriptet i tools/ har samme navn som denne filen.
_sti = pathlib.Path(__file__).parents[1] / "tools" / "test_neste_slott.py"
_spec = importlib.util.spec_from_file_location("slottsimulering", _sti)
simulering = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(simulering)


def test_uten_margin_oppstaar_feilen():
    assert simulering.spill_av(20, margin=False)[1] > 0


@pytest.mark.parametrize("steg", [10, 20, 60])
def test_med_margin_blir_det_ingen_dubletter(steg):
    oekter, dubletter = simulering.spill_av(steg, margin=True)
    assert oekter > 0
    assert dubletter == 0
