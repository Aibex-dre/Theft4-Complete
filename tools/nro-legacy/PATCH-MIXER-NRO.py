# PATCH-MIXER-NRO.py - pengenal thread mixer audio untuk TU8, langsung di theft4-ultimate.nro di SD.
# rex::system::XThread::Execute membandingkan entry thread dengan alamat mixer versi disc 0x82169400
# (dan mixer + 0xC8 untuk thread XAudio kedua). Di TU8 mixer ada di 0x821909D0 (log: G 821909D0), jadi selama ini
# ia dianggap thread biasa dan t4_prio_mixer (0x2A) tidak pernah berlaku. Patch ini hanya mengganti alamat itu:
#   0x404970/0x404974, 0x404ee4/0x404ee8  perbandingan entry: 82169400 -> 821909D0 (+0xC8 ikut: 82190A98)
#   0x4060ac/0x4060b0                     label entry mixer untuk log: 82169400 -> 821909D0
#   0x406098/0x40609c                     label entry thread XAudio kedua: 821694C8 -> 82190A98
# RAGE Audio dan streamer TIDAK disentuh (dicocokkan lewat pohon perbandingan; itu menunggu build).
# Pakai:  python -I PATCH-MIXER-NRO.py          (pasang)
#         python -I PATCH-MIXER-NRO.py --batal  (kembalikan)
# NRO harus versi Fase A + patch audio 40 Hz (SHA-256). NRO dicadangkan dulu.
import hashlib, os, shutil, struct, sys, time

NRO = r'G:\switch\theft4-ultimate\theft4-ultimate.nro'
BAKDIR = r'C:\BTNX-BACKUP'
BASE = '010B01200EBB1022ED53C254F6E7862293FAAB18A3D345A1F1738E9B89AF0B40'  # Fase A + audio 40 Hz
SIZE = 75333343
EDITS = [
    (0x404970, 0x52928000, 0x52813a00, 'mov w0, #0x9400 -> #0x09d0'),
    (0x404974, 0x72b042c0, 0x72b04320, 'movk w0, #0x8216 -> #0x8219'),
    (0x404ee4, 0x52928000, 0x52813a00, 'mov w0, #0x9400 -> #0x09d0'),
    (0x404ee8, 0x72b042c0, 0x72b04320, 'movk w0, #0x8216 -> #0x8219'),
    (0x4060ac, 0x5292801a, 0x52813a1a, 'mov w26, #0x9400 -> #0x09d0 (label)'),
    (0x4060b0, 0x72b042da, 0x72b0433a, 'movk w26, #0x8216 -> #0x8219 (label)'),
    (0x406098, 0x5292991a, 0x5281531a, 'mov w26, #0x94c8 -> #0x0a98 (label)'),
    (0x40609c, 0x72b042da, 0x72b0433a, 'movk w26, #0x8216 -> #0x8219 (label)'),
]
undo = '--batal' in sys.argv
sha = lambda b: hashlib.sha256(b).hexdigest().upper()

if not os.path.exists(NRO):
    print('GAGAL: NRO tidak ada:', NRO); sys.exit(1)
data = bytearray(open(NRO, 'rb').read())
if len(data) != SIZE:
    print('GAGAL: ukuran NRO', len(data), 'bukan', SIZE); sys.exit(1)
cur = [struct.unpack_from('<I', data, o)[0] for o, _, _, _ in EDITS]
frm = [n if undo else a for _, a, n, _ in EDITS]
to = [a if undo else n for _, a, n, _ in EDITS]
if cur == to:
    print('Sudah', 'asli.' if undo else 'terpasang sebelumnya.'); print('PASS'); sys.exit(0)
if cur != frm:
    print('GAGAL: isi instruksi tidak sesuai dugaan, NRO tidak diubah:')
    for (o, a, n, k), c in zip(EDITS, cur):
        print('  %#x  sekarang %08x  asli %08x  patch %08x' % (o, c, a, n))
    sys.exit(1)
if not undo and sha(bytes(data)) != BASE:
    print('GAGAL: NRO bukan Fase A + audio 40 Hz (hash beda), tidak diubah.'); sys.exit(1)
ts = time.strftime('%Y%m%d-%H%M%S')
bak = os.path.join(BAKDIR, 'theft4-ultimate-sebelum-%s-%s.nro' % ('batal-mixer' if undo else 'mixer', ts))
shutil.copyfile(NRO, bak)
print('Cadangan:', bak)
for (o, a, n, k), t in zip(EDITS, to):
    struct.pack_into('<I', data, o, t)
    print('  %#x  -> %08x  %s' % (o, t, ('kembali asli: ' if undo else '') + k))
with open(NRO, 'r+b') as f:
    for o, _, _, _ in EDITS:
        f.seek(o); f.write(data[o:o + 4])
check = open(NRO, 'rb').read()
if check != bytes(data):
    print('GAGAL: hasil tulis tidak cocok! Kembalikan dari cadangan:', bak); sys.exit(1)
if undo and sha(check) != BASE:
    print('PERINGATAN: setelah batal, hash tidak sama dengan Fase A + audio 40 Hz.')
print('SHA-256 NRO sekarang:', sha(check))
print('PASS')
