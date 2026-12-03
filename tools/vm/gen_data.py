"""Birinci şahıs düzenini (kollar, silah yerleri, doldurma koreografisi) GDScript sabitlerine döker.
Çıktı: scripts/combat/viewmodel_data.gd (elle düzenlenmez).
Önizleme: python3 tools/vm/reload.py <silah> -> rl_<silah>.png ; python3 tools/vm/layout.py -> idle.png
Kullanım: python3 tools/vm/gen_data.py
"""
import sys
from pathlib import Path
import numpy as np
from reload import *          # noqa: F401,F403  (layout, WP, RL, SHOOT, IDLE, G, ...)
import layout
import current

OUT = Path(__file__).resolve().parents[2] / "scripts" / "combat" / "viewmodel_data.gd"


def f(x):
    return "%.6g" % float(x)


def v3(v):
    return "Vector3(%s, %s, %s)" % tuple(f(a) for a in v)


def quat(q):
    return "Quaternion(%s, %s, %s, %s)" % tuple(f(a) for a in q)


def basis(m):
    # Godot Basis(x_axis, y_axis, z_axis): sütunlar
    return "Basis(%s, %s, %s)" % (v3(m[:3, 0]), v3(m[:3, 1]), v3(m[:3, 2]))


def xform(m):
    return "Transform3D(%s, %s)" % (basis(m[:3, :3]), v3(m[:3, 3]))


def model_axes(w):
    G2, Rc, lo, hi, hide = gun_info(w)
    Rm = Rc.T            # kanonik -> model
    return Rm @ np.array([0, 0, -1.0]), Rm @ np.array([0, 1.0, 0]), Rm @ np.array([1.0, 0, 0]), Rm


def canon_to_model(w, c):
    G2, Rc, lo, hi, hide = gun_info(w)
    return Rc.T @ c


def main():
    lines = ["class_name ViewmodelData", "extends RefCounted",
             "## tools/vm/gen_data.py üretir: elle düzenleme (önizleme ve değerler tools/vm/ içinde).", ""]
    # --- iskelet temel pozu
    pose = current.base_pose()
    names = {i: n.get("name") for i, n in enumerate(G.g["nodes"])}
    bones = sorted(set(current.right) | set(current.left), key=lambda i: names[i])
    lines.append("const BONES := {")
    for i in bones:
        t, q, s = pose.get(i, G.rest[i])
        lines.append('\t"%s": [%s, %s],' % (names[i], v3(t), quat(q)))
    lines.append("}")
    # omuz (köprücük kemiği) konumları: tabanca / uzun silah
    clav = {}
    for cls, w in (("pistol", "luger"), ("long", "rifle")):
        layout.set_sh(w)
        p2, B = layout.setup_pose()
        clav[cls] = {c: p2[G.node(c)][0] for c in ("clavicle_l", "clavicle_r")}
    lines.append("const CLAVICLE := {")
    for cls, d in clav.items():
        lines.append('\t"%s": {"clavicle_l": %s, "clavicle_r": %s},' % (cls, v3(d["clavicle_l"]), v3(d["clavicle_r"])))
    lines.append("}")
    p2, B = layout.setup_pose()
    lines.append("const BODY := %s" % xform(B))
    lines.append("const VM_FOV := %s" % f(layout.VM_FOV))
    lines.append("const POLE := {\"r\": %s, \"l\": %s}" % (v3(layout.POLE["r"]), v3(layout.POLE["l"])))
    lines.append("const HAND := {")
    for s in "rl":
        F, S, N, a = layout.HL[s]
        lines.append('\t"%s": [%s, %s, %s, %s],' % (s, v3(F), v3(S), v3(N), v3(a)))
    lines.append("}")
    # --- silahlar
    lines.append("const GUNS := {")
    for w in WP:
        p = WP[w]
        G2, Rc, lo, hi, hide = gun_info(w)
        M0 = gun_matrix(w)
        fwd, up, right, Rm = model_axes(w)
        t = np.radians(p["tilt"])
        gdir = Rm @ np.array([0, -np.cos(t), np.sin(t)])
        grip = canon_to_model(w, layout.frac(lo, hi, *p["grip"]))
        sup = canon_to_model(w, layout.frac(lo, hi, *p["sup"])) if p["sup"] else None
        muzzle = canon_to_model(w, layout.frac(lo, hi, 1.0, {"luger": 0.8, "revolver": 0.82, "contender": 0.85,
                                                             "shotgun": 0.9, "rifle": 0.75, "crossbow": 0.6}[w]))
        rl, sh = RL[w], SHOOT[w]
        lines.append('\t"%s": {' % w)
        lines.append('\t\t"gun0": %s,' % xform(M0))
        lines.append('\t\t"grip": %s, "grip_dir": %s, "tilt": %s,' % (v3(grip), v3(gdir), f(t)))
        lines.append('\t\t"fwd": %s, "up": %s, "right": %s,' % (v3(fwd), v3(up), v3(right)))
        lines.append('\t\t"sup": %s, "muzzle": %s, "long": %s,' % (v3(sup) if sup is not None else "null", v3(muzzle), "true" if sup is not None else "false"))
        lines.append('\t\t"hide": %s,' % ('["Object_7"]' if w == "crossbow" else "[]"))
        lines.append('\t\t"exclude": %s,' % str(list(__import__("clipview").EXCL[w])).replace("'", '"'))
        lines.append('\t\t"idle": ["%s", %s],' % (IDLE[w][0], f(IDLE[w][1])))
        lines.append('\t\t"shoot_only": "%s", "hide_window": %s,' % ("shell" if w == "luger" else "",
                     '["stick", 0.04, 2.15]' if w == "crossbow" else "[]"))
        if sh["clip"]:
            lines.append('\t\t"shoot": {"clip": "%s", "c0": %s, "c1": %s, "dur": %s, "after": %s},' % (
                sh["clip"], f(sh["c0"]), f(sh["c1"]), f(sh["dur"]), f(sh["after"]) if sh["after"] is not None else "-1.0"))
        else:
            lines.append('\t\t"shoot": {},')
        lines.append('\t\t"recoil": [%s, %s, %s],' % (f(sh["kick"]), f(np.radians(sh["rise"])), f(np.radians(sh["roll"]))))
        lines.append('\t\t"reload": {"time": %s, "clip": "%s",' % (f(rl["time"]), rl["clip"]))
        lines.append('\t\t\t"map": [%s],' % ", ".join("[%s]" % ", ".join(f(x) for x in m) for m in rl["map"]))
        gk = []
        for k in rl["gun"]:
            gk.append("[%s, %s, %s]" % (f(k[0]), v3(np.radians(k[1:4])), v3(k[4:7])))
        lines.append('\t\t\t"gun": [%s],' % ", ".join(gk))
        lk = []
        for u, spec in rl["left"]:
            if spec == "sup":
                lk.append('[%s, "sup"]' % f(u))
            elif spec[0] == "cam":
                lk.append('[%s, "cam", %s, "%s"]' % (f(u), v3(spec[1]), spec[2]))
            elif spec[0] == "node":
                lk.append('[%s, "node", "%s", %s, "%s"]' % (f(u), spec[1], v3(spec[2]), spec[3]))
            elif spec[0] == "frac":
                pm = canon_to_model(w, layout.frac(lo, hi, *spec[1]))
                lk.append('[%s, "pt", %s, %s, "%s"]' % (f(u), v3(pm), v3(spec[2]), spec[3]))
        lines.append('\t\t\t"left": [%s],' % ", ".join(lk))
        lines.append('\t\t\t"events": [%s]},' % ", ".join('[%s, "%s"]' % (f(u), n) for u, n in rl["events"]))
        lines.append("\t},")
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n")
    print("yazıldı:", OUT, len(lines), "satır")


if __name__ == "__main__":
    main()
