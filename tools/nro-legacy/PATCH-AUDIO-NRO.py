# PATCH-AUDIO-NRO.py - audio engine 40 Hz (target 15 ms -> 25 ms), sama seperti NoFlicker 1.1,
# langsung di theft4-ultimate.nro (Fase A) di SD. Hanya 4 instruksi di fungsi __imp__sub_82902420 (ELF 0x10ed850).
#   0x10eddf4  fmov s30, #15.0              1e25d01e -> 1e27301e  fmov s30, #25.0
#   0x10eddfc  mov  x3, #0x402e000000000000 d2e805c3 -> d2e80723  mov  x3, #0x4039000000000000 (25.0)
#   0x10ede40  fmov d31, #15.0              1e65d01f -> 1e67301f  fmov d31, #25.0
#   0x10edee4  fmov d31, #-15.0             1e75d01f -> 1e77301f  fmov d31, #-25.0
# Pakai:  python -I PATCH-AUDIO-NRO.py          (pasang)
#         python -I PATCH-AUDIO-NRO.py --batal  (kembalikan 4 instruksi asli)
# NRO harus sama persis dengan NRO Fase A (SHA-256) atau sudah terpasang patch ini. NRO dicadangkan dulu.
import hashlib, os, shutil, struct, sys, time

NRO = r'G:\switch\theft4-ultimate\theft4-ultimate.nro'
BAKDIR = r'C:\BTNX-BACKUP'
FASE_A = '096CEB28ADC27DCA8B4C3F0297F2A86CCC7E203572D707B3364396C4D368C827'
SIZE = 75333343
EDITS = [  # (offset, asli, baru, keterangan)
    (0x10eddf4, 0x1e25d01e, 0x1e27301e, 'fmov s30, #15.0 -> #25.0'),
    (0x10eddfc, 0xd2e805c3, 0xd2e80723, 'mov x3, 15.0 (double) -> 25.0'),
    (0x10ede40, 0x1e65d01f, 0x1e67301f, 'fmov d31, #15.0 -> #25.0'),
    (0x10edee4, 0x1e75d01f, 0x1e77301f, 'fmov d31, #-15.0 -> #-25.0'),
]
undo = '--batal' in sys.argv

def sha(b):
    return hashlib.sha256(b).hexdigest().upper()

if not os.path.exists(NRO):
    print('GAGAL: NRO tidak ada:', NRO); sys.exit(1)
data = bytearray(open(NRO, 'rb').read())
if len(data) != SIZE:
    print('GAGAL: ukuran NRO', len(data), 'bukan', SIZE, '(bukan NRO Fase A)'); sys.exit(1)

cur = [struct.unpack_from('<I', data, o)[0] for o, _, _, _ in EDITS]
want_from = [a for _, a, _, _ in EDITS] if not undo else [n for _, _, n, _ in EDITS]
want_to = [n for _, _, n, _ in EDITS] if not undo else [a for _, a, _, _ in EDITS]
if cur == want_to:
    print('Sudah', 'asli (tidak ada yang dibatalkan).' if undo else 'terpasang sebelumnya.')
    print('PASS'); sys.exit(0)
if cur != want_from:
    print('GAGAL: isi 4 instruksi tidak sesuai dugaan, NRO tidak diubah:')
    for (o, a, n, k), c in zip(EDITS, cur):
        print('  %#x  sekarang %08x  asli %08x  patch %08x' % (o, c, a, n))
    sys.exit(1)
if not undo and sha(bytes(data)) != FASE_A:
    print('GAGAL: NRO bukan Fase A (hash beda), tidak diubah.'); sys.exit(1)

ts = time.strftime('%Y%m%d-%H%M%S')
bak = os.path.join(BAKDIR, 'theft4-ultimate-sebelum-%s-%s.nro' % ('batal-audio40' if undo else 'audio40', ts))
shutil.copyfile(NRO, bak)
print('Cadangan:', bak)
for (o, a, n, k), t in zip(EDITS, want_to):
    struct.pack_into('<I', data, o, t)
    print('  %#x  -> %08x  %s' % (o, t, ('kembali asli: ' if undo else '') + k))
with open(NRO, 'r+b') as f:
    for o, _, _, _ in EDITS:
        f.seek(o)
        f.write(data[o:o + 4])
check = open(NRO, 'rb').read()
if check != bytes(data):
    print('GAGAL: hasil tulis tidak cocok! Kembalikan dari cadangan:', bak); sys.exit(1)
if undo and sha(check) != FASE_A:
    print('PERINGATAN: setelah batal, hash tidak sama dengan Fase A.')
print('SHA-256 NRO sekarang:', sha(check))
print('PASS')
