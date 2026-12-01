"""Quaternius Universal Base Characters (Superhero erkek) + iki animasyon kütüphanesi -> tek glTF.

UAL1 ve UAL2'nin iskeletleri karakterle aynı adlı ama dinlenme pozları biraz farklı. Her kemik için
yerel fark aktarılır: hedef = hedef_dinlenme * ters(kaynak_dinlenme) * kaynak_poz. Sadece pelvis
konumu (oran ölçeğiyle) aktarılır; diğer kemikler dinlenme uzunluğunda kalır.

Kullanım: python3 tools/bake_character.py <"Godot - UE" klasörü> <AL_Standard.fbx (UAL1 Unreal)> <UAL2_Standard.glb>
Gerekenler: pip install ufbx numpy pillow
"""
import json, shutil, struct, sys
from pathlib import Path
import numpy as np
import ufbx
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "assets" / "models" / "gladiator"
FPS = 30.0
UAL1 = ["Idle_Loop", "Pistol_Idle_Loop", "Pistol_Aim_Neutral", "Pistol_Shoot", "Pistol_Reload",
        "Punch_Jab", "Punch_Cross", "Hit_Chest", "Hit_Head", "Death01", "Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop",
        "Jump_Start", "Jump_Loop", "Jump_Land"]
UAL2 = ["Melee_Hook", "Hit_Knockback", "Slide_Start", "Slide_Loop", "Slide_Exit", "Idle_FoldArms_Loop"]


def qmul(a, b):
    ax, ay, az, aw = a; bx, by, bz, bw = b
    return np.array([aw*bx + ax*bw + ay*bz - az*by, aw*by - ax*bz + ay*bw + az*bx,
                     aw*bz + ax*by - ay*bx + az*bw, aw*bw - ax*bx - ay*by - az*bz])


def qinv(q):
    return np.array([-q[0], -q[1], -q[2], q[3]])


def retarget(tgt_rest, src_rest, pose):
    q = qmul(qmul(tgt_rest, qinv(src_rest)), pose)
    return q / np.linalg.norm(q)


def read_glb(path):
    b = Path(path).read_bytes()
    jl = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20:20 + jl])
    bl = struct.unpack("<I", b[20 + jl:24 + jl])[0]
    return g, b[28 + jl:28 + jl + bl]


def accessor(g, binary, i):
    a = g["accessors"][i]
    bv = g["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    return np.frombuffer(binary, np.float32, a["count"] * n, off).reshape(a["count"], n)


def sample(times, values, t):
    if t <= times[0]:
        return values[0]
    if t >= times[-1]:
        return values[-1]
    k = np.searchsorted(times, t) - 1
    f = (t - times[k]) / (times[k + 1] - times[k])
    a, b = values[k], values[k + 1]
    if len(a) == 4:
        if np.dot(a, b) < 0:
            b = -b
        q = a * (1 - f) + b * f
        return q / np.linalg.norm(q)
    return a * (1 - f) + b * f


def main(char_dir, fbx_path, glb_path):
    char_dir = Path(char_dir)
    g = json.loads((char_dir / "Superhero_Male_FullBody.gltf").read_text())
    names = {n.get("name"): i for i, n in enumerate(g["nodes"])}
    joints = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
    tgt_rest = {j: np.array(g["nodes"][names[j]].get("rotation", [0, 0, 0, 1]), float) for j in joints}
    tgt_pelvis = np.array(g["nodes"][names["pelvis"]].get("translation", [0, 0, 0]), float)

    clips = {}   # ad -> (süre, {kemik: [quat...]}, [pelvis konumu...])
    fbx = ufbx.load_file(str(fbx_path))
    # ufbx nesneleri geçici zincirde serbest kalıp çöküyor: hepsini değişkende tut
    fnodes = {}
    src_rest = {}
    for j in joints:
        n = fbx.find_node(j)
        if n is not None:
            fnodes[j] = n
            lt = n.local_transform
            r = lt.rotation
            src_rest[j] = np.array([r.x, r.y, r.z, r.w])
    plt_ = fnodes["pelvis"].local_transform
    pr = plt_.translation
    src_pelvis = np.array([pr.x, pr.y, pr.z])
    for name in UAL1:
        st = fbx.find_anim_stack("Rig|" + name)
        if st is None:
            print("yok:", name)
            continue
        dur = st.time_end - st.time_begin
        frames = max(2, int(round(dur * FPS)) + 1)
        rots = {j: [] for j in src_rest}
        pel = []
        anim = st.anim
        for f in range(frames):
            t = st.time_begin + min(dur, f / FPS)
            for j in src_rest:
                tr = ufbx.evaluate_transform(anim, fnodes[j], t)
                r = tr.rotation
                rots[j].append(retarget(tgt_rest[j], src_rest[j], np.array([r.x, r.y, r.z, r.w])))
            tp = ufbx.evaluate_transform(anim, fnodes["pelvis"], t)
            p = tp.translation
            pel.append(tgt_pelvis + (np.array([p.x, p.y, p.z]) - src_pelvis) * (tgt_pelvis[2] / src_pelvis[2]))
        clips[name] = (frames, rots, pel)

    g2, b2 = read_glb(glb_path)
    n2 = {n.get("name"): i for i, n in enumerate(g2["nodes"])}
    rest2 = {j: np.array(g2["nodes"][n2[j]].get("rotation", [0, 0, 0, 1]), float) for j in joints if j in n2}
    pel2 = np.array(g2["nodes"][n2["pelvis"]].get("translation", [0, 0, 0]), float)
    for a in g2["animations"]:
        if a["name"] not in UAL2:
            continue
        tracks = {}
        dur = 0.0
        for ch in a["channels"]:
            node = g2["nodes"][ch["target"]["node"]].get("name")
            s = a["samplers"][ch["sampler"]]
            ts = accessor(g2, b2, s["input"])[:, 0]
            tracks[(node, ch["target"]["path"])] = (ts, accessor(g2, b2, s["output"]))
            dur = max(dur, float(ts[-1]))
        frames = max(2, int(round(dur * FPS)) + 1)
        rots = {j: [] for j in rest2}
        pel = []
        for f in range(frames):
            t = min(dur, f / FPS)
            for j in rest2:
                tr = tracks.get((j, "rotation"))
                q = sample(*tr, t) if tr else rest2[j]
                rots[j].append(retarget(tgt_rest[j], rest2[j], np.array(q, float)))
            tr = tracks.get(("pelvis", "translation"))
            p = sample(*tr, t) if tr else pel2
            pel.append(tgt_pelvis + (np.array(p, float) - pel2) * (tgt_pelvis[2] / pel2[2]))
        clips[a["name"]] = (frames, rots, pel)

    # animasyon verisi ayrı bir buffer'a
    blob = bytearray()
    g.setdefault("animations", [])
    bi = len(g["buffers"])
    g["buffers"].append({"uri": "anims.bin", "byteLength": 0})

    def add(arr, typ, minmax=False):
        arr = np.asarray(arr, np.float32)
        while len(blob) % 4:
            blob.append(0)
        g["bufferViews"].append({"buffer": bi, "byteOffset": len(blob), "byteLength": arr.nbytes})
        blob.extend(arr.tobytes())
        acc = {"bufferView": len(g["bufferViews"]) - 1, "componentType": 5126, "count": len(arr), "type": typ}
        if minmax:
            acc["min"] = [float(arr.min())]
            acc["max"] = [float(arr.max())]
        g["accessors"].append(acc)
        return len(g["accessors"]) - 1

    for name, (frames, rots, pel) in clips.items():
        tin = add(np.arange(frames, dtype=np.float32).reshape(-1, 1) / FPS, "SCALAR", True)
        samplers, channels = [], []
        for j, qs in rots.items():
            samplers.append({"input": tin, "output": add(qs, "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": names[j], "path": "rotation"}})
        samplers.append({"input": tin, "output": add(pel, "VEC3"), "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": names["pelvis"], "path": "translation"}})
        g["animations"].append({"name": name, "samplers": samplers, "channels": channels})
    g["buffers"][bi]["byteLength"] = len(blob)

    OUT.mkdir(parents=True, exist_ok=True)
    for img in g["images"]:
        src = char_dir / img["uri"]
        if not src.exists():
            src = char_dir / img["uri"].replace("_png.png", ".png")
        im = Image.open(src)
        im.thumbnail((1024, 1024), Image.LANCZOS)
        img["uri"] = src.name.replace("_png.png", ".png")
        im.save(OUT / img["uri"], optimize=True)
    shutil.copy(char_dir / g["buffers"][0]["uri"], OUT / g["buffers"][0]["uri"])
    (OUT / "anims.bin").write_bytes(bytes(blob))
    (OUT / "gladiator.gltf").write_text(json.dumps(g))
    print("klipler:", len(clips), "anims.bin", len(blob) // 1024, "KB")


if __name__ == "__main__":
    main(*sys.argv[1:4])
    import os
    os._exit(0)          # ufbx çıkışta çöküyor: temizliği atla
