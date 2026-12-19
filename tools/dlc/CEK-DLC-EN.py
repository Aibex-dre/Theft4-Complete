# CEK-DLC-EN.py - hanya membaca: membandingkan paket DLC lama (di SD) dengan paket DLC berbahasa Inggris.
# Pakai: python CEK-DLC-EN.py <folder-dlc-lama> <folder-dlc-inggris>   (PERFORMA-44.py harus di folder yang sama)
import os, sys
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "PERFORMA-44.py"), encoding="utf-8").read()
src = src[:src.index("\ndef main():")]
g = {"__name__": "performa"}
exec(compile(src, "PERFORMA-44.py", "exec"), g)
Paket = g["Paket"]
TARGET = ["common/data/popcycle.dat", "common/data/visualsettings.dat", "xbox360/data/timecyc.dat"]


def lihat(path):
    pk = Paket(path)
    h = pk.h
    nama = h[0x411:0x411 + 128].decode("utf-16-be", "ignore").split("\x00")[0]
    tipe = int.from_bytes(h[0x344:0x348], "big")
    import io, contextlib
    with contextlib.redirect_stdout(io.StringIO()):
        try:
            pk.file("__tidak_ada__")  # membaca tabel file paket
        except SystemExit:
            pass
    files = [e for e in pk.E.values() if not e["dir"]]
    print("== %s" % os.path.basename(path))
    print("   nama: %s | tipe konten %X | ukuran %d | %d file" % (nama, tipe, os.path.getsize(path), len(files)))
    for t in TARGET:
        e = [x for x in files if x["p"] == t]
        print("   %-32s %s" % (t, ("%d byte" % e[0]["size"]) if e else "tidak ada"))
    teks = sorted(x["p"] for x in files if "/text/" in x["p"] or x["p"].startswith("text/"))
    print("   file teks (%d): %s" % (len(teks), ", ".join(teks[:12])))
    return nama


for folder in sys.argv[1:3]:
    print("##### " + folder)
    for root, _, fs in os.walk(folder):
        for f in sorted(fs):
            p = os.path.join(root, f)
            if os.path.getsize(p) > 100 * 1024 * 1024:
                lihat(p)
print("PASS")
