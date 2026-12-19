# CEK-DLC-RUANG.py - hanya membaca: daftar file pencahayaan (timecyc*, *modifier*, visualsettings) di paket DLC.
# Pakai: python CEK-DLC-RUANG.py <folder-dlc>   (PERFORMA-44.py harus di folder yang sama)
import io, contextlib, os, sys
here = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(here, "PERFORMA-44.py"), encoding="utf-8").read()
src = src[:src.index("\ndef main():")]
g = {"__name__": "performa"}
exec(compile(src, "PERFORMA-44.py", "exec"), g)
for fn in sorted(os.listdir(sys.argv[1])):
    p = os.path.join(sys.argv[1], fn)
    if not os.path.isfile(p) or os.path.getsize(p) < (100 << 20):
        continue
    pk = g["Paket"](p)
    nama = pk.h[0x411:0x411 + 128].decode("utf-16-be", "ignore").split("\x00")[0]
    with contextlib.redirect_stdout(io.StringIO()):
        try:
            pk.file("__tidak_ada__")
        except SystemExit:
            pass
    print("== %s (%s)" % (nama, fn[:12]))
    for e in sorted(pk.E.values(), key=lambda e: e["p"]):
        if not e["dir"] and any(k in e["p"] for k in ("timecyc", "modifier", "visualsettings", "postfx")):
            print("   %-60s %8d byte%s" % (e["p"], e["size"], "" if e["urut"] else " (tidak berurutan)"))
print("PASS")
