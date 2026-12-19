# CARI-THREAD-NRO2.py - hanya MEMBACA. Fungsi pengenal thread ternyata di-inline (tidak punya simbol sendiri).
# Script ini menyisir bagian kode NRO untuk pasangan instruksi mov/movk yang membentuk alamat disc lama
# 82169400 / 821694C8 / 828935C0 / 827DE808, lalu menamai fungsi ELF tempat tiap temuan berada,
# dan membongkar 40 instruksi di sekitarnya. Hasil: Desktop\thread-nro2.txt. Tidak mengubah file apa pun.
import bisect, os, re, struct, subprocess, sys

ELF = r'C:\BTNX-BACKUP\renut-faseA.elf'
NRO = r'G:\switch\theft4-ultimate\theft4-ultimate.nro'
BIN = r'C:\devkitPro\devkitA64\bin'
OUT = os.path.join(os.environ['USERPROFILE'], 'Desktop', 'thread-nro2.txt')
NM = os.path.join(BIN, 'aarch64-none-elf-nm.exe')
OBJDUMP = os.path.join(BIN, 'aarch64-none-elf-objdump.exe')
TARGETS = {0x82169400: 'mixer (disc)', 0x821694C8: 'xaudio peon (disc)', 0x828935C0: 'RAGE Audio (disc)',
           0x827DE808: 'streamer (disc)'}
out = []

def run(a):
    return subprocess.run(a, capture_output=True, text=True, errors='replace').stdout

nro = open(NRO, 'rb').read()
text_off, text_size = struct.unpack_from('<II', nro, 0x20)
words = struct.unpack_from('<%dI' % (text_size // 4), nro, text_off)

def dec(w):
    # (kind, is64, hw, imm16, rd) for movz/movk, else None
    top = w & 0xFF800000
    kinds = {0x52800000: ('movz', 0), 0xD2800000: ('movz', 1), 0x72800000: ('movk', 0), 0xF2800000: ('movk', 1)}
    if top not in kinds:
        return None
    k, x = kinds[top]
    return k, x, (w >> 21) & 3, (w >> 5) & 0xFFFF, w & 31

hits = []
for i, w in enumerate(words):
    d = dec(w)
    if not d or d[0] != 'movz' or d[2] not in (0, 1):
        continue
    for j in range(i + 1, min(i + 6, len(words))):
        e = dec(words[j])
        if not e or e[0] != 'movk' or e[4] != d[4]:
            continue
        lo, hi = (d[3], e[3]) if (d[2], e[2]) == (0, 1) else ((e[3], d[3]) if (d[2], e[2]) == (1, 0) else (None, None))
        if lo is None:
            continue
        v = (hi << 16) | lo
        if v in TARGETS:
            hits.append((i * 4 + text_off, j * 4 + text_off, v))
        break

syms = []
for l in run([NM, '-C', '--defined-only', '-n', ELF]).splitlines():
    p = l.split(None, 2)
    if len(p) == 3 and p[1] in 'tTwW':
        syms.append((int(p[0], 16), p[2]))
addrs = [a for a, _ in syms]

out.append('temuan pasangan mov/movk: %d' % len(hits))
for a, b, v in hits:
    k = bisect.bisect_right(addrs, a) - 1
    name = syms[k][1] if k >= 0 else '?'
    out.append('')
    out.append('== %08X %s  di %#x (+%#x)  fungsi: %s' % (v, TARGETS[v], a, b, name[:200]))
    dis = run([OBJDUMP, '-d', '--start-address=%#x' % (a - 80), '--stop-address=%#x' % (a + 120), ELF])
    for l in dis.splitlines():
        m = re.match(r'\s+([0-9a-f]+):\s+([0-9a-f]{8})\s+(.*)', l)
        if m:
            va = int(m.group(1), 16)
            out.append('%s %8x: %s  %s' % ('>>' if va in (a, b) else '  ', va, m.group(2), m.group(3).strip()))
open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('Hasil:', OUT, '(%d temuan)' % len(hits))
print('PASS' if hits else 'GAGAL: tidak ada pasangan mov/movk untuk alamat itu')
