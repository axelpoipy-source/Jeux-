"""Allège un .pck déjà exporté sans changer un seul point ni un seul sommet : python3 outils/tasser_essai.py index.pck [pck de sortie]

Le moteur range chaque modèle par blocs de 4 Ko serrés chacun de leur côté : ce qui se répète d'un bloc à l'autre est
écrit à chaque fois. Ici, le même contenu est serré d'une pièce, au plus fort. Les images sans perte sont resserrées de
même. Chaque fichier est relu et comparé à l'original avant d'être gardé ; s'il ne gagne rien, il reste tel quel.
Demande : pip install zstandard pillow.
"""
import hashlib
import io
import os
import struct
import sys
from multiprocessing import Pool

import zstandard
from PIL import Image

BLOC = 1 << 22


def _deplier(b):
    """Le contenu d'un fichier serré du moteur (RSCC, blocs zstd)."""
    mode, bloc, total = struct.unpack_from('<III', b, 4)
    if mode != 2:
        return None
    n = total // bloc + 1
    tailles = struct.unpack_from('<%dI' % n, b, 16)
    p, r = 16 + 4 * n, []
    for i, t in enumerate(tailles):
        if i < n - 1 or total % bloc:
            r.append(zstandard.ZstdDecompressor().decompress(b[p:p + t], max_output_size=bloc))
        p += t
    r = b''.join(r)
    return r if len(r) == total else None


def _serrer(r):
    bloc = max(4096, min(BLOC, len(r) + 1))          # un seul bloc tant que le contenu tient dans BLOC
    n = len(r) // bloc + 1
    l = [zstandard.ZstdCompressor(level=22).compress(r[i * bloc:(i + 1) * bloc]) for i in range(n)]
    return b'RSCC' + struct.pack('<III', 2, bloc, len(r)) + struct.pack('<%dI' % n, *map(len, l)) + b''.join(l) + b'RSCC'


def _image(w):
    """Une image WebP sans perte, resserrée ; None si l'on n'y gagne rien."""
    if w[12:16] != b'VP8L':
        return None
    i = Image.open(io.BytesIO(w))
    i.load()
    e = io.BytesIO()
    i.save(e, 'webp', lossless=True, quality=75, method=4, exact=True)      # aussi petit qu'au plus lent (100, 6), 50 fois plus vite
    e = e.getvalue()
    if len(e) >= len(w) or e[12:16] != b'VP8L':
        return None
    j = Image.open(io.BytesIO(e))
    j.load()
    return e if j.mode == i.mode and j.size == i.size and j.tobytes() == i.tobytes() else None


def _images(b):
    """Les images d'une texture du moteur, chacune précédée de sa taille (4 octets)."""
    r, p = b'', 0
    while True:
        q = b.find(b'RIFF', p)
        if q < 4 or b[q + 8:q + 12] != b'WEBP':
            return r + b[p:]
        taille, = struct.unpack_from('<I', b, q - 4)
        vraie = struct.unpack_from('<I', b, q + 4)[0] + 8
        if not vraie <= taille <= vraie + 1:
            return b
        w = _image(b[q:q + vraie])
        if w is None:
            r += b[p:q + taille]
        else:
            r += b[p:q - 4] + struct.pack('<I', len(w)) + w
        p = q + taille


def tasser(x):
    nom, b = x
    if nom.endswith(('.scn', '.res')) and b[:4] == b'RSCC':
        r = _deplier(b)
        n = _serrer(r) if r is not None else b
        if len(n) < len(b) and _deplier(n) == r:
            return n
    elif nom.endswith(('.ctex', '.ctexarray')):
        n = _images(b)
        if len(n) < len(b):
            return n
    elif nom.endswith('.lisse'):
        return _image(b) or b
    return b


def lire(d):
    magie, version, a, b, c, drapeaux, base = struct.unpack_from('<4sIIIIIQ', d, 0)
    assert magie == b'GDPC' and version == 2 and not drapeaux & 1, 'format inattendu'
    p = 32 + 64
    n, = struct.unpack_from('<I', d, p)
    p += 4
    l = []
    for _ in range(n):
        t, = struct.unpack_from('<I', d, p)
        nom = d[p + 4:p + 4 + t]
        p += 4 + t
        o, z = struct.unpack_from('<QQ', d, p)
        assert hashlib.md5(d[base + o:base + o + z]).digest() == d[p + 16:p + 32], nom
        l.append((nom, d[base + o:base + o + z], struct.unpack_from('<I', d, p + 32)[0]))
        p += 36
    return d[:24], l


def ecrire(tete, l):
    """Le même paquet ; deux fichiers au même contenu n'y sont écrits qu'une fois."""
    table = struct.pack('<I', len(l))
    corps, ou, places = [], 0, {}
    for nom, b, f in l:
        m = hashlib.md5(b).digest()
        if m not in places:
            places[m] = ou
            vide = -len(b) % 16
            corps.append(b + b'\0' * vide)
            ou += len(b) + vide
        table += struct.pack('<I', len(nom)) + nom + struct.pack('<QQ', places[m], len(b)) + m + struct.pack('<I', f)
    base = 32 + 64 + len(table)
    vide = -base % 16
    return tete + struct.pack('<Q', base + vide) + b'\0' * 64 + table + b'\0' * vide + b''.join(corps)


def main():
    source = sys.argv[1]
    d = open(source, 'rb').read()
    tete, l = lire(d)
    with Pool(os.cpu_count()) as p:
        neufs = p.map(tasser, [(nom.rstrip(b'\0').decode(), b) for nom, b, _ in l], chunksize=8)
    r = ecrire(tete, [(nom, n, f) for (nom, _, f), n in zip(l, neufs)])
    lire(r)
    open(sys.argv[2] if len(sys.argv) > 2 else source, 'wb').write(r)
    gains = {}
    for (nom, b, _), n in zip(l, neufs):
        k = nom.rstrip(b'\0').decode().rsplit('.', 1)[-1]
        g = gains.setdefault(k, [0, 0])
        g[0] += len(b)
        g[1] += len(n)
    for k, (a, b) in sorted(gains.items(), key=lambda x: x[1][1] - x[1][0]):
        if a != b:
            print('%-10s %7.1f -> %6.1f Mo' % (k, a / 1e6, b / 1e6))
    print('en tout    %7.1f -> %6.1f Mo' % (len(d) / 1e6, len(r) / 1e6))


if __name__ == '__main__':
    main()
