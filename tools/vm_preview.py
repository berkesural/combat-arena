"""Birinci şahıs görünümün (kollar + silah) çevrimdışı önizlemesi: Godot olmadan, CI'a gitmeden açıları ve
doldurma kareleri kontrol etmek için. glTF'leri okur, iskeleti poza sokar, deri bağlı meshleri hesaplar ve
basit bir z-tamponlu çizici ile kamera görüntüsü üretir (Camera3D: -Z'ye bakar, dikey FOV).
Bu dosya bir kütüphane; viewmodel düzeni tools/vm_layout.py içinde.
Gerekenler: pip install numpy pillow
"""
import json, struct
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent


# --- dörtlükler ve matrisler (glTF düzeni: x, y, z, w) ---------------------------------------------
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


def trs(t=(0, 0, 0), r=(0, 0, 0, 1), s=(1, 1, 1)):
    m = np.eye(4)
    m[:3, :3] = q2m(r) @ np.diag(s)
    m[:3, 3] = t
    return m


def rot(axis, ang):
    axis = np.asarray(axis, float) / np.linalg.norm(axis)
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + np.sin(ang) * k + (1 - np.cos(ang)) * k @ k


def look_basis(fwd, up=(0, 1, 0)):
    """Godot Basis.looking_at: -Z ileri, +Y yukarı."""
    z = -np.asarray(fwd, float); z /= np.linalg.norm(z)
    x = np.cross(up, z); x /= np.linalg.norm(x)
    y = np.cross(z, x)
    return np.stack([x, y, z], 1)


def slerp(a, b, f):
    if np.dot(a, b) < 0:
        b = -b
    q = a * (1 - f) + b * f
    return q / np.linalg.norm(q)


# --- glTF -----------------------------------------------------------------------------------------
class Gltf:
    def __init__(self, path):
        path = Path(path)
        self.dir = path.parent
        if path.suffix == ".glb":
            b = path.read_bytes()
            jl = struct.unpack("<I", b[12:16])[0]
            self.g = json.loads(b[20:20 + jl])
            bl = struct.unpack("<I", b[20 + jl:24 + jl])[0]
            self.bufs = [b[28 + jl:28 + jl + bl]]
        else:
            self.g = json.loads(path.read_text())
            self.bufs = [(self.dir / bf["uri"]).read_bytes() for bf in self.g["buffers"]]
        g = self.g
        self.parent = {}
        for i, n in enumerate(g["nodes"]):
            for c in n.get("children", []):
                self.parent[c] = i
        self.names = {n.get("name"): i for i, n in enumerate(g["nodes"])}
        self.rest = []
        for n in g["nodes"]:
            if "matrix" in n:
                m = np.array(n["matrix"], float).reshape(4, 4).T
                s = np.linalg.norm(m[:3, :3], axis=0)
                self.rest.append((m[:3, 3].copy(), m2q(m[:3, :3] / s), s))
            else:
                self.rest.append((np.array(n.get("translation", [0, 0, 0]), float),
                                  np.array(n.get("rotation", [0, 0, 0, 1]), float),
                                  np.array(n.get("scale", [1, 1, 1]), float)))
        self._tex = {}

    def acc(self, i):
        a = self.g["accessors"][i]
        bv = self.g["bufferViews"][a["bufferView"]]
        n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        dt = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5122: np.int16, 5121: np.uint8, 5120: np.int8}[a["componentType"]]
        item = np.dtype(dt).itemsize * n
        stride = bv.get("byteStride", item)
        off = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        raw = np.frombuffer(self.bufs[bv["buffer"]], np.uint8, (a["count"] - 1) * stride + item, off)
        if stride != item:
            idx = (np.arange(a["count"])[:, None] * stride + np.arange(item)[None, :]).reshape(-1)
            raw = raw[idx]
        v = np.frombuffer(raw.tobytes(), dt).reshape(a["count"], n).astype(np.float64)
        if a.get("normalized"):
            v /= {np.uint8: 255.0, np.uint16: 65535.0, np.int8: 127.0, np.int16: 32767.0}[dt]
        return v

    def node(self, name):
        if name in self.names:
            return self.names[name]
        for k, i in self.names.items():
            if k and k.startswith(name):
                return i
        raise KeyError(name)

    def worlds(self, pose=None):
        """pose: {düğüm: (t, q, s)} yerel değerler; verilmeyen dinlenme."""
        pose = pose or {}
        W = {}

        def w(i):
            if i not in W:
                t, q, s = pose.get(i, self.rest[i])
                L = trs(t, q, s)
                W[i] = (w(self.parent[i]) if i in self.parent else np.eye(4)) @ L
            return W[i]
        for i in range(len(self.g["nodes"])):
            w(i)
        return W

    def clip(self, name):
        for a in self.g.get("animations", []):
            if a.get("name") == name:
                return a
        raise KeyError(name)

    def clip_len(self, name):
        a = self.clip(name)
        return max(float(self.acc(s["input"])[-1, 0]) for s in a["samplers"])

    def sample(self, name, t, pose=None, only=None):
        """Klibi t anında örnekler, pose sözlüğünü günceller. only: düğüm kümesi (filtre)."""
        pose = dict(pose or {})
        a = self.clip(name)
        for ch in a["channels"]:
            j = ch["target"]["node"]
            if only is not None and j not in only:
                continue
            s = a["samplers"][ch["sampler"]]
            ts = self.acc(s["input"])[:, 0]
            vals = self.acc(s["output"])
            if s.get("interpolation") == "CUBICSPLINE":
                vals = vals[1::3]
            if t <= ts[0]:
                v = vals[0]
            elif t >= ts[-1]:
                v = vals[-1]
            else:
                k = int(np.searchsorted(ts, t)) - 1
                f = (t - ts[k]) / (ts[k + 1] - ts[k])
                if s.get("interpolation") == "STEP":
                    v = vals[k]
                else:
                    v = slerp(vals[k], vals[k + 1], f) if ch["target"]["path"] == "rotation" else vals[k] * (1 - f) + vals[k + 1] * f
            tt, q, sc = pose.get(j, self.rest[j])
            path = ch["target"]["path"]
            if path == "rotation":
                q = np.asarray(v, float)
            elif path == "translation":
                tt = np.asarray(v, float)
            elif path == "scale":
                sc = np.asarray(v, float)
            pose[j] = (tt, q, sc)
        return pose

    def texture(self, mat_i):
        if mat_i in self._tex:
            return self._tex[mat_i]
        img = None
        try:
            m = self.g["materials"][mat_i]
            pb = m.get("pbrMetallicRoughness", {})
            col = np.array(pb.get("baseColorFactor", [1, 1, 1, 1])[:3])
            if "baseColorTexture" in pb:
                src = self.g["images"][self.g["textures"][pb["baseColorTexture"]["index"]]["source"]]
                img = Image.open(self.dir / src["uri"]).convert("RGB")
                img.thumbnail((256, 256))
                img = np.asarray(img, float) / 255.0
        except Exception:
            col = np.array([0.6, 0.6, 0.6])
        self._tex[mat_i] = (img, col)
        return self._tex[mat_i]

    def meshes(self, W, hide=()):
        """Dünya uzayında üçgenler: [(köşeler Nx3, üçgen indisleri Mx3, renk Mx3)]."""
        out = []
        for i, n in enumerate(self.g["nodes"]):
            if "mesh" not in n or n.get("name") in hide:
                continue
            for p in self.g["meshes"][n["mesh"]]["primitives"]:
                pos = self.acc(p["attributes"]["POSITION"])
                if "skin" in n:
                    sk = self.g["skins"][n["skin"]]
                    ibm = self.acc(sk["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
                    mats = np.array([W[j] @ ibm[k] for k, j in enumerate(sk["joints"])])
                    J = self.acc(p["attributes"]["JOINTS_0"]).astype(int)
                    Wt = self.acc(p["attributes"]["WEIGHTS_0"])
                    Wt = Wt / np.maximum(Wt.sum(1, keepdims=True), 1e-9)
                    v = np.zeros_like(pos)
                    for c in range(4):
                        M = mats[J[:, c]]
                        v += Wt[:, c:c + 1] * (np.einsum("nij,nj->ni", M[:, :3, :3], pos) + M[:, :3, 3])
                else:
                    M = W[i]
                    v = pos @ M[:3, :3].T + M[:3, 3]
                tri = self.acc(p["indices"]).astype(int).reshape(-1, 3) if "indices" in p else np.arange(len(pos)).reshape(-1, 3)
                img, col = self.texture(p.get("material", 0)) if "material" in p else (None, np.array([0.6, 0.6, 0.6]))
                if img is not None and "TEXCOORD_0" in p["attributes"]:
                    uv = self.acc(p["attributes"]["TEXCOORD_0"])
                    c_uv = uv[tri].mean(1)
                    h, w = img.shape[:2]
                    px = (np.mod(c_uv[:, 0], 1.0) * (w - 1)).astype(int)
                    py = (np.mod(c_uv[:, 1], 1.0) * (h - 1)).astype(int)
                    colors = img[py, px] * col
                else:
                    colors = np.tile(col, (len(tri), 1))
                out.append((v, tri, colors))
        return out


# --- çizici ------------------------------------------------------------------------------------------
def render(parts, fov_deg=100.0, size=(640, 360), bg=(0.12, 0.07, 0.05), marks=()):
    """parts: kamera uzayında [(köşeler, üçgenler, renkler)]. Dikey FOV (Godot KEEP_HEIGHT)."""
    W, H = size
    f = (H / 2) / np.tan(np.radians(fov_deg) / 2)
    img = np.ones((H, W, 3)) * np.array(bg)
    zb = np.full((H, W), np.inf)
    light = np.array([0.3, 0.8, 0.5]); light /= np.linalg.norm(light)
    for v, tri, colors in parts:
        z = -v[:, 2]
        sx = W / 2 + v[:, 0] / np.maximum(z, 1e-4) * f
        sy = H / 2 - v[:, 1] / np.maximum(z, 1e-4) * f
        a, b, c = v[tri[:, 0]], v[tri[:, 1]], v[tri[:, 2]]
        nrm = np.cross(b - a, c - a)
        nl = np.linalg.norm(nrm, axis=1, keepdims=True)
        nrm = nrm / np.maximum(nl, 1e-12)
        shade = 0.35 + 0.65 * np.abs(nrm @ light)
        ok = (z[tri] > 0.02).all(1)
        for k in np.nonzero(ok)[0]:
            i0, i1, i2 = tri[k]
            xs = np.array([sx[i0], sx[i1], sx[i2]]); ys = np.array([sy[i0], sy[i1], sy[i2]])
            x0, x1 = int(max(0, np.floor(xs.min()))), int(min(W - 1, np.ceil(xs.max())))
            y0, y1 = int(max(0, np.floor(ys.min()))), int(min(H - 1, np.ceil(ys.max())))
            if x0 > x1 or y0 > y1:
                continue
            gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
            d = (ys[1] - ys[2]) * (xs[0] - xs[2]) + (xs[2] - xs[1]) * (ys[0] - ys[2])
            if abs(d) < 1e-9:
                continue
            l0 = ((ys[1] - ys[2]) * (gx - xs[2]) + (xs[2] - xs[1]) * (gy - ys[2])) / d
            l1 = ((ys[2] - ys[0]) * (gx - xs[2]) + (xs[0] - xs[2]) * (gy - ys[2])) / d
            l2 = 1 - l0 - l1
            inside = (l0 >= 0) & (l1 >= 0) & (l2 >= 0)
            if not inside.any():
                continue
            zz = l0 * z[i0] + l1 * z[i1] + l2 * z[i2]
            sub = zb[y0:y1 + 1, x0:x1 + 1]
            m = inside & (zz < sub)
            sub[m] = zz[m]
            img[y0:y1 + 1, x0:x1 + 1][m] = colors[k] * shade[k]
    out = Image.fromarray((np.clip(img, 0, 1) ** (1 / 1.6) * 255).astype(np.uint8))
    if marks:
        from PIL import ImageDraw
        d = ImageDraw.Draw(out)
        for p, col in marks:
            zz = -p[2]
            if zz > 0.01:
                x = W / 2 + p[0] / zz * f; y = H / 2 - p[1] / zz * f
                d.ellipse([x - 3, y - 3, x + 3, y + 3], outline=col)
        d.line([W / 2 - 6, H / 2, W / 2 + 6, H / 2], fill=(255, 255, 255)); d.line([W / 2, H / 2 - 6, W / 2, H / 2 + 6], fill=(255, 255, 255))
    return out


def transform_parts(parts, M):
    return [(v @ M[:3, :3].T + M[:3, 3], t, c) for v, t, c in parts]
