# LIST-DLC.py - hanya MEMBACA paket DLC GTA IV (Xbox 360, STFS) dan menulis daftar isinya.
# Tidak ada file yang diubah.
# Pakai: python LIST-DLC.py <paket1> [paket2 ...]
import hashlib, sys

B = 4096
T = 170
L = [T, T * T, T * T * T]


def be3(a, o):
    return (a[o] << 16) | (a[o + 1] << 8) | a[o + 2]


def be4(a, o):
    return int.from_bytes(a[o:o + 4], "big")


def le3(a, o):
    return a[o] | (a[o + 1] << 8) | (a[o + 2] << 16)


class Paket:
    def __init__(self, path):
        self.f = open(path, "rb")
        self.tab = {}
        h = self.baca(0, 0xA000)
        if h[:4] not in (b"LIVE", b"PIRS", b"CON "):
            raise SystemExit("bukan paket Xbox 360: " + path)
        if be4(h, 0x360) != 0x545407F2:
            raise SystemExit("bukan paket GTA IV: " + path)
        self.n = 1 if h[0x37B] & 1 else 2
        self.base = -(-be4(h, 0x340) // B) * B
        self.ftN = h[0x37C] | (h[0x37D] << 8)
        self.ft = le3(h, 0x37E)

    def baca(self, o, n):
        self.f.seek(o)
        d = self.f.read(n)
        if len(d) != n:
            raise SystemExit("paket terpotong")
        return d

    def fis(self, b):
        o = b
        for l in L:
            o += ((b + l) // l) * self.n
            if b < l:
                break
        return o

    def off(self, b):
        return self.base + self.fis(b) * B

    def tabel(self, b):
        g = b // T
        if g not in self.tab:
            self.tab[g] = self.baca(self.base + (self.fis(g * T) - self.n) * B, self.n * B)
        return self.tab[g]

    def cocok(self, b, d):
        t = self.tabel(b)
        e = (b % T) * 24
        h = hashlib.sha1(d).digest()
        for k in range(self.n):
            if t[k * B + e:k * B + e + 20] == h:
                return k
        raise SystemExit("hash blok %d tidak cocok" % b)

    def lanjut(self, b, d):
        k = self.cocok(b, d)
        return be3(self.tabel(b), k * B + (b % T) * 24 + 21)

    def daftar(self):
        r = bytearray()
        b = self.ft
        for _ in range(self.ftN):
            d = self.baca(self.off(b), B)
            r += d
            b = self.lanjut(b, d)
        E = {}
        for i in range(len(r) // 64):
            o = i * 64
            k = r[o + 40] & 63
            if not k:
                continue
            E[i] = dict(nama=r[o:o + k].decode("latin1"), dir=bool(r[o + 40] & 128),
                        urut=bool(r[o + 40] & 64), blok=le3(r, o + 41), awal=le3(r, o + 47),
                        induk=(r[o + 50] << 8) | r[o + 51], size=be4(r, o + 52))
        for e in E.values():
            p = [e["nama"]]
            x = e
            while x["induk"] != 0xFFFF:
                x = E[x["induk"]]
                p.insert(0, x["nama"])
            e["p"] = "/".join(p)
        return sorted(E.values(), key=lambda e: e["p"].lower())


for path in sys.argv[1:]:
    pk = Paket(path)
    print("== %s (salinan tabel hash: %d)" % (path, pk.n))
    for e in pk.daftar():
        if e["dir"]:
            print("  [folder] %s" % e["p"])
        else:
            print("  %12d  blok %8d  %s  %s" % (e["size"], e["awal"], "urut " if e["urut"] else "acak ", e["p"]))
