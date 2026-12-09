"""PS1/Low Poly Night Vision Special Forces Soldier (Sketchfab, Jellypack, CC-BY 4.0) -> rakip ve oyuncu karakteri.

Modelin kendi klipleri yalnız yürüyüş/duruş; koşu, zıplama, kayma, ölüm vb. gladyatörün pişmiş UAL kliplerinden
(Quaternius Universal Animation Library, CC0) dünya uzayında aktarılır: yöntem tools/bake_warrior.py ile aynı.
Bu iskelette eller ve ayaklar IK hedefi olarak köke bağlı; aktarımdan önce eller alt kola, ayak denetçileri
baldıra taşınır (dinlenme dünya konumları değişmez, deri bağları dünya tabanlı olduğundan bozulmaz).
Gövde kemikleri "Hips"/"Spine" diye yeniden adlandırılır (AnimDriver üst gövde süzgeci "spine" adını arar).
Modelin elindeki iki silah ağı atılır (oyunun kendi silahı var).
Kullanım: python3 tools/bake_soldier.py <sketchfab glTF klasörü (scene.gltf, scene.bin, textures/)>
Gerekenler: pip install numpy pillow
"""
import json, re, sys
from pathlib import Path
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from bake_warrior import Rig, between, m2q, pure, q2m, sample, SRC, HEAD_Y  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "models" / "soldier"

# kaynak (UE tipi) -> hedef (sayı soneksiz ad)
MAP = {"pelvis": "Spinelower", "spine_03": "Spineupper", "neck_01": "Neck", "Head": "head"}
for s, c in (("l", "L"), ("r", "R")):
    MAP.update({f"upperarm_{s}": f"ArmUpper.{c}", f"lowerarm_{s}": f"ArmLower.{c}", f"hand_{s}": f"HandWrist.{c}",
                f"thigh_{s}": f"LegThigh.{c}", f"calf_{s}": f"LegShin.{c}", f"foot_{s}": f"Foot.{c}"})
NO_ALIGN = {"pelvis", "spine_03", "neck_01", "Head"}
# hizalama: kaynak kemik -> (kaynak yön çocuğu, hedef yön çocuğu)
DIR = {}
for s, c in (("l", "L"), ("r", "R")):
    DIR.update({f"upperarm_{s}": ("lowerarm_" + s, f"ArmLower.{c}"), f"lowerarm_{s}": ("hand_" + s, f"HandWrist.{c}"),
                f"hand_{s}": ("middle_01_" + s, f"Fingers.{c}"), f"thigh_{s}": ("calf_" + s, f"LegShin.{c}"),
                f"calf_{s}": ("foot_" + s, f"Foot.{c}"), f"foot_{s}": ("ball_" + s, f"FootToe.{c}")})
REPARENT = {"HandWrist.L": "ArmLower.L", "HandWrist.R": "ArmLower.R", "Footctrl.L": "LegShin.L",
            "Footctrl.R": "LegShin.R"}
RENAME = {"Spinelower": "Hips", "Spineupper": "Spine"}
TEX = 256
HEIGHT = 1.8           # başın tepesi (m); Sci-Fi Warrior ile aynı boy


def main(folder):
    folder = Path(folder)
    tg = json.loads((folder / "scene.gltf").read_text())
    tbin = (folder / "scene.bin").read_bytes()
    base = lambda n: re.sub(r"_\d+$", "", n.get("name", ""))
    tname = {base(n): i for i, n in enumerate(tg["nodes"])}

    # 0) silah ağlarını at, elleri/ayakları zincire bağla
    for n in tg["nodes"]:
        if "mesh" in n and tg["materials"][tg["meshes"][n["mesh"]]["primitives"][0]["material"]]["name"] == "weapons":
            del n["mesh"], n["skin"]
    rig0 = Rig(tg)
    for child, par in REPARENT.items():
        c, p = tname[child], tname[par]
        old = rig0.parent[c]
        tg["nodes"][old]["children"].remove(c)
        tg["nodes"][p].setdefault("children", []).append(c)
        m = np.linalg.inv(rig0.world[p]) @ rig0.world[c]
        n = tg["nodes"][c]
        for k in ("translation", "rotation", "scale"):
            n.pop(k, None)
        n["matrix"] = list(m.T.reshape(-1))
    tgt = Rig(tg)

    sg = json.loads(SRC.read_text())
    sbin = (SRC.parent / sg["buffers"][1]["uri"]).read_bytes()
    src = Rig(sg)
    sname = {n.get("name"): i for i, n in enumerate(sg["nodes"])}

    root_j = tg["skins"][0]["joints"][0]
    kids = {}
    for c, p in tgt.parent.items():
        kids.setdefault(p, []).append(c)
    joints, stack = [], list(kids.get(root_j, []))
    while stack:
        n = stack.pop()
        joints.append(n)
        stack.extend(kids.get(n, []))
    joints = tgt.order(joints)
    rev = {tname[v]: k for k, v in MAP.items()}

    rest_rot = {i: pure(tgt.world[i][:3, :3]) for i in tgt.world}
    aligned = {}
    for j in joints:
        p = tgt.parent[j]
        cur = pure(aligned.get(p, rest_rot[p]) @ tgt.local[j][:3, :3])
        sb = rev.get(j)
        if sb and sb not in NO_ALIGN and sb in DIR:
            s_child, t_child = DIR[sb]
            rel = np.linalg.inv(tgt.world[j][:3, :3]) @ (tgt.world[tname[t_child]][:3, 3] - tgt.world[j][:3, 3])
            d_t = cur @ (rel / np.linalg.norm(rel))
            d_s = src.world[sname[s_child]][:3, 3] - src.world[sname[sb]][:3, 3]
            cur = between(d_t, d_s) @ cur
            if sb.startswith("hand_"):
                # el: yön tek başına yetmez, başparmakla dönüşü (avuç yönü) de eşle
                side = sb[-1]
                tt = tgt.world[tname["ThumbBase." + side.upper()]][:3, 3] - tgt.world[j][:3, 3]
                tt = cur @ np.linalg.inv(rest_rot[j]) @ tt
                ts_ = src.world[sname["thumb_01_" + side]][:3, 3] - src.world[sname[sb]][:3, 3]
                ax = d_s / np.linalg.norm(d_s)
                pa = lambda v: (v - ax * np.dot(v, ax)) / np.linalg.norm(v - ax * np.dot(v, ax))
                a, b = pa(tt), pa(ts_)
                ang = np.arctan2(np.dot(np.cross(a, b), ax), np.dot(a, b))
                k = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
                cur = (np.eye(3) + np.sin(ang) * k + (1 - np.cos(ang)) * k @ k) @ cur
        aligned[j] = cur

    src_rest = {k: pure(src.world[sname[k]][:3, :3]) for k in MAP}
    hip = tname["Spinelower"]
    src_pel = src.world[sname["pelvis"]][:3, 3]
    # boy oranı: kalça yüksekliği (ayak tabanından)
    foot_y = min(tgt.world[tname["Foot.L"]][1, 3], tgt.world[tname["Foot.R"]][1, 3])
    sfoot_y = src.world[sname["foot_l"]][1, 3]
    ratio = (tgt.world[hip][1, 3] - foot_y) / (src_pel[1] - sfoot_y)
    hip_parent_inv = np.linalg.inv(tgt.world[tgt.parent[hip]])

    def accessor(i):
        a = sg["accessors"][i]
        bv = sg["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(sbin, np.float32, a["count"] * n, bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    s_order = src.order(sg["skins"][0]["joints"])
    clips = {}
    for a in sg["animations"]:
        tracks = {}
        for ch in a["channels"]:
            s = a["samplers"][ch["sampler"]]
            tracks[(ch["target"]["node"], ch["target"]["path"])] = (accessor(s["input"])[:, 0], accessor(s["output"]))
        ts = next(iter(tracks.values()))[0]
        out_rot = {j: [] for j in joints if j in rev}
        out_hip = []
        for t in ts:
            sw = {}
            for j in s_order:
                tr = tracks.get((j, "rotation"))
                loc = q2m(sample(*tr, t)) if tr else src.local[j][:3, :3]
                p = src.parent.get(j)
                sw[j] = pure((sw[p] if p in sw else src.world[p][:3, :3]) @ loc) if p is not None else pure(loc)
            tw = {}
            for j in joints:
                pw = tw.get(tgt.parent[j], rest_rot[tgt.parent[j]])
                sb = rev.get(j)
                if sb:
                    tw[j] = sw[sname[sb]] @ src_rest[sb].T @ aligned[j]
                    out_rot[j].append(m2q(pw.T @ tw[j]))
                else:
                    tw[j] = pure(pw @ tgt.local[j][:3, :3])
            tr = tracks.get((sname["pelvis"], "translation"))
            sp_world = (src.world[src.parent[sname["pelvis"]]] @ np.append(sample(*tr, t), 1)) if tr else np.append(src_pel, 1)
            pos = tgt.world[hip][:3, 3] + (sp_world[:3] - src_pel) * ratio
            out_hip.append((hip_parent_inv @ np.append(pos, 1))[:3])
        clips[a["name"]] = (ts, out_rot, out_hip)

    # ölçek: kafa oyundaki yüksekliğe
    head_y = tgt.world[tname["head"]][1, 3] - foot_y
    top = next(i for i in range(len(tg["nodes"])) if i not in tgt.parent)
    m = np.array(tg["nodes"][top]["matrix"], float).reshape(4, 4).T
    sc = HEAD_Y / head_y
    m[:3, :] *= sc
    m[1, 3] -= foot_y * sc
    tg["nodes"][top]["matrix"] = list(m.T.reshape(-1))
    # taban: bağ uzayındaki en alçak köşe (ayak bileği değil) y=0'a otursun
    sk = tg["skins"][0]
    a = tg["accessors"][sk["inverseBindMatrices"]]
    bv = tg["bufferViews"][a["bufferView"]]
    ibm = np.frombuffer(tbin, np.float32, a["count"] * 16, bv.get("byteOffset", 0) + a.get("byteOffset", 0))
    ibm = ibm.reshape(-1, 4, 4).transpose(0, 2, 1)
    prims = [pr for n in tg["nodes"] if "mesh" in n for pr in tg["meshes"][n["mesh"]]["primitives"]]
    low = min(tg["accessors"][pr["attributes"]["POSITION"]]["min"][1] for pr in prims)
    high = max(tg["accessors"][pr["attributes"]["POSITION"]]["max"][1] for pr in prims)
    bind = lambda y: (Rig(tg).world[sk["joints"][1]] @ ibm[1] @ np.array([0, y, 0, 1]))[1]
    # boy: başın tepesi HEIGHT'a (kafa kemiği bu modelde boyun dibinde), sonra taban y=0
    k = HEIGHT / (bind(high) - bind(low))
    m[:3, :] *= k
    tg["nodes"][top]["matrix"] = list(m.T.reshape(-1))
    m[1, 3] -= bind(low)
    tg["nodes"][top]["matrix"] = list(m.T.reshape(-1))
    tg["nodes"][top]["name"] = "Soldier"
    for j in tg["skins"][0]["joints"]:          # Sketchfab'ın sayı soneklerini at
        n = tg["nodes"][j]
        b = base(n)
        n["name"] = RENAME.get(b, b)

    tg["animations"] = []
    blob = bytearray()
    tg["buffers"] = [{"uri": "soldier.bin", "byteLength": len(tbin)}, {"uri": "anims.bin", "byteLength": 0}]

    def add(arr, typ, minmax=False):
        arr = np.asarray(arr, np.float32)
        while len(blob) % 4:
            blob.append(0)
        tg["bufferViews"].append({"buffer": 1, "byteOffset": len(blob), "byteLength": arr.nbytes})
        blob.extend(arr.tobytes())
        acc = {"bufferView": len(tg["bufferViews"]) - 1, "componentType": 5126, "count": len(arr), "type": typ}
        if minmax:
            acc["min"] = [float(arr.min())]; acc["max"] = [float(arr.max())]
        tg["accessors"].append(acc)
        return len(tg["accessors"]) - 1

    for name, (ts, rots, hipv) in clips.items():
        tin = add(np.asarray(ts).reshape(-1, 1), "SCALAR", True)
        samplers, channels = [], []
        for j, qs in rots.items():
            samplers.append({"input": tin, "output": add(qs, "VEC4"), "interpolation": "LINEAR"})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": j, "path": "rotation"}})
        samplers.append({"input": tin, "output": add(hipv, "VEC3"), "interpolation": "LINEAR"})
        channels.append({"sampler": len(samplers) - 1, "target": {"node": hip, "path": "translation"}})
        tg["animations"].append({"name": name, "samplers": samplers, "channels": channels})
    tg["buffers"][1]["byteLength"] = len(blob)

    OUT.mkdir(parents=True, exist_ok=True)
    for old in OUT.glob("*"):
        if old.suffix != ".import":
            old.unlink()
    for img in tg["images"]:
        fn = Path(img["uri"]).name
        im = Image.open(folder / img["uri"])
        im.thumbnail((TEX, TEX), Image.NEAREST)
        im.save(OUT / fn, optimize=True)
        img["uri"] = fn
    (OUT / "soldier.bin").write_bytes(tbin)
    (OUT / "anims.bin").write_bytes(bytes(blob))
    (OUT / "soldier.gltf").write_text(json.dumps(tg))
    print("klipler:", len(clips), "ölçek", round(sc, 4), "oran", round(ratio, 3), "anims.bin", len(blob) // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1])
