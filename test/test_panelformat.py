"""Panelet tar imot 960 000 byte med to piksler i hver. Bytter nibblene plass,
blir hele bildet speilvendt parvis, og det ser en foerst paa veggen."""

import numpy as np
import pytest
from PIL import Image

import send_to_frame as sf


def test_venstre_piksel_ligger_i_hoey_nibble():
    assert sf.pack(np.array([[0x1, 0x3, 0x6, 0x0]], dtype=np.uint8)) == bytes([0x13, 0x60])


def test_full_ramme_er_960000_byte():
    hvit = np.ones((sf.HEIGHT, sf.WIDTH), dtype=np.uint8)
    assert len(sf.pack(hvit)) == sf.FB_SIZE == 960_000


@pytest.mark.parametrize("modus", ["none", "atkinson", "floyd"])
@pytest.mark.parametrize("kode, rgb", sf.PALETTE)
def test_rene_palettfarger_dithres_ikke(modus, kode, rgb):
    # Derfor kan teksten paa fuglesiden staa skarpt: den er tegnet i disse seks.
    assert (sf.convert(Image.new("RGB", (8, 8), rgb), modus) == kode).all()


@pytest.mark.parametrize("modus", ["none", "floyd", "atkinson", "ordered", "bluenoise"])
def test_bare_gyldige_koder_ut(modus):
    x = np.linspace(0, 255, 16 * 16 * 3).reshape(16, 16, 3).astype(np.uint8)
    assert set(np.unique(sf.convert(Image.fromarray(x), modus))) <= set(sf.CODES.tolist())


def test_ukjent_modus_sier_fra():
    with pytest.raises(ValueError, match="Ukjent modus"):
        sf.convert(Image.new("RGB", (2, 2)), "sepia")
