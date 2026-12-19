# CARI-AUDIO-NRO.py - hanya MEMBACA. Mencari fungsi loop audio __imp__sub_82902420 di ELF Fase A,
# membongkar instruksinya, menandai yang memuat angka 15.0, dan mencocokkan letaknya di NRO.
# Hasil: Desktop\audio-nro.txt. Tidak mengubah file apa pun.
import os, re, struct, subprocess, sys, hashlib

ELF = r'C:\BTNX-BACKUP\renut-faseA.elf'
NRO = r'G:\switch\theft4-ultimate\theft4-ultimate.nro'
NRO_BAK = r'C:\BTNX-BACKUP\renut-faseA.nro'
BIN = r'C:\devkitPro\devkitA64\bin'
OUT = os.path.join(os.environ['USERPROFILE'], 'Desktop', 'audio-nro.txt')
NM = os.path.join(BIN, 'aarch64-none-elf-nm.exe')
OBJDUMP = os.path.join(BIN, 'aarch64-none-elf-objdump.exe')
READELF = os.path.join(BIN, 'aarch64-none-elf-readelf.exe')

out = []
def p(*a):
    out.append(' '.join(str(x) for x in a))

def run(args):
    r = subprocess.run(args, capture_output=True, text=True, errors='replace')
    return r.returncode, r.stdout, r.stderr

def done(ok):
    p('PASS' if ok else 'GAGAL')
    with open(OUT, 'w', encoding='utf-8') as f:
        f.write('\n'.join(out) + '\n')
    print('\n'.join(out[-3:]))
    print('Hasil:', OUT)
    sys.exit(0 if ok else 1)

for f in (ELF, NRO, NM, OBJDUMP, READELF):
    if not os.path.exists(f):
        p('TIDAK ADA:', f); done(False)

# NRO di SD harus sama dengan NRO Fase A yang berpasangan dengan ELF ini
h = lambda f: hashlib.sha256(open(f, 'rb').read()).hexdigest().upper()
hs, hb = h(NRO), h(NRO_BAK)
p('NRO SD    :', os.path.getsize(NRO), hs)
p('NRO Fase A:', os.path.getsize(NRO_BAK), hb)
if hs != hb:
    p('NRO di SD BUKAN NRO Fase A: ELF tidak cocok, berhenti.'); done(False)

# simbol
code, so, se = run([NM, '-S', '--defined-only', ELF])
syms = [l for l in so.splitlines() if 'sub_82902420' in l]
p('simbol yang memuat sub_82902420:')
for l in syms:
    p('  ', l)
cand = [l.split() for l in syms if len(l.split()) == 4 and l.split()[2] in 'tTwW']
if not cand:
    p('Fungsi tidak ditemukan sebagai simbol sendiri (mungkin di-inline oleh LTO).'); done(False)

# segmen ELF dan NRO
code, so, se = run([READELF, '-lW', ELF])
loads = []
for l in so.splitlines():
    m = re.match(r'\s*LOAD\s+0x([0-9a-f]+)\s+0x([0-9a-f]+)\s+0x([0-9a-f]+)\s+0x([0-9a-f]+)\s+0x([0-9a-f]+)\s+(\S+)', l)
    if m:
        loads.append(tuple(int(m.group(i), 16) for i in range(1, 6)) + (m.group(6),))
p('LOAD ELF (off, vaddr, paddr, filesz, memsz, flags):')
for L in loads:
    p('   %#x %#x %#x %#x %#x %s' % L)
nro = open(NRO, 'rb').read()
if nro[0x10:0x14] != b'NRO0':
    p('Bukan NRO0'); done(False)
segs = [struct.unpack_from('<II', nro, 0x20 + 8 * i) for i in range(3)]
p('segmen NRO (file off, size):', segs)
text_v = loads[0][1]

ok_all = True
for c in cand:
    addr, size, name = int(c[0], 16), int(c[1], 16), c[3]
    p('')
    p('== %s  alamat %#x  ukuran %d byte' % (name, addr, size))
    code, so, se = run([OBJDUMP, '-d', '--start-address=%#x' % addr, '--stop-address=%#x' % (addr + size), ELF])
    lines = [l for l in so.splitlines() if re.match(r'\s+[0-9a-f]+:\s+[0-9a-f]{8}\s', l)]
    p('jumlah instruksi:', len(lines))
    marks = 0
    for l in lines:
        m = re.match(r'\s+([0-9a-f]+):\s+([0-9a-f]{8})\s+(.*)', l)
        va, word, txt = int(m.group(1), 16), int(m.group(2), 16), m.group(3)
        key = ('15.0' in txt) or re.search(r'#0x(4170|402e|c170|c02e)', txt) or ('#-15' in txt) or ('25.0' in txt)
        if key:
            marks += 1
            off = va - text_v + segs[0][0]
            nw = struct.unpack_from('<I', nro, off)[0] if 0 <= off < len(nro) - 4 else None
            same = (nw == word)
            ok_all &= same
            p('  >> va %#x  NRO off %#x  word %08x  di NRO %s  %s   %s' % (
                va, off, word, ('%08x' % nw) if nw is not None else '-', 'COCOK' if same else 'BEDA', txt.strip()))
    p('instruksi bertanda:', marks)
    # literal pool / ldr: tampilkan juga instruksi ldr literal dan fmov untuk dicek manual
    p('-- semua fmov/ldr literal/movk di fungsi ini --')
    for l in lines:
        if re.search(r'\b(fmov|movk|movz|ldr\s+[sdqx]\d+, [0-9a-f]+ <)', l):
            p('  ', l.strip())
done(ok_all)
