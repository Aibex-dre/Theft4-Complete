# CEK-TEKS-DLC.py - membaca paket DLC (hanya membaca) dan melaporkan:
#   1) nama file .gxt (teks game) yang tercatat di daftar file paket
#   2) jumlah kemunculan beberapa kata Inggris dan Portugis (UTF-16, kedua urutan byte)
# Pemakaian: python CEK-TEKS-DLC.py <paket1> [<paket2> ...]
import re
import sys

WORDS = {
    'Inggris': ['Mission', 'You ', 'Press ', 'Lost and Damned', 'Gay Tony'],
    'Portugis': ['Missão', 'você', 'Você', 'não', 'Pressione', 'Aperte'],
    'Spanyol': ['Misión', 'Pulsa'],
    'Prancis': ['Appuyez'],
}
CHUNK = 64 * 1024 * 1024


def patterns():
    out = []
    for lang, words in WORDS.items():
        for w in words:
            for enc in ('utf-16-le', 'utf-16-be'):
                out.append((lang, w, enc, w.encode(enc)))
    return out


def scan(path):
    pats = patterns()
    counts = {(l, w, e): 0 for l, w, e, _ in pats}
    names = set()
    name_re = re.compile(rb'[A-Za-z0-9_\-]{1,40}\.gxt', re.IGNORECASE)
    keep = 64
    tail = b''
    with open(path, 'rb') as f:
        while True:
            block = f.read(CHUNK)
            if not block:
                break
            data = tail + block
            for l, w, e, p in pats:
                counts[(l, w, e)] += data.count(p) - tail.count(p)
            for m in name_re.finditer(data):
                names.add(m.group(0).decode('ascii', 'replace').lower())
            tail = data[-keep:]
    return names, counts


for path in sys.argv[1:]:
    print('=' * 70)
    print(path)
    names, counts = scan(path)
    print('file .gxt yang tercatat:', ', '.join(sorted(names)) if names else '(tidak ada)')
    per_lang = {}
    for (l, w, e), n in counts.items():
        per_lang.setdefault(l, 0)
        per_lang[l] += n
    for l, n in per_lang.items():
        detail = ', '.join('%s=%d' % (w, sum(counts[(l, w, e)] for e in ('utf-16-le', 'utf-16-be')))
                           for w in WORDS[l])
        print('%-8s total %6d  (%s)' % (l, n, detail))
print('SELESAI')
