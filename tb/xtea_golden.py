#!/usr/bin/env python3
"""Golden model XTEA untuk tubes (enkripsi 64-bit, kunci 128-bit, 32 round).

Konvensi byte (HARUS sama dengan RTL): big-endian.
  plaintext  = 8 byte  -> v0 = byte[0..3], v1 = byte[4..7]
  key        = 16 byte -> k[0..3] = tiap 4 byte, big-endian
  ciphertext = c0 (4 byte) lalu c1 (4 byte), big-endian

Pemakaian:
  python3 xtea_golden.py                 # self-test + cetak vektor
  python3 xtea_golden.py --gen 100       # tulis vectors.txt
"""
import argparse
import random

MASK = 0xFFFFFFFF
DELTA = 0x9E3779B9


def encrypt_words(v0, v1, k, rounds=32):
    s = 0
    for _ in range(rounds):
        v0 = (v0 + ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (s + k[s & 3]))) & MASK
        s = (s + DELTA) & MASK
        v1 = (v1 + ((((v0 << 4) ^ (v0 >> 5)) + v0) ^ (s + k[(s >> 11) & 3]))) & MASK
    return v0, v1


def decrypt_words(v0, v1, k, rounds=32):
    s = (DELTA * rounds) & MASK
    for _ in range(rounds):
        v1 = (v1 - ((((v0 << 4) ^ (v0 >> 5)) + v0) ^ (s + k[(s >> 11) & 3]))) & MASK
        s = (s - DELTA) & MASK
        v0 = (v0 - ((((v1 << 4) ^ (v1 >> 5)) + v1) ^ (s + k[s & 3]))) & MASK
    return v0, v1


def encrypt_bytes(pt: bytes, key: bytes) -> bytes:
    assert len(pt) == 8 and len(key) == 16
    k = [int.from_bytes(key[i:i + 4], "big") for i in range(0, 16, 4)]
    v0 = int.from_bytes(pt[0:4], "big")
    v1 = int.from_bytes(pt[4:8], "big")
    c0, c1 = encrypt_words(v0, v1, k)
    return c0.to_bytes(4, "big") + c1.to_bytes(4, "big")


FIXED = [
    ("00000000000000000000000000000000", "0000000000000000"),
    ("000102030405060708090a0b0c0d0e0f", "4142434445464748"),
    ("000102030405060708090a0b0c0d0e0f", "0000000000000000"),
    ("0123456789abcdeffedcba9876543210", "0011223344556677"),
    ("ffffffffffffffffffffffffffffffff", "ffffffffffffffff"),
]


def self_test():
    rnd = random.Random(1)
    for _ in range(1000):
        k = [rnd.getrandbits(32) for _ in range(4)]
        v = (rnd.getrandbits(32), rnd.getrandbits(32))
        assert decrypt_words(*encrypt_words(*v, k), k) == v
    print("roundtrip enkripsi/dekripsi: OK")
    for kh, ph in FIXED:
        ct = encrypt_bytes(bytes.fromhex(ph), bytes.fromhex(kh)).hex()
        print(f"key={kh} pt={ph} ct={ct}")


def gen(n, path="vectors.txt"):
    rnd = random.Random(2026)
    rows = list(FIXED)
    for _ in range(n):
        rows.append((rnd.getrandbits(128).to_bytes(16, "big").hex(),
                     rnd.getrandbits(64).to_bytes(8, "big").hex()))
    with open(path, "w") as f:
        for kh, ph in rows:
            ct = encrypt_bytes(bytes.fromhex(ph), bytes.fromhex(kh)).hex()
            f.write(f"{kh} {ph} {ct}\n")   # key plaintext ciphertext (hex)
    print(f"{len(rows)} vektor ditulis ke {path}")


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--gen", type=int, metavar="N")
    a = ap.parse_args()
    gen(a.gen) if a.gen else self_test()
