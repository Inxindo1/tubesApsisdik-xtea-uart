#!/usr/bin/env python3
"""Buat tb/vectors_fixedkey.txt: vektor dengan kunci tetap (sama dengan KEY di xtea_stream)."""
import random
from xtea_golden import encrypt_bytes

KEY = "000102030405060708090a0b0c0d0e0f"
rnd = random.Random(7)
with open("tb/vectors_fixedkey.txt", "w") as f:
    pts = ["4142434445464748", "0000000000000000", "ffffffffffffffff"]
    pts += [rnd.getrandbits(64).to_bytes(8, "big").hex() for _ in range(50)]
    for ph in pts:
        ct = encrypt_bytes(bytes.fromhex(ph), bytes.fromhex(KEY)).hex()
        f.write(f"{KEY} {ph} {ct}\n")
print(f"{len(pts)} vektor ditulis ke tb/vectors_fixedkey.txt")
