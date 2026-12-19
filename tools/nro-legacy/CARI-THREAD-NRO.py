# CARI-THREAD-NRO.py - hanya MEMBACA. Membongkar fungsi pengenal thread (RexAppGuestThreadStarting / GuestRole)
# dari ELF Fase A ke Desktop\thread-nro.txt, supaya alamat disc lama (82169400, 828935C0, 827DE808) bisa dicari
# letaknya di NRO. Tidak mengubah file apa pun.
import os, re, struct, subprocess, sys

ELF = r'C:\BTNX-BACKUP\renut-faseA.elf'
NRO = r'G:\switch\theft4-ultimate\theft4-ultimate.nro'
BIN = r'C:\devkitPro\devkitA64\bin'
OUT = os.path.join(os.environ['USERPROFILE'], 'Desktop', 'thread-nro.txt')
NM = os.path.join(BIN, 'aarch64-none-elf-nm.exe')
OBJDUMP = os.path.join(BIN, 'aarch64-none-elf-objdump.exe')
out = []

def run(a):
    r = subprocess.run(a, capture_output=True, text=True, errors='replace')
    return r.stdout

for f in (ELF, NRO, NM, OBJDUMP):
    if not os.path.exists(f):
        print('TIDAK ADA:', f); sys.exit(1)
nro = open(NRO, 'rb').read()
syms = []
for l in run([NM, '-S', '-C', '--defined-only', ELF]).splitlines():
    if re.search(r'RexAppGuestThreadStarting|GuestRole|Gta4ThreadNamed', l):
        p = l.split(None, 3)
        if len(p) == 4 and p[2] in 'tTwW':
            syms.append((int(p[0], 16), int(p[1], 16), p[3]))
out.append('simbol: %d' % len(syms))
for a, s, n in syms:
    out.append('== %s  alamat %#x  ukuran %d' % (n, a, s))
    dis = run([OBJDUMP, '-d', '--start-address=%#x' % a, '--stop-address=%#x' % (a + s), ELF])
    for l in dis.splitlines():
        m = re.match(r'\s+([0-9a-f]+):\s+([0-9a-f]{8})\s+(.*)', l)
        if not m:
            continue
        va, w = int(m.group(1), 16), int(m.group(2), 16)
        nw = struct.unpack_from('<I', nro, va)[0] if va < len(nro) - 4 else None
        flag = '' if nw == w else '  <NRO BEDA %08x>' % (nw or 0)
        mark = ' <<' if re.search(r'#0x(9400|8216|94c8|35c0|8289|e808|827d|909d0|8219|2728|8290|c5e8|8284)\b', m.group(3)) else ''
        out.append('%8x: %08x  %s%s%s' % (va, w, m.group(3).strip(), mark, flag))
open(OUT, 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('Hasil:', OUT, '(%d baris)' % len(out))
print('PASS' if syms else 'GAGAL: simbol tidak ditemukan')
