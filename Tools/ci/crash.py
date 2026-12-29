#!/usr/bin/env python3
"""Résume les rapports de plantage de TiBaBa présents sur le Mac : raison et pile du fil fautif."""
import glob, json, os

for path in sorted(glob.glob(os.path.expanduser("~/Library/Logs/DiagnosticReports/**/TiBaBa*.ips"), recursive=True))[-3:]:
    with open(path, encoding="utf-8", errors="replace") as f:
        f.readline()
        try: d = json.load(f)
        except ValueError: print("illisible", path); continue
    print("=====", os.path.basename(path), d.get("exception"), d.get("termination"), json.dumps(d.get("asi"), ensure_ascii=False))
    images = d.get("usedImages", [])
    def show(frames, n):
        for x in frames[:n]:
            i = x.get("imageIndex", -1); name = images[i].get("name", "?") if 0 <= i < len(images) else "?"
            print("  ", name, x.get("symbol", hex(x.get("imageOffset", 0)))[:170], x.get("sourceFile", ""), x.get("sourceLine", ""))
    for k, t in enumerate(d.get("threads", [])):
        if t.get("triggered"): print("fil fautif", k, t.get("queue", t.get("name", ""))); show(t["frames"], 45)
        elif any("CoreRE" == images[x["imageIndex"]].get("name") or "RealityKit" in images[x["imageIndex"]].get("name", "") for x in t["frames"] if 0 <= x.get("imageIndex", -1) < len(images)): print("fil 3D", k, t.get("queue", t.get("name", ""))); show(t["frames"], 25)
        elif k == 0: print("fil principal"); show(t["frames"], 25)
    if d.get("lastExceptionBacktrace"): print("exception"); show(d["lastExceptionBacktrace"], 30)
