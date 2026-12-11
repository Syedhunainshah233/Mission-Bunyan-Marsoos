"""Builds the game's gun models (original low-poly designs) as GLB files, plus guns.json with the
points the first-person arms and the game need (grip, fore grip, muzzle, sight line, magazine, bolt).

Run:  python3 tools/make_guns.py      (needs: pip install trimesh shapely numpy)

Coordinates: metres, gun points along -Z, up is +Y, right is +X. Profiles are written in centimetres
as (z, y) side views and extruded sideways. Every model is split into nodes named
<part>__<material>; the parts "mag", "bolt" and "round" move in the animations.
"""
import json, math, os
import numpy as np
import trimesh
from shapely.geometry import Polygon

OUT = os.path.join(os.path.dirname(__file__), "..", "models", "guns")
CM = 0.01


class Gun:
    def __init__(self, key):
        self.key = key
        self.parts = {}          # (part, material) -> [meshes]
        self.info = {}

    def _add(self, part, mat, m):
        self.parts.setdefault((part, mat), []).append(m)

    def side(self, pts, x0, x1, mat="metal", part="body"):
        """side-view polygon (z, y in cm) extruded across x (cm)"""
        poly = Polygon([(p[0] * CM, p[1] * CM) for p in pts]).buffer(0)
        m = trimesh.creation.extrude_polygon(poly, (x1 - x0) * CM)
        # polygon plane (u=z, v=y), extrusion w=x  ->  (x=w+x0, y=v, z=u)
        v = m.vertices.copy()
        m.vertices = np.column_stack([v[:, 2] + x0 * CM, v[:, 1], v[:, 0]])
        m.invert()
        m.fix_normals()
        self._add(part, mat, m)

    def sym(self, pts, w, mat="metal", part="body"):
        self.side(pts, -w / 2, w / 2, mat, part)

    def cyl(self, r, z0, z1, y, x=0.0, mat="metal", part="body", sections=16):
        h = abs(z1 - z0) * CM
        m = trimesh.creation.cylinder(radius=r * CM, height=h, sections=sections)
        m.apply_translation([x * CM, y * CM, (z0 + z1) * 0.5 * CM])
        self._add(part, mat, m)

    def box(self, sx, sy, sz, cx, cy, cz, mat="metal", part="body"):
        m = trimesh.creation.box(extents=[sx * CM, sy * CM, sz * CM])
        m.apply_translation([cx * CM, cy * CM, cz * CM])
        self._add(part, mat, m)

    def rail(self, z0, z1, y, w=2.2, mat="metal_dark"):
        self.box(w, 0.5, abs(z1 - z0), 0, y + 0.25, (z0 + z1) / 2, mat)
        n = int(abs(z1 - z0) / 1.0)
        for i in range(n):
            self.box(w * 1.15, 0.45, 0.45, 0, y + 0.7, min(z0, z1) + 0.5 + i * 1.0, mat)

    def save(self, **info):
        os.makedirs(OUT, exist_ok=True)
        sc = trimesh.Scene()
        for (part, mat), ms in self.parts.items():
            m = trimesh.util.concatenate(ms)
            m.visual = trimesh.visual.ColorVisuals(m, face_colors=[200, 200, 200, 255])
            name = f"{part}__{mat}"
            sc.add_geometry(m, node_name=name, geom_name=name)
        sc.export(os.path.join(OUT, self.key + ".glb"))
        for k, v in info.items():
            if isinstance(v, (tuple, list)) and len(v) == 3 and all(isinstance(a, (int, float)) for a in v):
                info[k] = [round(a * CM, 4) for a in v]
        self.info.update(info)
        return self.info


def curved_mag(g, z_front, z_back, y_top, length, curve, mat="metal_dark", w=2.4):
    """banana magazine: list of quads bending forward"""
    pts_f, pts_b = [], []
    n = 6
    for i in range(n + 1):
        t = i / n
        y = y_top - length * t
        dz = -curve * t * t
        pts_f.append((z_front + dz, y))
        pts_b.append((z_back + dz * 1.15, y))
    g.sym(pts_f + pts_b[::-1], w, mat, "mag")


def guns():
    out = {}

    # ------------------------------------------------------------ P-9 pistol (polymer frame, steel slide)
    g = Gun("p9")
    g.sym([(-14, 4.2), (5, 4.2), (5.4, 7.4), (-13.3, 7.4), (-14, 6.8)], 2.6, "metal_dark", "bolt")
    g.box(1.6, 0.8, 0.8, 0, 7.8, 4.2, "metal_dark", "bolt"); g.box(0.6, 0.8, 0.6, 0, 7.8, -12.6, "metal_dark", "bolt")
    for i in range(6):
        g.box(2.75, 2.2, 0.25, 0, 5.8, 1.0 + i * 0.6, "metal", "bolt")
    g.box(2.7, 1.2, 4.0, 0, 6.4, -4.5, "metal", "bolt")  # ejection port shine
    g.sym([(-13, 2.2), (-13, 4.2), (5, 4.2), (5.2, 1.5), (4.6, -8.8), (1.0, -9.6), (-2.6, -9.2), (-2.2, 0.8), (-5, 2.2)], 2.8, "polymer")
    g.sym([(-6, 2.2), (-6.3, 0), (-5, -1.3), (-2.1, -1.3), (-2.1, -0.5), (-4.6, -0.5), (-5.4, 0.4), (-5.2, 2.2)], 1.0, "polymer")
    g.box(0.5, 1.6, 0.5, 0, 0.6, -3.4, "metal")
    g.sym([(-2.0, 1.2), (-1.1, -9.4), (3.7, -9.4), (3.1, 1.2)], 2.3, "metal_dark", "mag")
    g.sym([(-1.6, -9.4), (-1.5, -10.4), (4.1, -10.4), (4.0, -9.4)], 2.6, "polymer", "mag")
    g.cyl(0.55, -14.3, -13.8, 6.0, mat="black")
    out["P9"] = g.save(grip=(0, -3.5, 1.0), fore=(0, -5.0, 1.0), muzzle=(0, 6.0, -14.4), sight=(0, 8.3, 4.0),
                       mag_dir=(0.1, -1, 0.15), bolt_dir=(0, 0, 1), bolt_travel=0.035, eject=(1.4, 6.6, -3.0), kind="pistol")

    # ------------------------------------------------------------ Sher .50 heavy pistol (all steel)
    g = Gun("sher50")
    g.sym([(-19, 4.5), (6, 4.5), (6.4, 9.0), (-18.5, 9.0), (-19, 8.2)], 3.0, "metal", "bolt")
    g.sym([(-19, 7.2), (-19, 9.6), (-17.5, 9.6), (-17.5, 9.0)], 1.0, "metal", "bolt")
    g.box(2.0, 0.9, 1.0, 0, 9.4, 5.0, "metal", "bolt")
    for i in range(7):
        g.box(3.15, 2.8, 0.3, 0, 6.8, 1.5 + i * 0.65, "metal_dark", "bolt")
    g.box(3.1, 1.4, 5.0, 0, 7.6, -5.5, "metal_dark", "bolt")
    g.sym([(-17.5, 2.0), (-17.5, 4.5), (6, 4.5), (6.4, 1.0), (5.6, -10.0), (1.4, -11.0), (-2.8, -10.6), (-2.4, 0.6), (-6, 2.0)], 3.0, "metal_dark")
    g.sym([(-7, 2.0), (-7.3, -0.2), (-6, -1.6), (-2.3, -1.6), (-2.3, -0.8), (-5.5, -0.8), (-6.3, 0.2), (-6.1, 2.0)], 1.1, "metal_dark")
    g.side([(-2.4, 0.2), (-2.0, -9.8), (5.0, -9.8), (5.5, 0.2)], 1.5, 1.8, "wood"); g.side([(-2.4, 0.2), (-2.0, -9.8), (5.0, -9.8), (5.5, 0.2)], -1.8, -1.5, "wood")
    g.box(0.6, 1.8, 0.6, 0, 0.4, -3.8, "metal")
    g.sym([(-1.9, 0.8), (-1.3, -10.6), (4.4, -10.6), (4.0, 0.8)], 2.4, "metal", "mag")
    g.sym([(-1.6, -10.6), (-1.5, -11.6), (4.9, -11.6), (4.8, -10.6)], 2.9, "metal_dark", "mag")
    g.cyl(0.8, -19.2, -18.8, 6.6, mat="black")
    out["SHER50"] = g.save(grip=(0, -4.5, 1.6), fore=(0, -6.0, 1.6), muzzle=(0, 6.6, -19.4), sight=(0, 9.9, 5.0),
                           mag_dir=(0.1, -1, 0.15), bolt_dir=(0, 0, 1), bolt_travel=0.04, eject=(1.6, 7.4, -4.0), kind="pistol")

    # ------------------------------------------------------------ Shaheen SMG (stamped steel, tube receiver)
    def smg(key, suppressed):
        g = Gun(key)
        g.cyl(2.2, -26, 14, 4.0, mat="metal_dark", sections=20)                  # receiver tube
        g.sym([(-24, 1.5), (-24, 2.5), (-6, 2.5), (-6, 1.2)], 3.4, "polymer")      # lower handguard
        g.sym([(-25, 1.8), (-25, 5.2), (-7, 5.2), (-7, 1.8)], 4.8, "polymer")
        for i in range(6):
            g.box(4.9, 0.4, 1.2, 0, 1.6, -23 + i * 3.0, "metal_dark")
        g.sym([(-6, 2.2), (6, 2.2), (6, 1.0), (4.5, -9.0), (1.2, -9.8), (-2.2, -9.2), (-1.8, 0.5), (-4, 1.2)], 2.9, "polymer")
        g.sym([(-6.5, 1.2), (-6.7, -1.2), (-5.2, -2.4), (-2.2, -2.4), (-2.2, -1.6), (-4.8, -1.6), (-5.6, -0.6), (-5.6, 1.2)], 1.0, "polymer")
        g.box(0.5, 1.6, 0.5, 0, 0.2, -3.6, "metal")
        if suppressed:
            g.cyl(2.6, -62, -24, 4.0, mat="metal_dark", sections=24)
            g.cyl(2.75, -62.5, -61.0, 4.0, mat="metal", sections=24)
            mz = -63.0
        else:
            g.cyl(0.8, -36, -25, 4.0, mat="metal_dark")
            g.cyl(1.1, -36.5, -33, 4.0, mat="metal_dark")
            mz = -37.0
        g.box(0.8, 2.6, 1.0, 0, 7.2, -21 if not suppressed else -20, "metal_dark")       # front sight
        g.cyl(1.5, -21.8, -20.2, 8.4, mat="metal_dark") if False else None
        g.box(2.6, 1.6, 1.4, 0, 6.9, 10.5, "metal_dark")                            # rear drum sight
        g.cyl(1.0, 11, 22, 3.6, x=1.6, mat="metal_dark"); g.cyl(1.0, 11, 22, 3.6, x=-1.6, mat="metal_dark")   # stock rails
        g.sym([(21, 6.0), (24, 6.0), (24, -5.0), (21, -5.0)], 4.4, "polymer")       # butt pad
        curved_mag(g, -12.5, -9.0, 2.0, 21, 4.0, "metal_dark", 2.2)
        g.sym([(-19, 6.0), (-19, 8.2), (-17.8, 8.2), (-17.8, 6.0)], 0.8, "metal", "bolt")   # cocking lever on the tube
        g.side([(-19.5, 4.6), (-16.5, 4.6), (-16.5, 3.8), (-19.5, 3.8)], -4.6, -2.0, "metal", "bolt")
        return g.save(grip=(0, -4.0, 1.4), fore=(0, 0.8, -17.0), muzzle=(0, 4.0, mz), sight=(0, 7.8, 10.5),
                      mag_dir=(0, -1, -0.15), bolt_dir=(0, 0, 1), bolt_travel=0.06, bolt_hand=(-3.2, 4.2, -18.0),
                      eject=(2.2, 5.0, -4.0), kind="smg")
    out["SHAHEEN"] = smg("shaheen", False)
    out["KHAMOSH"] = smg("khamosh", True)

    # ------------------------------------------------------------ Jawan AR (rifle with wood furniture)
    g = Gun("jawan")
    g.sym([(-14, 1.0), (-14, 6.0), (14, 6.0), (16, 4.6), (16, 0.6), (-2, 0.6), (-4, 1.0)], 3.6, "metal_dark")   # receiver
    g.sym([(-14, 6.0), (-13, 7.2), (12, 7.2), (14, 6.0)], 3.4, "metal")                                          # top cover
    g.sym([(-40, 1.6), (-40, 5.6), (-14, 5.6), (-14, 1.0), (-38, 1.0)], 4.2, "wood")                            # lower handguard
    g.cyl(1.3, -40, -15, 8.0, mat="wood")                                                                         # upper handguard
    g.cyl(0.9, -60, -38, 4.0, mat="metal_dark")                                                                   # barrel
    g.cyl(0.7, -58, -40, 8.0, mat="metal_dark")                                                                   # gas tube
    g.sym([(-58, 4.0), (-58, 10.0), (-56.8, 10.0), (-56.4, 4.0)], 1.4, "metal_dark")                             # front sight post
    g.sym([(-58.8, 9.2), (-58.8, 11.2), (-56.0, 11.2), (-56.0, 9.2)], 2.2, "metal_dark")
    g.cyl(1.25, -66, -60, 4.0, mat="metal_dark", sections=12)                                                    # muzzle brake
    g.sym([(-8, 7.2), (-1, 7.2), (-1, 8.6), (-8, 8.0)], 1.8, "metal_dark")                                       # rear sight
    g.sym([(-1.5, 1.0), (4.5, 1.0), (6.0, -9.0), (2.6, -10.0), (-0.6, -9.0)], 2.8, "polymer")                   # pistol grip
    g.sym([(-6.5, 0.8), (-6.8, -1.6), (-5.4, -2.8), (-1.6, -2.8), (-1.6, -2.0), (-5.0, -2.0), (-5.8, -1.0), (-5.8, 0.8)], 1.0, "metal_dark")
    g.box(0.5, 1.8, 0.5, 0, -0.2, -3.6, "metal")
    g.sym([(14, 5.6), (16, 6.2), (40, 3.2), (40, -8.0), (36, -8.2), (16, -1.0), (14, 0.6)], 3.8, "wood")       # stock
    g.sym([(39.6, 3.6), (41, 3.6), (41, -8.6), (39.6, -8.6)], 4.0, "metal_dark")
    curved_mag(g, -13.0, -6.5, 1.5, 24, 6.5, "metal_dark", 2.6)
    g.side([(-1, 3.4), (4, 3.4), (4, 2.6), (-1, 2.6)], 1.8, 3.8, "metal", "bolt")                               # charging handle
    g.cyl(0.6, -1.0, 1.0, 3.0, x=4.3, mat="metal", part="bolt")
    out["JAWAN"] = g.save(grip=(0, -4.0, 2.2), fore=(0, 1.4, -27.0), muzzle=(0, 4.0, -66.5), sight=(0, 8.9, -4.0),
                          mag_dir=(0, -1, -0.25), bolt_dir=(0, 0, 1), bolt_travel=0.08, bolt_hand=(4.6, 3.0, 0.5),
                          eject=(2.6, 4.6, -2.0), kind="rifle")

    # ------------------------------------------------------------ Fateh BR battle rifle (olive polymer)
    g = Gun("fateh")
    g.sym([(-16, 0.8), (-16, 6.6), (18, 6.6), (18, 0.8)], 3.8, "metal_dark")
    g.cyl(1.8, -50, -16, 7.4, mat="metal_dark")                                                                   # cocking tube
    g.sym([(-44, 0.0), (-44, 6.0), (-16, 6.0), (-16, 0.0)], 5.0, "olive")                                        # wide handguard
    for i in range(7):
        g.box(5.1, 2.0, 1.0, 0, 3.0, -42 + i * 3.8, "metal_dark")
    g.cyl(1.0, -72, -44, 4.0, mat="metal_dark")
    g.cyl(1.5, -78, -71, 4.0, mat="metal_dark", sections=10)                                                     # flash hider
    g.sym([(-52, 7.4), (-52, 11.4), (-49.6, 11.4), (-49.6, 7.4)], 1.6, "metal_dark")
    g.sym([(10, 6.6), (16, 6.6), (16, 9.6), (13, 9.6)], 2.4, "metal_dark")                                       # drum sight
    g.sym([(-1, 0.8), (5, 0.8), (6.4, -9.6), (2.8, -10.4), (-0.4, -9.4)], 3.0, "olive")
    g.sym([(-7.5, 0.6), (-7.8, -1.8), (-6.2, -3.0), (-1.4, -3.0), (-1.4, -2.2), (-5.8, -2.2), (-6.6, -1.2), (-6.6, 0.6)], 1.1, "olive")
    g.box(0.5, 1.8, 0.5, 0, -0.4, -4.4, "metal")
    g.sym([(18, 6.4), (44, 6.0), (44, -8.0), (40, -8.4), (22, -2.0), (18, 0.8)], 4.2, "olive")
    g.sym([(43.6, 6.4), (45, 6.4), (45, -8.8), (43.6, -8.8)], 4.4, "polymer")
    g.sym([(-13.5, 1.0), (-7.0, 1.0), (-6.4, -21), (-12.6, -21)], 3.0, "metal_dark", "mag")                      # straight mag
    g.sym([(-13.0, -21), (-6.0, -21), (-6.0, -22.2), (-13.0, -22.2)], 3.4, "metal_dark", "mag")
    g.side([(-36, 8.4), (-33.6, 8.4), (-33.6, 7.4), (-36, 7.4)], -5.6, -1.8, "metal", "bolt")                   # cocking handle (left)
    out["FATEH"] = g.save(grip=(0, -4.4, 2.6), fore=(0, 0.4, -30.0), muzzle=(0, 4.0, -78.5), sight=(0, 9.8, 13.0),
                          mag_dir=(0, -1, 0.02), bolt_dir=(0, 0, 1), bolt_travel=0.07, bolt_hand=(-5.0, 7.9, -34.8),
                          eject=(2.6, 5.0, -4.0), kind="rifle")

    # ------------------------------------------------------------ Toofan LMG (belt box, bipod, carry handle)
    g = Gun("toofan")
    g.sym([(-20, 0.0), (-20, 7.0), (20, 7.0), (20, 0.0)], 5.0, "metal_dark")
    g.sym([(-18, 7.0), (-17, 9.4), (8, 9.4), (10, 7.0)], 4.6, "metal")                                             # feed cover
    g.sym([(-46, 0.6), (-46, 6.2), (-20, 6.2), (-20, 0.6)], 4.6, "polymer")
    g.cyl(1.4, -86, -46, 3.6, mat="metal_dark")
    g.cyl(1.7, -92, -85, 3.6, mat="metal_dark", sections=10)
    g.sym([(-30, 9.4), (-28, 14), (-14, 14), (-12, 9.4), (-14, 9.4), (-15.5, 12.4), (-26.5, 12.4), (-28, 9.4)], 1.4, "metal_dark")   # carry handle
    g.sym([(-84, 5.2), (-84, 9.6), (-82.6, 9.6), (-82.6, 5.2)], 1.4, "metal_dark")
    g.sym([(-80, 0.0), (-78, 2.0), (-50, -1.0), (-50, -2.2), (-78, -0.6)], 1.2, "metal_dark")                    # folded bipod
    g.sym([(-1, 0.0), (5, 0.0), (6.4, -10.0), (2.8, -10.8), (-0.4, -9.8)], 3.0, "polymer")
    g.sym([(-7.5, 0.0), (-7.8, -2.4), (-6.2, -3.6), (-1.4, -3.6), (-1.4, -2.8), (-5.8, -2.8), (-6.6, -1.8), (-6.6, 0.0)], 1.1, "polymer")
    g.box(0.5, 1.8, 0.5, 0, -1.0, -4.4, "metal")
    g.sym([(20, 6.6), (44, 5.0), (44, -9.0), (40, -9.4), (24, -2.0), (20, 0.0)], 4.6, "polymer")
    g.box(9.0, 11.0, 11.0, -4.8, -4.6, -10.0, "olive", "mag")                                                    # belt box on the left
    g.box(8.6, 0.6, 10.6, -4.8, 1.2, -10.0, "metal_dark", "mag")
    g.side([(-6, 4.4), (-1.5, 4.4), (-1.5, 3.4), (-6, 3.4)], 2.5, 5.0, "metal", "bolt")
    out["TOOFAN"] = g.save(grip=(0, -4.6, 2.6), fore=(0, 0.2, -34.0), muzzle=(0, 3.6, -92.5), sight=(0, 10.8, 8.0),
                           mag_dir=(-0.3, -1, 0), bolt_dir=(0, 0, 1), bolt_travel=0.07, bolt_hand=(5.2, 3.9, -3.5),
                           eject=(2.6, 4.0, -6.0), kind="lmg")

    # ------------------------------------------------------------ Ghazi 12G pump shotgun
    g = Gun("ghazi")
    g.sym([(-14, 1.0), (-14, 6.4), (8, 6.4), (10, 4.4), (10, 1.0)], 3.4, "metal_dark")
    g.cyl(1.25, -70, -14, 5.0, mat="metal_dark")                                                                  # barrel
    g.cyl(1.1, -62, -14, 2.2, mat="metal_dark")                                                                   # tube magazine
    g.cyl(1.25, -62.5, -61.8, 2.2, mat="metal")
    g.sym([(-46, -0.6), (-46, 4.0), (-24, 4.0), (-24, -0.6)], 4.6, "wood", "bolt")                              # pump forend
    for i in range(6):
        g.box(4.7, 0.5, 0.6, 0, -0.6, -44 + i * 3.4, "wood", "bolt")
    g.sym([(-69, 6.2), (-69, 7.2), (-67.8, 7.2), (-67.8, 6.2)], 0.8, "metal")                                    # bead sight
    g.sym([(-6, 0.4), (-6.4, -1.6), (-5.0, -2.6), (-1.6, -2.6), (-1.6, -1.8), (-4.6, -1.8), (-5.4, -0.8), (-5.4, 0.4)], 1.0, "metal_dark")
    g.box(0.5, 1.6, 0.5, 0, -0.4, -3.6, "metal")
    g.sym([(8, 6.2), (40, 3.8), (40, -8.6), (36, -8.8), (8, -1.0), (2, -2.4), (0, -9.2), (-3.2, -9.0), (-1.4, 1.0), (10, 1.0)], 3.8, "wood")   # stock + grip
    g.sym([(39.6, 4.2), (41.4, 4.2), (41.4, -9.2), (39.6, -9.2)], 4.0, "polymer")
    g.cyl(1.0, -2.0, 1.0, 3.6, x=1.75, mat="brass", part="round")                                               # shell going in
    out["GHAZI"] = g.save(grip=(0, -4.2, 0.0), fore=(0, -0.6, -35.0), muzzle=(0, 5.0, -70.5), sight=(0, 7.0, 6.0),
                          mag_dir=(0, -1, 0), bolt_dir=(0, 0, 1), bolt_travel=0.09, eject=(2.2, 4.4, -4.0), kind="shotgun")

    # ------------------------------------------------------------ Nishana SR bolt-action sniper (green stock, scope)
    g = Gun("nishana")
    g.sym([(-14, 1.6), (-14, 6.0), (14, 6.0), (14, 1.6)], 3.2, "metal_dark")
    g.cyl(1.0, -84, -14, 4.6, mat="metal_dark")
    g.cyl(1.3, -88, -83, 4.6, mat="metal_dark", sections=10)
    g.sym([(-50, 1.0), (-50, 5.2), (-14, 5.4), (-14, 1.6), (-4, -0.2), (-1.5, 0.0), (0.5, -9.6), (3.8, -9.8), (5.2, -1.0), (16, 0.0),
           (44, -3.0), (44, -10.0), (40, -10.2), (24, -6.0), (14, -2.0), (6.0, -0.8), (5.6, 1.6), (14, 1.6), (14, 4.0), (20, 4.4), (24, 6.0), (44, 6.0), (44, -10.0)],
          4.0, "olive") if False else None
    g.sym([(-50, 0.6), (-50, 4.8), (-14, 5.0), (-14, 1.2), (-48, 0.4)], 4.2, "olive")                            # fore stock
    g.sym([(-14, 1.6), (14, 1.6), (16, 0.6), (-14, -0.2)], 4.0, "olive")
    g.sym([(-1, 0.6), (5, 0.6), (6.6, -9.4), (3.0, -10.2), (-0.2, -9.2)], 3.2, "olive")                         # grip
    g.sym([(14, 6.0), (20, 6.4), (44, 4.6), (44, -9.0), (40, -9.4), (24, -4.0), (16, 0.6), (14, 1.6)], 4.0, "olive")
    g.sym([(43.6, 5.0), (45.2, 5.0), (45.2, -9.6), (43.6, -9.6)], 4.2, "polymer")
    g.sym([(20, 6.4), (32, 5.8), (32, 8.4), (22, 8.4)], 3.2, "olive")                                           # cheek rest
    g.sym([(-6.5, 0.6), (-6.8, -1.6), (-5.4, -2.8), (-1.4, -2.8), (-1.4, -2.0), (-5.0, -2.0), (-5.8, -1.0), (-5.8, 0.6)], 1.0, "metal_dark")
    g.box(0.5, 1.6, 0.5, 0, -0.2, -3.6, "metal")
    # scope
    g.cyl(1.6, -22, 12, 11.0, mat="metal_dark", sections=20)
    g.cyl(2.6, -30, -21, 11.0, mat="metal_dark", sections=20)
    g.cyl(2.2, 11, 19, 11.0, mat="metal_dark", sections=20)
    g.cyl(2.65, -30.4, -29.8, 11.0, mat="glass", sections=20)
    g.cyl(1.6, -6, -3, 13.8, mat="metal_dark"); g.box(1.4, 3.0, 1.4, 2.2, 11.0, -4.5, "metal_dark")
    for zz in (-16, 6):
        g.box(2.0, 4.4, 2.0, 0, 8.0, zz, "metal_dark")
    g.sym([(-8, -0.2), (-1.4, -0.2), (-1.4, -6.0), (-8, -6.0)], 2.8, "polymer", "mag")
    # bolt handle on the right
    g.cyl(0.6, 5, 7, 5.0, x=2.0, mat="metal", part="bolt")
    g.side([(5.4, 5.4), (6.6, 5.4), (6.6, 4.6), (5.4, 4.6)], 1.6, 6.0, "metal", "bolt")
    g.cyl(1.0, 5.2, 6.8, 5.0, x=6.6, mat="metal", part="bolt", sections=12)
    out["NISHANA"] = g.save(grip=(0, -4.4, 2.8), fore=(0, 0.6, -32.0), muzzle=(0, 4.6, -88.5), sight=(0, 11.0, 19.0),
                            mag_dir=(0, -1, 0), bolt_dir=(0, 0, 1), bolt_travel=0.07, bolt_hand=(6.6, 5.0, 6.0),
                            eject=(2.2, 6.0, -4.0), kind="sniper")

    # ------------------------------------------------------------ Garaj RL rocket launcher
    g = Gun("garaj")
    g.cyl(4.2, -40, 50, 7.0, mat="olive", sections=20)
    g.cyl(4.6, 44, 52, 7.0, mat="metal_dark", sections=20)
    g.cyl(4.6, -42, -36, 7.0, mat="metal_dark", sections=20)
    g.sym([(-1, 3.0), (5, 3.0), (6.4, -8.4), (2.8, -9.2), (-0.4, -8.2)], 3.0, "polymer")
    g.sym([(-24, 3.0), (-19, 3.0), (-18.2, -8.0), (-22.4, -8.4)], 3.0, "polymer")
    g.sym([(-6, 3.0), (-6.4, 0.6), (-5.0, -0.6), (-1.6, -0.6), (-1.6, 0.2), (-4.6, 0.2), (-5.4, 1.2), (-5.4, 3.0)], 1.0, "polymer")
    g.box(2.0, 6.0, 1.0, -5.0, 10.0, -6.0, "metal_dark"); g.box(2.4, 1.6, 6.0, -5.0, 13.0, -6.0, "glass")    # sight
    # warhead
    g.cyl(3.6, -54, -40, 7.0, mat="olive_light", part="round", sections=16)
    g.cyl(2.4, -62, -54, 7.0, mat="olive_light", part="round", sections=16)
    g.cyl(0.8, -66, -62, 7.0, mat="metal", part="round", sections=10)
    out["GARAJ"] = g.save(grip=(0, -3.6, 2.0), fore=(0, -3.4, -21.0), muzzle=(0, 7.0, -66.0), sight=(-5.0, 13.4, -3.0),
                          mag_dir=(0, -1, 0), bolt_dir=(0, 0, 1), bolt_travel=0.0, eject=(0, 7.0, 52.0), kind="launcher")
    return out


if __name__ == "__main__":
    info = guns()
    with open(os.path.join(OUT, "guns.json"), "w") as f:
        json.dump(info, f, indent=1)
    print("built", ", ".join(info))
