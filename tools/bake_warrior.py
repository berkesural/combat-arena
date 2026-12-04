"""Sci-Fi Warrior Armor (Sketchfab, Vasian-Digital3D, CC-BY 4.0; Character Creator iskeleti) -> oyun karakteri.

Animasyonlar zaten pişirilmiş gladyatörden (assets/models/gladiator/gladiator.gltf, Unreal tipi iskelet) aktarılır.
İki iskeletin kemik eksenleri ve dinlenme pozları (T-pose / A-pose) farklı, bu yüzden dünya uzayında aktarım:
  1) Hedefin kol/bacak kemikleri kaynağın dinlenme pozundaki yönlere çevrilir ("hizalı dinlenme").
  2) Her karede: hedef_dünya = kaynak_dünya * ters(kaynak_dinlenme_dünya) * hedef_hizalı_dünya
  3) Yerel dönüş = ters(ebeveyn_dünya) * dünya. Kalça konumu boy oranıyla aktarılır.
Kullanım: python3 tools/bake_warrior.py <sci-fi_warrior_armor.glb>
Gerekenler: pip install numpy pillow
"""
import io, json, re, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "assets" / "models" / "gladiator" / "gladiator.gltf"
OUT = ROOT / "assets" / "models" / "warrior"
HEAD_Y = 1.62          # oyundaki kafa yüksekliği (RemotePlayer.HEAD_Y ile uyumlu)
TEX = 1024

MAP = {"pelvis": "Hip", "spine_01": "Waist", "spine_02": "Spine01", "spine_03": "Spine02",
       "neck_01": "NeckTwist01", "Head": "Head"}
for s, c in (("l", "L"), ("r", "R")):
    MAP.update({f"clavicle_{s}": f"{c}_Clavicle", f"upperarm_{s}": f"{c}_Upperarm", f"lowerarm_{s}": f"{c}_Forearm",
                f"hand_{s}": f"{c}_Hand", f"thigh_{s}": f"{c}_Thigh", f"calf_{s}": f"{c}_Calf",
                f"foot_{s}": f"{c}_Foot", f"ball_{s}": f"{c}_ToeBase"})
    for f_ue, f_cc in (("index", "Index"), ("middle", "Mid"), ("ring", "Ring"), ("pinky", "Pinky"), ("thumb", "Thumb")):
        for k in (1, 2, 3):
            MAP[f"{f_ue}_0{k}_{s}"] = f"{c}_{f_cc}{k}"
MAP = {k: "CC_Base_" + v for k, v in MAP.items()}
NO_ALIGN = {"pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head"}   # gövde: ikisi de dik, hizalama yok
# yön için kullanılan çocuk kemik (kaynak adlarıyla)
DIR_CHILD = {}
for s in ("l", "r"):
    DIR_CHILD.update({f"clavicle_{s}": f"upperarm_{s}", f"upperarm_{s}": f"lowerarm_{s}", f"lowerarm_{s}": f"hand_{s}",
                      f"hand_{s}": f"middle_01_{s}", f"thigh_{s}": f"calf_{s}", f"calf_{s}": f"foot_{s}",
                      f"foot_{s}": f"ball_{s}"})
    for f in ("index", "middle", "ring", "pinky", "thumb"):
        DIR_CHILD[f"{f}_01_{s}"] = f"{f}_02_{s}"
        DIR_CHILD[f"{f}_02_{s}"] = f"{f}_03_{s}"


def read_glb(path):
    b = Path(path).read_bytes()
    jl = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20:20 + jl])
    bl = struct.unpack("<I", b[20 + jl:24 + jl])[0]
    return g, b[28 + jl:28 + jl + bl]


def q2m(q):
    x, y, z, w = q
    return np.array([[1 - 2*(y*y + z*z), 2*(x*y - z*w), 2*(x*z + y*w)],
                     [2*(x*y + z*w), 1 - 2*(x*x + z*z), 2*(y*z - x*w)],
                     [2*(x*z - y*w), 2*(y*z + x*w), 1 - 2*(x*x + y*y)]])


def m2q(m):
    t = np.trace(m)
    if t > 0:
        s = np.sqrt(t + 1) * 2
        q = [(m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4]
    elif m[0, 0] > m[1, 1] and m[0, 0] > m[2, 2]:
        s = np.sqrt(1 + m[0, 0] - m[1, 1] - m[2, 2]) * 2
        q = [s / 4, (m[0, 1] + m[1, 0]) / s, (m[0, 2] + m[2, 0]) / s, (m[2, 1] - m[1, 2]) / s]
    elif m[1, 1] > m[2, 2]:
        s = np.sqrt(1 + m[1, 1] - m[0, 0] - m[2, 2]) * 2
        q = [(m[0, 1] + m[1, 0]) / s, s / 4, (m[1, 2] + m[2, 1]) / s, (m[0, 2] - m[2, 0]) / s]
    else:
        s = np.sqrt(1 + m[2, 2] - m[0, 0] - m[1, 1]) * 2
        q = [(m[0, 2] + m[2, 0]) / s, (m[1, 2] + m[2, 1]) / s, s / 4, (m[1, 0] - m[0, 1]) / s]
    q = np.array(q)
    return q / np.linalg.norm(q)


def local_mat(n):
    if "matrix" in n:
        return np.array(n["matrix"], float).reshape(4, 4).T
    m = np.eye(4)
    m[:3, :3] = q2m(n.get("rotation", [0, 0, 0, 1])) @ np.diag(n.get("scale", [1, 1, 1]))
    m[:3, 3] = n.get("translation", [0, 0, 0])
    return m


def pure(r):
    """Tekdüze ölçekli 3x3'ten saf dönüş."""
    return r / np.cbrt(np.linalg.det(r))


def between(a, b):
    a = a / np.linalg.norm(a); b = b / np.linalg.norm(b)
    v = np.cross(a, b); c = float(np.dot(a, b))
    if c < -0.9999:
        axis = np.cross(a, [1, 0, 0] if abs(a[0]) < 0.9 else [0, 1, 0]); axis /= np.linalg.norm(axis)
        return 2 * np.outer(axis, axis) - np.eye(3)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


class Rig:
    def __init__(self, g):
        self.g = g
        self.parent = {}
        for i, n in enumerate(g["nodes"]):
            for c in n.get("children", []):
                self.parent[c] = i
        self.local = [local_mat(n) for n in g["nodes"]]
        self.world = {}
        for i in range(len(g["nodes"])):
            self.world_of(i)

    def world_of(self, i):
        if i not in self.world:
            p = self.parent.get(i)
            self.world[i] = (self.world_of(p) if p is not None else np.eye(4)) @ self.local[i]
        return self.world[i]

    def order(self, joints):
        """Ebeveyn önce gelecek şekilde sıralı."""
        depth = lambda i: 0 if i not in self.parent else 1 + depth(self.parent[i])
        return sorted(joints, key=depth)


def sample(ts, vals, t):
    if t <= ts[0]:
        return vals[0]
    if t >= ts[-1]:
        return vals[-1]
    k = int(np.searchsorted(ts, t)) - 1
    f = (t - ts[k]) / (ts[k + 1] - ts[k])
    a, b = vals[k], vals[k + 1]
    if len(a) == 4:
        if np.dot(a, b) < 0:
            b = -b
        q = a * (1 - f) + b * f
        return q / np.linalg.norm(q)
    return a * (1 - f) + b * f


def main(glb_path):
    sg = json.loads(SRC.read_text())
    sbin = (SRC.parent / sg["buffers"][1]["uri"]).read_bytes()     # anims.bin
    src = Rig(sg)
    sname = {n.get("name"): i for i, n in enumerate(sg["nodes"])}

    tg, tbin = read_glb(glb_path)
    tgt = Rig(tg)
    tname = {re.sub(r"_\d+$", "", n.get("name", "")): i for i, n in enumerate(tg["nodes"])}
    # Sketchfab kemikler arasına "_scaleCompensation" düğümleri koyuyor: iskelet kökünün altındaki tüm düğümler
    kids = {}
    for c, p in tgt.parent.items():
        kids.setdefault(p, []).append(c)
    root_j = tg["skins"][0]["joints"][0]
    joints, stack = [], list(kids.get(root_j, []))
    while stack:
        n = stack.pop()
        joints.append(n)
        stack.extend(kids.get(n, []))
    joints = tgt.order(joints)
    rev = {tname[v]: k for k, v in MAP.items() if v in tname}       # hedef düğüm -> kaynak kemik adı
    missing = [k for k, v in MAP.items() if v not in tname]
    if missing:
        print("eşleşmeyen:", missing)

    # 1) hizalı dinlenme (dünya dönüşleri, saf)
    rest_rot = {i: pure(tgt.world[i][:3, :3]) for i in tgt.world}
    aligned = {}
    for j in joints:
        p = tgt.parent[j]
        pr = aligned.get(p, rest_rot[p])
        cur = pure(pr @ tgt.local[j][:3, :3])
        sb = rev.get(j)
        if sb and sb not in NO_ALIGN and sb in DIR_CHILD:
            child = tname[MAP[DIR_CHILD[sb]]]
            # çocuk doğrudan alt düğüm olmayabilir: yönü dünya konumlarından al
            rel = np.linalg.inv(tgt.world[j][:3, :3]) @ (tgt.world[child][:3, 3] - tgt.world[j][:3, 3])
            if np.linalg.norm(rel) > 1e-6:
                d_t = cur @ (rel / np.linalg.norm(rel))
                d_s = src.world[sname[DIR_CHILD[sb]]][:3, 3] - src.world[sname[sb]][:3, 3]
                cur = between(d_t, d_s) @ cur
            else:
                print("yön yok:", sb)
        aligned[j] = cur

    src_rest = {k: pure(src.world[sname[k]][:3, :3]) for k in MAP}
    hip = tname[MAP["pelvis"]]
    src_pel = src.world[sname["pelvis"]][:3, 3]
    ratio = tgt.world[hip][1, 3] / src_pel[1]
    hip_parent_inv = np.linalg.inv(tgt.world[tgt.parent[hip]])

    def accessor(i):
        a = sg["accessors"][i]
        bv = sg["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        return np.frombuffer(sbin, np.float32, a["count"] * n, bv.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    # kaynak hiyerarşisi sırası (dünya dönüşlerini hesaplamak için)
    s_order = src.order(sg["skins"][0]["joints"])
    clips = {}
    for a in sg["animations"]:
        tracks = {}
        for ch in a["channels"]:
            s = a["samplers"][ch["sampler"]]
            tracks[(ch["target"]["node"], ch["target"]["path"])] = (accessor(s["input"])[:, 0], accessor(s["output"]))
        ts = next(iter(tracks.values()))[0]
        frames = len(ts)
        out_rot = {j: [] for j in joints if j in rev}
        out_hip = []
        for f in range(frames):
            t = ts[f]
            sw = {}
            for j in s_order:
                tr = tracks.get((j, "rotation"))
                loc = q2m(sample(*tr, t)) if tr else src.local[j][:3, :3]
                p = src.parent.get(j)
                sw[j] = pure((sw[p] if p in sw else src.world[p][:3, :3]) @ loc) if p is not None else pure(loc)
            tw = {}
            for j in joints:
                p = tgt.parent[j]
                pw = tw.get(p, rest_rot[p])
                sb = rev.get(j)
                if sb:
                    tw[j] = sw[sname[sb]] @ src_rest[sb].T @ aligned[j]
                    out_rot[j].append(m2q(pw.T @ tw[j]))
                else:
                    tw[j] = pure(pw @ tgt.local[j][:3, :3])
            tr = tracks.get((sname["pelvis"], "translation"))
            if tr:
                sp = sample(*tr, t)
                sp_world = src.world[src.parent[sname["pelvis"]]] @ np.append(sp, 1)
            else:
                sp_world = np.append(src_pel, 1)
            pos = tgt.world[hip][:3, 3] + (sp_world[:3] - src_pel) * ratio
            out_hip.append((hip_parent_inv @ np.append(pos, 1))[:3])
        clips[a["name"]] = (ts, out_rot, out_hip)

    # çıktı glTF: hedefin kendi animasyonunu at, boyu oyuna ölçekle, dokuları küçült
    tg["animations"] = []
    head_y = tgt.world[tname["CC_Base_Head"]][1, 3]
    top = next(i for i in range(len(tg["nodes"])) if i not in tgt.parent)
    m = np.array(tg["nodes"][top]["matrix"], float).reshape(4, 4).T
    sc = HEAD_Y / head_y
    m[:3, :] *= sc
    tg["nodes"][top]["matrix"] = list(m.T.reshape(-1))
    tg["nodes"][top]["name"] = "Warrior"

    blob = bytearray()
    tg["buffers"] = [{"uri": "warrior.bin", "byteLength": len(tbin)}, {"uri": "anims.bin", "byteLength": 0}]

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
        old.unlink()
    img_views = set()
    for k, img in enumerate(tg["images"]):
        img_views.add(img["bufferView"])
        bv = tg["bufferViews"][img.pop("bufferView")]
        data = tbin[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        im = Image.open(io.BytesIO(data))
        im.thumbnail((TEX, TEX), Image.LANCZOS)
        fn = f"tex_{k:02d}.png"
        im.save(OUT / fn, optimize=True)
        img.pop("mimeType", None)
        img["uri"] = fn
    # dokular artık ayrı PNG: o bufferView'ları sil, kalanları sıkıştır ve yeniden numarala
    packed = bytearray()
    views, remap = [], {}
    for i, bv in enumerate(tg["bufferViews"]):
        if i in img_views:
            continue
        if bv["buffer"] == 0:
            while len(packed) % 4:
                packed.append(0)
            o = bv.get("byteOffset", 0)
            data = tbin[o:o + bv["byteLength"]]
            bv["byteOffset"] = len(packed)
            packed.extend(data)
        remap[i] = len(views)
        views.append(bv)
    tg["bufferViews"] = views
    for acc in tg["accessors"]:
        if "bufferView" in acc:
            acc["bufferView"] = remap[acc["bufferView"]]
    tbin = bytes(packed)
    tg["buffers"][0]["byteLength"] = len(tbin)
    (OUT / "warrior.bin").write_bytes(tbin)
    (OUT / "anims.bin").write_bytes(bytes(blob))
    (OUT / "warrior.gltf").write_text(json.dumps(tg))
    print("klipler:", len(clips), "ölçek", round(sc, 4), "anims.bin", len(blob) // 1024, "KB")
    # oyunda kullanılmayan veriyi at (morph hedefleri, ikinci UV), uzaktaki rakip için 512 px doku yeter
    import slim_gltf
    slim_gltf.main(OUT / "warrior.gltf", 512)


if __name__ == "__main__":
    main(sys.argv[1])
