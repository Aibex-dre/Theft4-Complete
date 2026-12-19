# TIMECYC-DLC.py - memasang timecyc GTA IV yang sudah dimodifikasi (warna, siang diredupkan,
# jarak pandang 600 m, kabut) ke dalam paket DLC The Lost and Damned dan The Ballad of Gay Tony.
#
# Pakai:
#   python TIMECYC-DLC.py cek      <xbox360.rpf> <folder-backup> <paket1> [paket2]
#   python TIMECYC-DLC.py pasang   <xbox360.rpf> <folder-backup> <paket1> [paket2]
#   python TIMECYC-DLC.py pulihkan <xbox360.rpf> <folder-backup> <paket1> [paket2]
#
#   cek      : hanya membaca dan memeriksa semua hal; tidak ada yang ditulis.
#   pasang   : menyimpan dulu setiap byte yang akan diubah ke folder-backup, lalu menulis.
#   pulihkan : mengembalikan byte asli dari folder-backup.
#
# Yang diubah di setiap paket hanya: isi xbox360/data/timecyc.dat (ukuran file tetap sama),
# tabel hash SHA-1 yang mencatat blok-blok itu (tiga tingkat), dan hash kepala paket.
import hashlib, os, sys, zlib

B = 4096
T = 170


def be3(a, o):
    return (a[o] << 16) | (a[o + 1] << 8) | a[o + 2]


def be4(a, o):
    return int.from_bytes(a[o:o + 4], "big")


def le3(a, o):
    return a[o] | (a[o + 1] << 8) | (a[o + 2] << 16)


def sha1(d):
    return hashlib.sha1(d).digest()


def gagal(pesan):
    print("GAGAL: " + pesan)
    sys.exit(1)


# ---------------------------------------------------------------- timecyc GTA IV dari SD
def timecyc_mod(rpf):
    with open(rpf, "rb") as f:
        f.seek(0x28800)
        z = f.read(0x2B000 - 0x28800)
    u = zlib.decompressobj(-15)
    try:
        t = u.decompress(z)
    except zlib.error:
        gagal("timecyc tidak terbaca dari " + rpf)
    if not u.eof or len(t) != 92160:
        gagal("timecyc di %s tidak seperti yang diharapkan (ukuran %d)" % (rpf, len(t)))
    return t


def struktur(t):
    """Urutan cuaca, jumlah baris data dan kolomnya."""
    cuaca, baris = [], 0
    for l in t.decode("latin1").replace("\r", "").split("\n"):
        s = l.strip()
        if s.startswith("//////"):
            w = s.strip("/ ").strip()
            if w:
                cuaca.append(w)
        elif s and not s.startswith("/"):
            if len(s.split()) != 134:
                return None
            baris += 1
    return cuaca, baris


def jarak_maks(t):
    m = 0.0
    for l in t.decode("latin1").replace("\r", "").split("\n"):
        s = l.strip()
        if s and not s.startswith("/"):
            m = max(m, float(s.split()[23]))
    return m


def isi_ukuran(t, n):
    """teks timecyc tepat n byte: sisa diisi baris komentar."""
    if len(t) > n:
        gagal("timecyc mod lebih besar dari slot DLC")
    pad = n - len(t)
    if pad == 0:
        return t
    if pad < 2:
        gagal("selisih ukuran 1 byte tidak bisa diisi")
    ekor = (b"/" * (pad - 2) + b"\r\n") if pad >= 3 else b"\r\n"
    return t + ekor


# ---------------------------------------------------------------- paket STFS (read-only)
class Paket:
    def __init__(self, path, tulis=False):
        self.path = path
        self.f = open(path, "r+b" if tulis else "rb")
        h = self.baca(0, 0xA000)
        if h[:4] not in (b"LIVE", b"PIRS", b"CON "):
            gagal("bukan paket Xbox 360: " + path)
        if be4(h, 0x360) != 0x545407F2:
            gagal("bukan paket GTA IV: " + path)
        if h[0x37B] & 1 != 1:
            gagal("jenis paket ini (dua salinan tabel hash) tidak didukung skrip ini")
        self.h = h
        self.base = -(-be4(h, 0x340) // B) * B
        self.ftN = h[0x37C] | (h[0x37D] << 8)
        self.ft = le3(h, 0x37E)
        self.total = be4(h, 0x395)

    def baca(self, o, n):
        self.f.seek(o)
        d = self.f.read(n)
        if len(d) != n:
            gagal("paket terpotong: " + self.path)
        return d

    # blok data -> posisi fisik (satu salinan tabel hash)
    def fis(self, b):
        o = b
        for l in (T, T * T, T * T * T):
            o += (b + l) // l
            if b < l:
                break
        return o

    def off(self, b):
        return self.base + self.fis(b) * B

    # posisi tabel hash tingkat 0, 1, 2 untuk blok data b
    def tabel_off(self, b, lv):
        if lv == 0:
            g = b // T
            return self.base + (self.fis(g * T) - 1) * B
        if lv == 1:
            if b < T * T:
                return self.base + 0xAB * B
            return self.base + ((b // (T * T)) * 0x718F + 1) * B
        return self.base + 0x718F * B

    def daftar(self):
        r = bytearray()
        b = self.ft
        for _ in range(self.ftN):
            d = self.baca(self.off(b), B)
            r += d
            t = self.baca(self.tabel_off(b, 0), B)
            e = (b % T) * 24
            if t[e:e + 20] != sha1(d):
                gagal("hash tabel file tidak cocok")
            b = be3(t, e + 21)
        E = {}
        for i in range(len(r) // 64):
            o = i * 64
            k = r[o + 40] & 63
            if not k:
                continue
            E[i] = dict(nama=r[o:o + k].decode("latin1"), dir=bool(r[o + 40] & 128),
                        urut=bool(r[o + 40] & 64), awal=le3(r, o + 47),
                        induk=(r[o + 50] << 8) | r[o + 51], size=be4(r, o + 52))
        for e in E.values():
            p, x = [e["nama"]], e
            while x["induk"] != 0xFFFF:
                x = E[x["induk"]]
                p.insert(0, x["nama"])
            e["p"] = "/".join(p).lower()
        return E

    def timecyc(self):
        for e in self.daftar().values():
            if e["p"] == "xbox360/data/timecyc.dat" and not e["dir"]:
                if not e["urut"]:
                    gagal("timecyc.dat tidak tersimpan berurutan")
                return e
        gagal("timecyc.dat tidak ada di paket")


def rencana(pk, baru):
    """Semua tulisan (posisi, byte lama, byte baru) untuk mengganti timecyc; sambil memeriksa."""
    e = pk.timecyc()
    n = e["size"]
    nb = -(-n // B)
    blok = list(range(e["awal"], e["awal"] + nb))
    if len(baru) != n:
        gagal("ukuran timecyc baru salah")
    tulis = {}  # posisi -> (lama, baru)
    lama_isi = bytearray()
    # tingkat 0: blok data + hashnya
    t0 = {}
    for i, b in enumerate(blok):
        o = pk.off(b)
        d = pk.baca(o, B)
        to = pk.tabel_off(b, 0)
        if to not in t0:
            t0[to] = bytearray(pk.baca(to, B))
        e0 = (b % T) * 24
        if bytes(t0[to][e0:e0 + 20]) != sha1(d):
            gagal("hash blok %d tidak cocok (paket berubah atau rusak)" % b)
        nxt = be3(t0[to], e0 + 21)
        if i < nb - 1 and nxt != b + 1:
            gagal("rantai blok timecyc tidak berurutan")
        sisa = min(B, n - i * B)
        lama_isi += d[:sisa]
        dn = baru[i * B:i * B + sisa] + d[sisa:]
        tulis[o] = (d, bytes(dn))
        t0[to][e0:e0 + 20] = sha1(dn)
    lama_isi = bytes(lama_isi)
    # tingkat 1
    t1 = {}
    for to, tb in t0.items():
        b = next(x for x in blok if pk.tabel_off(x, 0) == to)
        lama0 = pk.baca(to, B)
        o1 = pk.tabel_off(b, 1)
        if o1 not in t1:
            t1[o1] = bytearray(pk.baca(o1, B))
        e1 = ((b // T) % T) * 24
        if bytes(t1[o1][e1:e1 + 20]) != sha1(lama0):
            gagal("hash tabel tingkat 1 tidak cocok")
        tulis[to] = (lama0, bytes(tb))
        t1[o1][e1:e1 + 20] = sha1(bytes(tb))
    # tingkat 2 (paket besar: > 28900 blok)
    if pk.total <= T * T:
        gagal("ukuran paket tidak seperti yang diharapkan")
    o2 = pk.tabel_off(0, 2)
    t2 = bytearray(pk.baca(o2, B))
    lama2 = bytes(t2)
    for o1, tb in t1.items():
        b = next(x for x in blok if pk.tabel_off(x, 1) == o1)
        lama1 = pk.baca(o1, B)
        e2 = (b // (T * T)) * 24
        if bytes(t2[e2:e2 + 20]) != sha1(lama1):
            gagal("hash tabel tingkat 2 tidak cocok")
        tulis[o1] = (lama1, bytes(tb))
        t2[e2:e2 + 20] = sha1(bytes(tb))
    if pk.h[0x381:0x381 + 20] != sha1(lama2):
        gagal("hash puncak di kepala paket tidak cocok")
    tulis[o2] = (lama2, bytes(t2))
    # kepala paket: hash puncak, lalu hash kepala (0x32C) bila aslinya memang cocok
    hlama = bytes(pk.baca(0, pk.base))
    h = bytearray(hlama)
    h[0x381:0x381 + 20] = sha1(bytes(t2))
    kepala_cocok = hlama[0x32C:0x32C + 20] == sha1(hlama[0x344:pk.base])
    if kepala_cocok:
        h[0x32C:0x32C + 20] = sha1(bytes(h[0x344:pk.base]))
    tulis[0] = (hlama, bytes(h))
    return e, lama_isi, tulis, kepala_cocok


def main():
    if len(sys.argv) < 5 or sys.argv[1] not in ("cek", "pasang", "pulihkan"):
        print(__doc__ if __doc__ else "lihat bagian atas skrip")
        gagal("perintah salah")
    mode, rpf, bak = sys.argv[1], sys.argv[2], sys.argv[3]
    paket = sys.argv[4:]

    if mode == "pulihkan":
        for p in paket:
            nama = os.path.basename(p)
            fb = os.path.join(bak, nama + ".timecyc-bak")
            if not os.path.isfile(fb):
                gagal("backup tidak ada: " + fb)
            d = open(fb, "rb").read()
            with open(p, "r+b") as f:
                i = 0
                while i < len(d):
                    o = int.from_bytes(d[i:i + 8], "big")
                    n = int.from_bytes(d[i + 8:i + 12], "big")
                    f.seek(o)
                    f.write(d[i + 12:i + 12 + n])
                    i += 12 + n
            print("dipulihkan:", nama)
        print("PASS")
        return

    mod = timecyc_mod(rpf)
    sm = struktur(mod)
    if not sm:
        gagal("timecyc GTA IV tidak berformat 134 kolom")
    jm = jarak_maks(mod)
    print("timecyc GTA IV: %d byte, cuaca %s, %d baris, jarak pandang maks %.0f m"
          % (len(mod), ",".join(sm[0]), sm[1], jm))
    if jm > 600:
        gagal("timecyc di xbox360.rpf ini belum versi mod (jarak pandang > 600 m)")

    for p in paket:
        nama = os.path.basename(p)
        pk = Paket(p, tulis=(mode == "pasang"))
        e = pk.timecyc()
        baru = isi_ukuran(mod, e["size"])
        e, lama, tulis, kc = rencana(pk, baru)
        sl = struktur(lama)
        if not sl:
            gagal(nama + ": timecyc DLC tidak berformat 134 kolom")
        if sl != sm:
            gagal(nama + ": susunan cuaca/baris berbeda dari GTA IV (%s, %d baris)" % (",".join(sl[0]), sl[1]))
        if lama == baru:
            print(nama + ": timecyc sudah versi mod, dilewati")
            continue
        print("%s: timecyc %d byte, blok %d, jarak pandang maks asli %.0f m; %d bagian akan ditulis; hash kepala %s"
              % (nama, e["size"], e["awal"], jarak_maks(lama), len(tulis), "diperbarui" if kc else "dibiarkan"))
        if mode == "cek":
            continue
        os.makedirs(bak, exist_ok=True)
        fb = os.path.join(bak, nama + ".timecyc-bak")
        if os.path.exists(fb):
            gagal("backup sudah ada (sudah pernah dipasang?): " + fb)
        with open(fb, "wb") as f:
            for o in sorted(tulis):
                d = tulis[o][0]
                f.write(o.to_bytes(8, "big") + len(d).to_bytes(4, "big") + d)
        for o in sorted(tulis, reverse=True):  # kepala paket paling akhir
            pk.f.seek(o)
            pk.f.write(tulis[o][1])
        pk.f.flush()
        os.fsync(pk.f.fileno())
        pk.f.close()
        # periksa ulang dari awal
        pk2 = Paket(p)
        _, isi, _, _ = rencana(pk2, baru)
        if isi != baru:
            gagal(nama + ": isi setelah ditulis tidak sesuai")
        print(nama + ": terpasang dan semua hash cocok")
    print("PASS")


main()
