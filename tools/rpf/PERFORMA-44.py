# PERFORMA-44.py - PERFORMA-30 + kepadatan mobil terpisah (--mobil) + kecerahan (--eksposur, --bloom)
#   + kilap: misc.CrossPMultiplier.GlobalEnvironmentReflection di visualsettings dikali --pantulan persen (bawaan 60).
#
#   jarak pandang (timecyc, kolom 23) dan awal kabut (kolom 24) diperkecil sebanding
#   jumlah pejalan kaki, skenario, mobil jalan dan mobil parkir (popcycle) dikali persen kepadatan
#   kecerahan: Exposure (kolom 35) dan IntensityBloom (kolom 38) timecyc dikali persen
#   jarak LOD mobil dan orang (visualsettings) dikali persen LOD; partikel hujan dibatasi
#
# File yang disentuh (semua di SD, ukuran file tidak berubah):
#   game_root\common.rpf   : popcycle.dat (2 salinan), visualsettings.dat
#   game_root\xbox360.rpf  : timecyc.dat
#   dlc\857A8EB9...  (TLAD): common/data/popcycle.dat, xbox360/data/timecyc.dat
#   dlc\730818697... (TBoGT): common/data/visualsettings.dat, xbox360/data/timecyc.dat
#
# Pakai:
#   python PERFORMA-32.py cek      <root> <backup> [--jarak M] [--kepadatan P] [--lod P] [--hujan N]
#   python PERFORMA-32.py pasang   <root> <backup> [...]
#   python PERFORMA-32.py pulihkan <root> <backup>
# root = G:\switch\theft4-ultimate. Pemasangan pertama menyimpan isi asli ke <backup>; setiap pemasangan
# berikutnya dihitung lagi dari isi asli itu (nilai tidak menumpuk). "pulihkan" mengembalikan semuanya.
import argparse, hashlib, json, os, re, sys, zlib

B = 4096
T = 170
TLAD = "857A8EB9668061FBCA5BDAE398574AFC11274A3854"
TBOGT = "730818697C2367FB739AFDDDAB22183F91F166D654"


def gagal(m):
    print("GAGAL: " + m)
    sys.exit(1)


def be3(a, o):
    return (a[o] << 16) | (a[o + 1] << 8) | a[o + 2]


def be4(a, o):
    return int.from_bytes(a[o:o + 4], "big")


def le3(a, o):
    return a[o] | (a[o + 1] << 8) | (a[o + 2] << 16)


def sha1(d):
    return hashlib.sha1(d).digest()


# ======================================================================= pengubah isi (lebar angka dijaga)
def ganti_token(baris, idx, nilai):
    """Ganti token ke-idx (dipisah spasi/tab) dengan 'nilai', lebar teks tetap sama."""
    toks = list(re.finditer(r"\S+", baris))
    t = toks[idx]
    lama = t.group(0)
    if len(nilai) > len(lama):
        nilai = nilai.rstrip("0").rstrip(".") if "." in nilai else nilai
        if len(nilai) > len(lama):
            raise ValueError("angka %r tidak muat di %r" % (nilai, lama))
    return baris[:t.start()] + nilai.ljust(len(lama)) + baris[t.end():]


def ubah_popcycle(teks, pct, mobil):
    out, n = [], 0
    for l in teks.split(b"\n"):
        s = l.decode("latin1")
        tk = s.split()
        if len(tk) >= 6 and all(re.fullmatch(r"-?\d+", x) for x in tk[:6]) and not s.lstrip().startswith("/"):
            for i in range(4):  # #Peds #Scenario #Cars #prkdcrs
                v = int(tk[i])
                q = pct if i < 2 else mobil  # orang: kepadatan, mobil jalan/parkir: mobil
                b = 0 if v == 0 else max(1, int(round(v * q / 100.0)))
                s = ganti_token(s, i, str(b))
            n += 1
        out.append(s.encode("latin1"))
    if n < 100:
        gagal("popcycle: baris data terlalu sedikit (%d)" % n)
    return b"\n".join(out), n


def ganti_lebar(baris, idx, nilai):
    """Ganti token ke-idx; kalau lebih panjang, ambil dari spasi/tab sesudahnya (minimal 1 tersisa)."""
    t = list(re.finditer(r"\S+", baris))[idx]
    m = re.match(r"[ \t]*", baris[t.end():])
    ws = m.group(0)
    ruang = len(t.group(0)) + max(0, len(ws) - 1)
    if len(nilai) > ruang:
        raise ValueError("angka %r tidak muat" % nilai)
    seg = nilai.ljust(ruang) + (ws[-1] if ws else "")
    return baris[:t.start()] + seg + baris[t.end() + len(ws):]


def ubah_visual(teks, lod, hujan, pantulan=100):
    kunci = {b"car.lod.distance.high": lod, b"car.lod.distance.low": lod,
             b"ped.lod.distance.high": lod, b"pedincar.lod.distance.high": lod}
    out, kena = [], set()
    for l in teks.split(b"\n"):
        s = l.decode("latin1")
        tk = s.split()
        if len(tk) >= 2 and not s.startswith("#"):
            k = tk[0].encode("latin1")
            if k in kunci:
                v = float(tk[1]) * kunci[k] / 100.0
                s = ganti_token(s, 1, "%.2f" % v)
                kena.add(k)
            elif k == b"misc.CrossPMultiplier.GlobalEnvironmentReflection" and pantulan != 100:
                v = float(tk[1]) * pantulan / 100.0
                x = ("%.2f" % v).rstrip("0").rstrip(".")
                try:
                    s = ganti_lebar(s, 1, x)
                    kena.add(k)
                except ValueError:
                    pass  # tidak muat tanpa mengubah ukuran file: dibiarkan seperti aslinya
            elif k == b"rain.NumberParticles":
                s = ganti_token(s, 1, str(min(int(float(tk[1])), hujan)))
                kena.add(k)
        out.append(s.encode("latin1"))
    return b"\n".join(out), sorted(x.decode() for x in kena)


def angka(v):
    x = "%.3f" % v
    return x.rstrip("0").rstrip(".") if "." in x else x


def ganti_bebas(s, idx, nilai):
    t = list(re.finditer(r"\S+", s))[idx]
    return s[:t.start()] + nilai + s[t.end():]


def baris_timecyc(teks):
    r = []
    for l in teks.split(b"\n"):
        st = l.decode("latin1").strip()
        if st and not st.startswith("/"):
            r.append(st.split())
    return r


def baca_tc_asli(path):
    """timecyc asli game: dari xbox360.rpf asli (0x28800, 0x253C byte terkompresi) atau dari file .dat polos."""
    d = open(path, "rb").read()
    if d[:4] == b"RPF2":
        t = zlib.decompressobj(-15).decompress(d[0x28800:0x28800 + 0x253C])
    else:
        t = d
    r = baris_timecyc(t)
    if len(r) != 99 or any(len(x) != 134 for x in r):
        gagal("timecyc asli tidak terbaca (%s)" % path)
    return r


def ubah_timecyc(teks, jarak, eksposur, bloom, asli_rows=None, kolom=(), lampu=100, gelap=100, lumsore=0.0, lummax=0.0, lumdelay=0.0, lummax_siang=0.0, sore_jam=(6, 7, 8, 9), eks_malam=100, ambien_siang=100):
    out, n, maks = [], 0, 0.0
    for l in teks.split(b"\n"):
        s = l.decode("latin1")
        st = s.strip()
        if st and not st.startswith("/"):
            tk = st.split()
            if len(tk) != 134:
                gagal("timecyc: baris tidak 134 kolom")
            if asli_rows is not None and kolom:
                for c in kolom:  # kolom ini diambil dari timecyc asli game (baris yang sama)
                    s = ganti_bebas(s, c, asli_rows[n][c])
                tk = s.strip().split()
            if lampu != 100:  # SprBght (kolom 22): terang halo/sprite lampu jalan
                s = ganti_bebas(s, 22, angka(float(tk[22]) * lampu / 100.0))
            # baris per cuaca: Midnight, 5AM, 6AM, 7AM, 9AM, Midday, 6PM, 7PM, 8PM, 9PM, 10PM
            # siang (6AM-7PM): AmbLightMult (kolom 58, 59) dikali ambien_siang %, supaya ruangan dalam lebih terang;
            # warnanya tetap (hanya pengali), cahaya matahari tidak diubah
            if ambien_siang != 100 and (n % 11) in (2, 3, 4, 5, 6, 7):
                s = ganti_bebas(s, 58, angka(float(tk[58]) * ambien_siang / 100.0))
                s = ganti_bebas(s, 59, angka(float(tk[59]) * ambien_siang / 100.0))
                tk = s.strip().split()
            if gelap != 100 and (n % 11) in (0, 1, 8, 9, 10):  # malam: AmbLightMult0/1 (kolom 58, 59)
                s = ganti_bebas(s, 58, angka(float(tk[58]) * gelap / 100.0))
                s = ganti_bebas(s, 59, angka(float(tk[59]) * gelap / 100.0))
            # sore-malam (6PM, 7PM, 8PM, 9PM): batas bawah adaptasi cahaya (LumMin, kolom 53) dinaikkan,
            # supaya kamera rendah (lebih banyak langit gelap) tidak membuat jalan meledak terang
            if lumsore > 0 and (n % 11) in sore_jam and float(tk[53]) < lumsore:
                s = ganti_bebas(s, 53, angka(lumsore))
            tk = s.strip().split()
            # rentang adaptasi cahaya otomatis: LumMax (kolom 54) paling tinggi LumMin x lummax, supaya terang layar
            # tidak berayun mengikuti arah kamera (asli 256; NoFlicker sekitar 2)
            if lummax > 0 and float(tk[54]) > float(tk[53]) * lummax:
                s = ganti_bebas(s, 54, angka(float(tk[53]) * lummax))
            tk = s.strip().split()
            # siang saja (6AM, 7AM, 9AM, Midday, 6PM): LumMax paling tinggi LumMin x lummax_siang, supaya terang layar
            # tidak berubah menurut arah matahari; malam dibiarkan (lampu malam perlu rentang lebar)
            if lummax_siang > 0 and (n % 11) in (2, 3, 4, 5, 6) and float(tk[54]) > float(tk[53]) * lummax_siang:
                s = ganti_bebas(s, 54, angka(float(tk[53]) * lummax_siang))
            tk = s.strip().split()
            # kecepatan adaptasi cahaya: LumDelay (kolom 55) paling rendah lumdelay, supaya terang layar berubah
            # perlahan, tidak melonjak dalam satu frame (asli 0 - 0.2)
            if lumdelay > 0 and float(tk[55]) < lumdelay:
                s = ganti_bebas(s, 55, angka(lumdelay))
            tk = s.strip().split()
            far, fog = float(tk[23]), float(tk[24])
            f2 = min(far, float(jarak))
            g2 = fog * f2 / far if far > 0 else fog
            s = ganti_token(s, 23, "%.0f" % f2)
            s = ganti_token(s, 24, "%.0f" % g2)
            # malam (Midnight, 8PM, 9PM, 10PM): Exposure dikali eks_malam %, supaya lampu dan langit malam lebih redup
            if eks_malam != 100 and (n % 11) in (0, 8, 9, 10):
                s = ganti_bebas(s, 35, angka(float(tk[35]) * eks_malam / 100.0))
                tk = s.strip().split()
            if eksposur != 100:
                s = ganti_bebas(s, 35, angka(float(tk[35]) * eksposur / 100.0))  # Exposure
            if bloom != 100:
                s = ganti_bebas(s, 38, angka(float(tk[38]) * bloom / 100.0))     # IntensityBloom
            maks = max(maks, f2)
            n += 1
        out.append(s)
    if n != 99:
        gagal("timecyc: %d baris data (harus 99)" % n)
    # ukuran file harus tetap: kelebihan diambil dari baris komentar terpanjang, kekurangan diisi komentar
    size = len(teks)
    lebih = sum(len(x) for x in out) + len(out) - 1 - size
    while lebih > 0:
        k = max((i for i, x in enumerate(out) if x.strip().startswith("//")), key=lambda i: len(out[i]), default=None)
        if k is None or len(out[k].rstrip("\r")) <= 12:
            gagal("timecyc: tidak cukup ruang komentar")
        cr = "\r" if out[k].endswith("\r") else ""
        isi = out[k][:-1] if cr else out[k]
        potong = min(lebih, len(isi) - 12)
        out[k] = isi[:len(isi) - potong] + cr
        lebih -= potong
    hasil = "\n".join(out).encode("latin1")
    if len(hasil) < size:
        hasil = isi_ukuran(hasil, size)
    if len(hasil) != size:
        gagal("timecyc: ukuran tidak bisa dijaga")
    return hasil, maks


def ubah_modifier(teks, pct, ruang_delay=0.0, ruang_mg=0.0, ruang_bloom=100, ruang_pfx=100):
    """timecyclemodifiers*.dat: pengali cahaya sekitar tiap ruangan (AmbientLight0 M, AmbientLight1 M; kolom 9 dan 14)
    dikali pct %. Warna dan kolom lain tidak diubah. Ukuran file tetap (komentar dipendekkan bila perlu)."""
    out, n = [], 0
    for l in teks.split(b"\n"):
        s = l.decode("latin1")
        st = s.strip()
        if st and not st.startswith("/"):
            tk = st.split()
            if len(tk) != 70:
                gagal("timecyclemodifiers: baris tidak 70 kolom")
            if pct != 100:
                for c in (9, 14):
                    s = ganti_bebas(s, c, angka(float(tk[c]) * pct / 100.0))
            # ruangan dengan PostFx (kolom 32 > 0): LumAdaptDelay (54) paling rendah ruang_delay (0 = adaptasi seketika:
            # cahaya berayun saat berjalan), MidGreyValue (36) paling rendah ruang_mg (ruangan yang terlalu gelap)
            if float(tk[32]) > 0:
                if ruang_delay > 0 and 0 <= float(tk[54]) < ruang_delay:
                    s = ganti_bebas(s, 54, angka(ruang_delay))
                if ruang_mg > 0 and 0 <= float(tk[36]) < ruang_mg:
                    s = ganti_bebas(s, 36, angka(ruang_mg))
                # IntensityBloom ruangan (37) dikali ruang_bloom % (pendaran / "bling" ruangan)
                if ruang_bloom != 100 and float(tk[37]) > 0:
                    s = ganti_bebas(s, 37, angka(float(tk[37]) * ruang_bloom / 100.0))
                # PostFxStrength (32): seberapa kuat tampilan ruangan (exposure, warna, saturasi, bloom, adaptasi)
                # menimpa timecyc yang sudah disetel; lebih rendah = ruangan lebih mengikuti setelan luar
                if ruang_pfx != 100:
                    s = ganti_bebas(s, 32, angka(min(1.0, float(tk[32]) * ruang_pfx / 100.0)))
            n += 1
        out.append(s)
    size = len(teks)
    lebih = sum(len(x) for x in out) + len(out) - 1 - size
    while lebih > 0:
        k = max((i for i, x in enumerate(out) if x.strip().startswith("//")), key=lambda i: len(out[i]), default=None)
        if k is None or len(out[k].rstrip("\r")) <= 4:
            gagal("timecyclemodifiers: tidak cukup ruang komentar")
        cr = "\r" if out[k].endswith("\r") else ""
        isi = out[k][:-1] if cr else out[k]
        potong = min(lebih, len(isi) - 4)
        out[k] = isi[:len(isi) - potong] + cr
        lebih -= potong
    hasil = "\n".join(out).encode("latin1")
    if len(hasil) < size:
        hasil = isi_ukuran(hasil, size)
    if len(hasil) != size:
        gagal("timecyclemodifiers: ukuran tidak bisa dijaga")
    return hasil, n


def isi_ukuran(t, n):
    if len(t) > n:
        gagal("teks baru lebih besar dari slot (%d > %d)" % (len(t), n))
    pad = n - len(t)
    if pad == 0:
        return t
    if pad < 2:
        gagal("selisih ukuran 1 byte")
    return t + ((b"/" * (pad - 2) + b"\r\n") if pad >= 3 else b"\r\n")


# ======================================================================= rpf (entri deflate mentah di offset tetap)
RPF = {
    "common.rpf": [("popcycle_a", 0x44000, 594605, 15442, b"// For each zone"),
                   ("popcycle_b", 0x48000, 593598, 14722, b"// For each zone"),
                   ("visualsettings", 0x6B800, 17916, 2058, b"# Visual Configuration Table")],
    "xbox360.rpf": [("timecyc", 0x28800, 92160, 0x253C, None),  # ukuran terkompresi dari tabel isi rpf
                    ("timecyclemodifiers", 0x2B000, 62818, 0x1689, b"//"),
                    ("timecyclemodifiers2", 0x2C800, 15053, 0x06DE, b"//"),
                    ("timecyclemodifiers3", 0x2D000, 40939, 0x0E98, b"//")],
}


def rpf_baca(f, off, size, arc):
    f.seek(off)
    z = f.read(arc)
    u = zlib.decompressobj(-15)
    try:
        t = u.decompress(z)
    except zlib.error:
        return None, None
    if not u.eof or len(t) != size:
        return None, None
    return t, arc


def rpf_kemas(t, arc):
    best = None
    for m in (7, 8, 9):
        for s in (0, 1):
            c = zlib.compressobj(9, 8, -15, m, s)
            z = c.compress(t) + c.flush()
            if best is None or len(z) < len(best):
                best = z
    if len(best) > arc:
        return None
    return best + bytes(arc - len(best))


def ringkas(t, size, cmt, buang_komentar):
    """Isi yang sama dalam bentuk yang lebih mudah dikompres, tepat 'size' byte: spasi di ujung baris dibuang,
    tab berderet jadi satu, (bila diizinkan) baris komentar dibuang, sisanya diisi baris komentar."""
    hasil = []
    for lvl in (1, 2, 3):
        if lvl == 3 and not buang_komentar:
            break
        L = t.replace(b"\r", b"").split(b"\n")
        L = [l.rstrip() for l in L]
        if lvl >= 2:
            L = [re.sub(rb"\t\t+", b"\t", l) for l in L]
        if lvl >= 3:
            L = [l for l in L if l.strip() and not l.lstrip().startswith(cmt)]
        x = b"\r\n".join(L).rstrip(b"\r\n") + b"\r\n"
        if len(x) > size:
            continue
        pad = size - len(x)
        while pad:
            n = min(pad, 80)
            if 0 < pad - n < 3:
                n = pad
            x += (cmt[:1] * (n - 2) + b"\r\n") if n >= 3 else b"\r\n"[:n]
            pad = size - len(x)
        hasil.append(x)
    return hasil


def kunci_isi(t, cmt):
    """Isi data (tanpa komentar/spasi) untuk memastikan ringkas() tidak mengubah arti."""
    return [l.split() for l in t.replace(b"\r", b"").split(b"\n") if l.split() and not l.lstrip().startswith(cmt)]


# ======================================================================= paket STFS (read-only, satu salinan hash)
class Paket:
    def __init__(self, path, tulis=False):
        self.path = path
        self.f = open(path, "r+b" if tulis else "rb")
        h = self.baca(0, 0xA000)
        if h[:4] not in (b"LIVE", b"PIRS", b"CON ") or be4(h, 0x360) != 0x545407F2:
            gagal("bukan paket GTA IV: " + path)
        if h[0x37B] & 1 != 1:
            gagal("jenis paket tidak didukung: " + path)
        self.h = h
        self.base = -(-be4(h, 0x340) // B) * B
        self.ftN = h[0x37C] | (h[0x37D] << 8)
        self.ft = le3(h, 0x37E)
        self.total = be4(h, 0x395)
        self.E = None

    def baca(self, o, n):
        self.f.seek(o)
        d = self.f.read(n)
        if len(d) != n:
            gagal("paket terpotong: " + self.path)
        return d

    def fis(self, b):
        o = b
        for l in (T, T * T, T * T * T):
            o += (b + l) // l
            if b < l:
                break
        return o

    def off(self, b):
        return self.base + self.fis(b) * B

    def tabel_off(self, b, lv):
        if lv == 0:
            return self.base + (self.fis((b // T) * T) - 1) * B
        if lv == 1:
            return self.base + (0xAB if b < T * T else (b // (T * T)) * 0x718F + 1) * B
        return self.base + 0x718F * B

    def file(self, path):
        if self.E is None:
            r = bytearray()
            b = self.ft
            for _ in range(self.ftN):
                d = self.baca(self.off(b), B)
                r += d
                t = self.baca(self.tabel_off(b, 0), B)
                e = (b % T) * 24
                if t[e:e + 20] != sha1(d):
                    gagal("hash tabel file tidak cocok: " + self.path)
                b = be3(t, e + 21)
            E = {}
            for i in range(len(r) // 64):
                o = i * 64
                k = r[o + 40] & 63
                if k:
                    E[i] = dict(nama=r[o:o + k].decode("latin1"), dir=bool(r[o + 40] & 128),
                                urut=bool(r[o + 40] & 64), awal=le3(r, o + 47),
                                induk=(r[o + 50] << 8) | r[o + 51], size=be4(r, o + 52))
            for e in E.values():
                p, x = [e["nama"]], e
                while x["induk"] != 0xFFFF:
                    x = E[x["induk"]]
                    p.insert(0, x["nama"])
                e["p"] = "/".join(p).lower()
            self.E = E
        for e in self.E.values():
            if e["p"] == path and not e["dir"]:
                if not e["urut"]:
                    gagal(path + " tidak berurutan")
                return e
        gagal(path + " tidak ada di paket " + os.path.basename(self.path))

    def isi(self, e):
        n, d = e["size"], bytearray()
        for i in range(-(-n // B)):
            d += self.baca(self.off(e["awal"] + i), B)
        return bytes(d[:n])

    def rencana(self, e, baru, tulis):
        """tulis: dict posisi -> (lama, baru), digabung untuk beberapa file di paket yang sama."""
        n = e["size"]
        if len(baru) != n:
            gagal("ukuran isi baru salah")
        nb = -(-n // B)
        blok = list(range(e["awal"], e["awal"] + nb))

        def cur(o):  # isi terkini posisi o (yang sudah direncanakan atau dari disk)
            return bytearray(tulis[o][1]) if o in tulis else bytearray(self.baca(o, B))

        def lama(o):
            return tulis[o][0] if o in tulis else self.baca(o, B)

        t0 = {}
        for i, b in enumerate(blok):
            o = self.off(b)
            d = bytes(cur(o))
            to = self.tabel_off(b, 0)
            if to not in t0:
                t0[to] = cur(to)
            e0 = (b % T) * 24
            if bytes(t0[to][e0:e0 + 20]) != sha1(d):
                gagal("hash blok %d tidak cocok" % b)
            if i < nb - 1 and be3(t0[to], e0 + 21) != b + 1:
                gagal("rantai blok tidak berurutan")
            s = min(B, n - i * B)
            dn = baru[i * B:i * B + s] + d[s:]
            tulis[o] = (lama(o), bytes(dn))
            t0[to][e0:e0 + 20] = sha1(dn)
        t1 = {}
        for to, tb in t0.items():
            b = next(x for x in blok if self.tabel_off(x, 0) == to)
            o1 = self.tabel_off(b, 1)
            if o1 not in t1:
                t1[o1] = cur(o1)
            e1 = ((b // T) % T) * 24
            if bytes(t1[o1][e1:e1 + 20]) != sha1(bytes(cur(to))):
                gagal("hash tingkat 1 tidak cocok")
            tulis[to] = (lama(to), bytes(tb))
            t1[o1][e1:e1 + 20] = sha1(bytes(tb))
        if self.total <= T * T:
            gagal("ukuran paket tidak seperti yang diharapkan")
        o2 = self.tabel_off(0, 2)
        t2 = cur(o2)
        for o1, tb in t1.items():
            b = next(x for x in blok if self.tabel_off(x, 1) == o1)
            e2 = (b // (T * T)) * 24
            if bytes(t2[e2:e2 + 20]) != sha1(bytes(cur(o1))):
                gagal("hash tingkat 2 tidak cocok")
            tulis[o1] = (lama(o1), bytes(tb))
            t2[e2:e2 + 20] = sha1(bytes(tb))
        h = bytearray(tulis[0][1]) if 0 in tulis else bytearray(self.baca(0, self.base))
        hl = tulis[0][0] if 0 in tulis else self.baca(0, self.base)
        if h[0x381:0x381 + 20] != sha1(bytes(cur(o2))):
            gagal("hash puncak tidak cocok")
        tulis[o2] = (lama(o2), bytes(t2))
        kc = bytes(h[0x32C:0x32C + 20]) == sha1(bytes(h[0x344:self.base]))
        h[0x381:0x381 + 20] = sha1(bytes(t2))
        if kc:
            h[0x32C:0x32C + 20] = sha1(bytes(h[0x344:self.base]))
        tulis[0] = (hl, bytes(h))


# ======================================================================= backup
def cari_dlc(root):
    """{"TLAD": nama file, "TBoGT": nama file} dari paket GTA IV di folder dlc, menurut nama di kepala paket."""
    hasil = {}
    folder = os.path.join(root, "dlc")
    if not os.path.isdir(folder):
        return hasil
    for fn in sorted(os.listdir(folder)):
        p = os.path.join(folder, fn)
        if not os.path.isfile(p) or os.path.getsize(p) < (100 << 20):
            continue
        with open(p, "rb") as f:
            h = f.read(0x500)
        if len(h) < 0x500 or h[:4] not in (b"LIVE", b"PIRS", b"CON ") or be4(h, 0x360) != 0x545407F2:
            continue
        nama = h[0x411:0x411 + 128].decode("utf-16-be", "ignore").split("\x00")[0]
        key = "TLAD" if "Lost and Damned" in nama else "TBoGT" if "Gay Tony" in nama else None
        if key is None:
            continue
        if key in hasil:
            gagal("dua paket %s di %s (%s dan %s): sisakan satu" % (key, folder, hasil[key], fn))
        hasil[key] = fn
    return hasil


def simpan_asli(bak, nama, data):
    p = os.path.join(bak, "asli", nama)
    if not os.path.exists(p):
        os.makedirs(os.path.dirname(p), exist_ok=True)
        with open(p, "wb") as f:
            f.write(data)
    return open(p, "rb").read()


def simpan_daerah(bak, nama, tulis):
    """byte asli setiap posisi yang ditulis: hanya disimpan saat posisi itu pertama kali disentuh."""
    p = os.path.join(bak, "daerah", nama + ".json")
    os.makedirs(os.path.dirname(p), exist_ok=True)
    d = json.load(open(p)) if os.path.exists(p) else {}
    for o, (lama, _) in tulis.items():
        if str(o) not in d:
            d[str(o)] = lama.hex()
    json.dump(d, open(p + ".tmp", "w"))
    os.replace(p + ".tmp", p)


def pulihkan(root, bak):
    folder = os.path.join(bak, "daerah")
    if not os.path.isdir(folder):
        gagal("tidak ada backup di " + folder)
    for fn in sorted(os.listdir(folder)):
        if not fn.endswith(".json"):
            continue
        nama = fn[:-5]
        path = os.path.join(root, "game_root", nama) if nama.endswith(".rpf") else os.path.join(root, "dlc", nama)
        d = json.load(open(os.path.join(folder, fn)))
        with open(path, "r+b") as f:
            for o in sorted(d, key=int, reverse=True):
                f.seek(int(o))
                f.write(bytes.fromhex(d[o]))
            f.flush()
            os.fsync(f.fileno())
        print("dipulihkan:", nama, "(%d bagian)" % len(d))
    print("PASS")


# ======================================================================= utama
def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["cek", "pasang", "pulihkan"])
    ap.add_argument("root")
    ap.add_argument("bak")
    ap.add_argument("--jarak", type=int, default=350)
    ap.add_argument("--kepadatan", type=int, default=50)
    ap.add_argument("--lod", type=int, default=50)
    ap.add_argument("--hujan", type=int, default=4096)
    ap.add_argument("--mobil", type=int, default=75)
    ap.add_argument("--eksposur", type=int, default=100)
    ap.add_argument("--bloom", type=int, default=75)
    ap.add_argument("--pantulan", type=int, default=60)
    ap.add_argument("--kolom-asli", default="",
                    help="kolom timecyc (0 = kolom pertama) yang diambil dari timecyc asli game, dipisah koma")
    ap.add_argument("--lampu", type=int, default=100, help="terang halo lampu jalan (SprBght), persen")
    ap.add_argument("--gelap", type=int, default=100, help="cahaya sekitar malam/ruang gelap (AmbLightMult), persen")
    ap.add_argument("--lumsore", type=float, default=0.0,
                    help="batas bawah LumMin untuk 6PM-9PM (0 = tidak diubah); meredam lampu yang terang saat kamera datar")
    ap.add_argument("--lummax", type=float, default=0.0,
                    help="LumMax paling tinggi LumMin x nilai ini (0 = tidak diubah); meredam cahaya yang berayun")
    ap.add_argument("--lumdelay", type=float, default=0.0,
                    help="LumDelay paling rendah nilai ini (0 = tidak diubah); adaptasi cahaya lebih pelan")
    ap.add_argument("--lummax-siang", type=float, default=0.0,
                    help="seperti --lummax, hanya jam 6AM-6PM (0 = tidak diubah)")
    ap.add_argument("--lumsore-mulai", type=int, default=6, choices=[6, 7, 8, 9],
                    help="--lumsore berlaku mulai jam ini (6 = 6PM seperti dulu; 7, 8, 9: jam sebelumnya tidak ikut gelap)")
    ap.add_argument("--eksposur-malam", type=int, default=100,
                    help="exposure jam malam (Midnight, 8PM, 9PM, 10PM), persen")
    ap.add_argument("--ambien-siang", type=int, default=100,
                    help="cahaya sekitar siang (AmbLightMult, 6AM-7PM), persen: ruangan dalam lebih terang")
    ap.add_argument("--ambien-ruang", type=int, default=100,
                    help="cahaya sekitar di dalam ruangan (timecyclemodifiers: AmbientLight0/1 M), persen")
    ap.add_argument("--ruang-lumdelay", type=float, default=0.0,
                    help="LumAdaptDelay ruangan paling rendah nilai ini (0 = tidak diubah): ruangan tidak berayun")
    ap.add_argument("--ruang-midgrey", type=float, default=0.0,
                    help="MidGrey ruangan paling rendah nilai ini (0 = tidak diubah): ruangan yang terlalu gelap")
    ap.add_argument("--ruang-bloom", type=int, default=100,
                    help="bloom di dalam ruangan (IntensityBloom timecyclemodifiers), persen")
    ap.add_argument("--ruang-postfx", type=int, default=100,
                    help="kekuatan tampilan ruangan menimpa setelan luar (PostFxStrength), persen")
    ap.add_argument("--tc-asli", default=r"C:\BTNX-RPF-ASLI\SD\xbox360.rpf")
    a = ap.parse_args()
    if a.mode == "pulihkan":
        return pulihkan(a.root, a.bak)
    if not (100 <= a.jarak <= 1500 and 10 <= a.kepadatan <= 100 and 20 <= a.lod <= 100 and 512 <= a.hujan <= 16384
            and 10 <= a.mobil <= 100 and 50 <= a.eksposur <= 100 and 0 <= a.bloom <= 100
            and 0 <= a.pantulan <= 100):
        gagal("nilai di luar batas (jarak 100-1500, kepadatan 10-100, lod 20-100, hujan 512-16384)")
    kolom = set()
    for x in a.kolom_asli.split(","):
        x = x.strip()
        if not x:
            continue
        if "-" in x:
            k1, k2 = (int(v) for v in x.split("-", 1))
            kolom.update(range(k1, k2 + 1))
        else:
            kolom.add(int(x))
    kolom.discard(23)  # jarak pandang dan kabut selalu dari --jarak
    kolom.discard(24)
    kolom = sorted(kolom)
    if any(c < 0 or c > 133 or c in (23, 24) for c in kolom):
        gagal("--kolom-asli: kolom 0-133 (kecuali 23 dan 24, jarak pandang)")
    asli_rows = baca_tc_asli(a.tc_asli) if kolom else None
    tulis_mode = a.mode == "pasang"
    print("setelan: jarak pandang %d m, orang %d %%, mobil %d %%, LOD %d %%, partikel hujan %d, eksposur %d %%, bloom %d %%, pantulan lingkungan %d %%, lampu jalan %d %%, cahaya malam %d %%, LumMin sore %g, LumMax x%g, LumDelay min %g, LumMax siang x%g, LumMin sore mulai %dPM, exposure malam %d %%, cahaya sekitar siang %d %%, cahaya sekitar ruangan %d %%, ruangan: LumAdaptDelay min %g, MidGrey min %g"
          % (a.jarak, a.kepadatan, a.mobil, a.lod, a.hujan, a.eksposur, a.bloom, a.pantulan, a.lampu, a.gelap, a.lumsore, a.lummax, a.lumdelay, a.lummax_siang, a.lumsore_mulai, a.eksposur_malam, a.ambien_siang, a.ambien_ruang, a.ruang_lumdelay, a.ruang_midgrey))

    # ---------- rpf
    tc_mod = None
    for rpf, entri in RPF.items():
        path = os.path.join(a.root, "game_root", rpf)
        if not os.path.isfile(path):
            gagal(path + " tidak ada")
        rencana = {}
        with open(path, "rb") as f:
            for nama, off, size, arc, kepala in entri:
                if (nama.startswith("timecyclemodifiers") and a.ambien_ruang == 100 and not a.ruang_lumdelay
                        and not a.ruang_midgrey and a.ruang_bloom == 100 and a.ruang_postfx == 100
                        and not os.path.exists(os.path.join(a.bak, "asli", rpf + "." + nama))):
                    continue  # tidak diminta dan belum pernah diubah: dibiarkan
                kini, arc2 = rpf_baca(f, off, size, arc)
                if kini is None and nama.startswith("timecyclemodifiers"):
                    gagal("%s: %s bukan versi asli game; jalankan MODIFIER-ASLI.ps1 dulu" % (rpf, nama))
                if kini is None or (kepala and not kini.startswith(kepala)):
                    gagal("%s: %s tidak terbaca di 0x%X (rpf ini bukan yang diharapkan)" % (rpf, nama, off))
                f.seek(off)
                raw_kini = f.read(arc2)
                asli = simpan_asli(a.bak, rpf + "." + nama, kini) if tulis_mode else kini
                if os.path.exists(os.path.join(a.bak, "asli", rpf + "." + nama)):
                    asli = open(os.path.join(a.bak, "asli", rpf + "." + nama), "rb").read()
                if nama.startswith("popcycle"):
                    baru, n = ubah_popcycle(asli, a.kepadatan, a.mobil)
                    ket = "%d baris kepadatan" % n
                elif nama.startswith("timecyclemodifiers"):
                    baru, n = ubah_modifier(asli, a.ambien_ruang, a.ruang_lumdelay, a.ruang_midgrey, a.ruang_bloom,
                                            a.ruang_postfx)
                    ket = "%d ruangan, cahaya sekitar %d %%, LumAdaptDelay min %g, MidGrey min %g, bloom %d %%, PostFx %d %%" % (
                        n, a.ambien_ruang, a.ruang_lumdelay, a.ruang_midgrey, a.ruang_bloom, a.ruang_postfx)
                elif nama == "visualsettings":
                    baru, k = ubah_visual(asli, a.lod, a.hujan, a.pantulan)
                    ket = "kunci: " + ", ".join(k)
                else:
                    baru, mk = ubah_timecyc(asli, a.jarak, a.eksposur, a.bloom, asli_rows, kolom, a.lampu, a.gelap, a.lumsore, a.lummax, a.lumdelay, a.lummax_siang,
                                            tuple(range(a.lumsore_mulai, 10)), a.eksposur_malam, a.ambien_siang)
                    tc_mod = baru
                    ket = "jarak maks %.0f m" % mk + (("; kolom asli: %d kolom (%d-%d)" % (len(kolom), kolom[0], kolom[-1])) if kolom else "")
                if len(baru) != size:
                    gagal("%s: ukuran berubah" % nama)
                z = rpf_kemas(baru, arc2)
                if z is None:  # bentuk yang lebih ringkas, arti sama
                    cmt = b"#" if nama == "visualsettings" else b"/"
                    for alt in ringkas(baru, size, cmt, nama == "visualsettings"):
                        if kunci_isi(alt, cmt) != kunci_isi(baru, cmt):
                            continue
                        z = rpf_kemas(alt, arc2)
                        if z is not None:
                            baru = alt
                            break
                if z is None:
                    gagal("%s: hasil kompresi tidak muat di slot rpf" % nama)
                print("%s %s: %s; muat di slot" % (rpf, nama, ket))
                if baru != kini:
                    rencana[off] = (raw_kini, z)
        if tulis_mode and rencana:
            simpan_daerah(a.bak, rpf, rencana)
            with open(path, "r+b") as f:
                for off, (_, z) in rencana.items():
                    f.seek(off)
                    f.write(z)
                f.flush()
                os.fsync(f.fileno())
            with open(path, "rb") as f:
                for nama, off, size, arc, kepala in entri:
                    if off in rencana:
                        t, _ = rpf_baca(f, off, size, arc)
                        if t is None:
                            gagal("%s: %s tidak terbaca setelah ditulis; jalankan 'pulihkan'" % (rpf, nama))
            print("%s: ditulis (%d entri)" % (rpf, len(rencana)))

    # ---------- DLC (paket dikenali dari nama di kepalanya, apa pun nama filenya)
    dlc = cari_dlc(a.root)
    for nama_dlc, file2 in (("TLAD", ["common/data/popcycle.dat", "xbox360/data/timecyc.dat"]),
                            ("TBoGT", ["common/data/visualsettings.dat", "xbox360/data/timecyc.dat"])):
        kode = dlc.get(nama_dlc)
        if kode is None:
            print("%s: paket tidak ada, dilewati" % nama_dlc)
            continue
        path = os.path.join(a.root, "dlc", kode)
        print("%s: paket %s" % (nama_dlc, kode))
        pk = Paket(path, tulis=tulis_mode)
        tulis = {}
        for fp in file2:
            e = pk.file(fp)
            kini = pk.isi(e)
            tag = kode + "." + fp.replace("/", "_")
            asli = simpan_asli(a.bak, tag, kini) if tulis_mode else kini
            if os.path.exists(os.path.join(a.bak, "asli", tag)):
                asli = open(os.path.join(a.bak, "asli", tag), "rb").read()
            if fp.endswith("popcycle.dat"):
                baru, n = ubah_popcycle(asli, a.kepadatan, a.mobil)
                ket = "%d baris kepadatan" % n
            elif fp.endswith("visualsettings.dat"):
                baru, k = ubah_visual(asli, a.lod, a.hujan, a.pantulan)
                ket = "kunci: " + (", ".join(k) if k else "(tidak ada yang cocok)")
            else:
                baru = isi_ukuran(tc_mod, e["size"])
                ket = "timecyc sama dengan GTA IV"
            if len(baru) != e["size"]:
                gagal("%s %s: ukuran berubah" % (nama_dlc, fp))
            print("%s %s: %s" % (nama_dlc, fp, ket))
            if baru != kini:
                pk.rencana(e, baru, tulis)
        if tulis_mode and tulis:
            simpan_daerah(a.bak, kode, tulis)
            for o in sorted(tulis, reverse=True):
                pk.f.seek(o)
                pk.f.write(tulis[o][1])
            pk.f.flush()
            os.fsync(pk.f.fileno())
            pk.f.close()
            pk2 = Paket(path)
            for fp in file2:
                e = pk2.file(fp)
                pk2.rencana(e, pk2.isi(e), {})  # memeriksa semua hash
            print("%s: ditulis, semua hash cocok" % nama_dlc)
    print("PASS")


main()
