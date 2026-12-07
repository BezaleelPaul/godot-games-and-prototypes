#!/usr/bin/env python3
"""Author, validate and preview the trench maps.

    python3 tools/maps/build_maps.py

A map is a hand-designed set of corridor lanes. Each lane is a list of
waypoints (position + junction radius); consecutive waypoints become tapered
capsule segments. Branches attach to a lane's node index. The output is JSON
consumed by TrenchField3D.load_map(), plus a top-down plan render for review.

The point of authoring here rather than in the engine: the layout is designed
(a loop, two side chambers, a real gate hall), deterministic, diffable in git,
and validated before the game ever loads it.
"""
import argparse
import json
import math
import os

# ---------------------------------------------------------------- helpers


def V(x, y, z):
    return (float(x), float(y), float(z))


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def length(v):
    return math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])


def lerp(a, b, t):
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t,
            a[2] + (b[2] - a[2]) * t)


def seg_point_distance(p, a, b):
    ab = sub(b, a)
    l2 = ab[0] ** 2 + ab[1] ** 2 + ab[2] ** 2
    if l2 < 1e-9:
        return length(sub(p, a)), 0.0
    t = max(0.0, min(1.0, sum((p[i] - a[i]) * ab[i] for i in range(3)) / l2))
    q = lerp(a, b, t)
    return length(sub(p, q)), t


def seg_seg_distance(a0, a1, b0, b1):
    """Approximate closest distance between two segments (sampled)."""
    best = 1e9
    for i in range(21):
        t = i / 20.0
        p = lerp(a0, a1, t)
        d, _ = seg_point_distance(p, b0, b1)
        best = min(best, d)
    for i in range(21):
        t = i / 20.0
        p = lerp(b0, b1, t)
        d, _ = seg_point_distance(p, a0, a1)
        best = min(best, d)
    return best


# ---------------------------------------------------------------- maps
# Forward is -Z, depth is -Y. Lanes are authored as waypoint tuples
# (x, y, z, radius). `branch` = (parent lane, parent node index).

MAPS = {
    "sector_01": {
        "name": "THE SUNLIT SHELF",
        "seed": 90210,
        "lanes": [
            {
                "id": "main",
                "points": [
                    V(0, 0, 0), V(1, -2, -24), V(-4, -5, -46),
                    V(-13, -8, -62), V(-25, -11, -78), V(-36, -15, -96),
                    V(-30, -19, -118), V(-12, -22, -132), V(4, -25, -146),
                    V(16, -28, -166), V(22, -32, -188), V(18, -35, -206),
                    V(10, -37, -222),
                ],
                "radii": [9.0, 9.5, 10.5, 8.0, 7.5, 7.0, 8.0, 9.5, 8.0,
                          7.5, 8.5, 9.5, 10.5],
            },
            {
                "id": "loop",
                "branch": ("main", 2),
                "points": [
                    V(14, -8, -58), V(24, -14, -80), V(26, -20, -104),
                    V(12, -23, -124),
                ],
                "radii": [7.0, 7.0, 7.5, 8.0],
                "rejoin": ("main", 7),
            },
            {
                "id": "shard",
                "branch": ("main", 5),
                "points": [
                    V(-52, -14, -104), V(-64, -16, -120), V(-70, -18, -138),
                ],
                "radii": [7.0, 7.5, 9.5],
            },
            {
                "id": "shelf",
                "branch": ("loop", 1),
                "points": [V(40, -16, -86), V(48, -18, -100)],
                "radii": [8.5, 9.0],
            },
        ],
        "markers": {"start": ("main", 0), "exit": ("main", 12),
                    "shard": ("shard", 2)},
        "rooms": [("shard", "shard", 2), ("gate", "main", 12)],
        "enemies": [("main", 3), ("loop", 2), ("main", 8), ("shelf", 1)],
    },
    "sector_04": {
        "name": "THE MIDNIGHT TRENCH",
        "seed": 40211,
        "lanes": [
            {
                "id": "main",
                "points": [
                    V(0, 0, 0), V(-2, -5, -20), V(4, -12, -38),
                    V(2, -20, -54), V(-6, -28, -70), V(-4, -38, -84),
                    V(6, -46, -98), V(18, -54, -110), V(24, -64, -126),
                    V(16, -74, -142), V(4, -84, -154),
                ],
                "radii": [8.0, 7.0, 6.0, 5.8, 5.8, 6.0, 5.8, 6.0, 6.5,
                          7.0, 7.5],
            },
            {
                "id": "shard",
                "branch": ("main", 5),
                "points": [V(-22, -40, -90), V(-32, -42, -104),
                           V(-40, -44, -120)],
                "radii": [5.8, 6.2, 8.0],
            },
            {
                "id": "vent",
                "branch": ("main", 7),
                "points": [V(36, -54, -118), V(46, -56, -130)],
                "radii": [6.0, 7.0],
            },
        ],
        "markers": {"start": ("main", 0), "exit": ("main", 10),
                    "shard": ("shard", 2)},
        "rooms": [("shard", "shard", 2), ("gate", "main", 10)],
        "enemies": [("main", 4), ("main", 7), ("vent", 1), ("main", 9)],
    },
    "sector_09": {
        "name": "THE ABYSSAL CORE",
        "seed": 90617,
        "lanes": [
            {
                "id": "main",
                "points": [
                    V(0, 0, 0), V(0, -6, -26), V(-10, -12, -50),
                    V(-6, -20, -74), V(12, -26, -92), V(8, -34, -116),
                    V(-8, -40, -138), V(-2, -48, -162), V(10, -54, -184),
                    V(0, -58, -206), V(0, -60, -232),
                ],
                "radii": [10.0, 10.0, 11.5, 9.0, 9.5, 10.0, 11.5, 10.0,
                          9.5, 12.0, 15.0],
            },
            {
                "id": "shard",
                "branch": ("main", 6),
                "points": [V(-26, -38, -150), V(-34, -40, -170)],
                "radii": [8.5, 10.0],
            },
            {
                "id": "annex",
                "branch": ("main", 4),
                "points": [V(30, -24, -100), V(42, -26, -112)],
                "radii": [9.0, 9.5],
            },
        ],
        "markers": {"start": ("main", 0), "exit": ("main", 10),
                    "shard": ("shard", 1)},
        "rooms": [("shard", "shard", 1), ("gate", "main", 10)],
        "enemies": [("main", 3), ("annex", 1), ("main", 6), ("main", 9)],
    },
}


# ---------------------------------------------------------------- build


def _perp(direction):
    """A stable sideways axis for a lane direction (in the XZ plane)."""
    up = (0.0, 1.0, 0.0)
    px = direction[1] * up[2] - direction[2] * up[1]
    py = direction[2] * up[0] - direction[0] * up[2]
    pz = direction[0] * up[1] - direction[1] * up[0]
    n = math.sqrt(px * px + py * py + pz * pz)
    if n < 1e-6:
        return (1.0, 0.0, 0.0)
    return (px / n, py / n, pz / n)


def densify(points, radii, seed, step=13.0):
    """Insert curved intermediate points so lanes are not straight chamfers.

    The offset is a sine bulge between each authored waypoint, so the corridor
    sweeps instead of kinking, and the authored waypoints stay exact.
    """
    rnd = __import__("random").Random(seed)
    out_p = [points[0]]
    out_r = [radii[0]]
    src_index = [0]
    for i in range(len(points) - 1):
        a, b = points[i], points[i + 1]
        d = length(sub(b, a))
        n = max(1, int(round(d / step)))
        side = _perp(sub(b, a))
        amp = min(3.2, d * 0.085) * (1.0 if rnd.random() > 0.5 else -1.0)
        for k in range(1, n + 1):
            t = k / float(n)
            p = lerp(a, b, t)
            if k < n:
                bulge = math.sin(math.pi * t) * amp
                p = (p[0] + side[0] * bulge, p[1] + side[1] * bulge * 0.4,
                     p[2] + side[2] * bulge)
            out_p.append(p)
            out_r.append(radii[i] + (radii[i + 1] - radii[i]) * t)
            if k == n:
                src_index.append(len(out_p) - 1)
    return out_p, out_r, src_index


def build_map(spec):
    # Densify first, then wire: branch and marker references are authored
    # against the source waypoints, so they are remapped through src_index.
    dense = {}
    for lane in spec["lanes"]:
        pts, rad, src = densify(lane["points"], lane["radii"],
                                spec["seed"] + len(lane["id"]))
        dense[lane["id"]] = {"p": pts, "r": rad, "src": src}

    nodes = []
    index = {}
    segments = []

    for lane in spec["lanes"]:
        lane_id = lane["id"]
        lane_nodes = []
        if "branch" in lane:
            parent_id, parent_src = lane["branch"]
            parent_index = index[parent_id]
            parent_node = parent_index[dense[parent_id]["src"][parent_src]]
            lane_nodes.append(parent_node)
        for p, r in zip(dense[lane_id]["p"], dense[lane_id]["r"]):
            lane_nodes.append(len(nodes))
            nodes.append({"p": [p[0], p[1], p[2]], "r": float(r)})
        for i in range(len(lane_nodes) - 1):
            a, b = lane_nodes[i], lane_nodes[i + 1]
            junction = i == 0 and "branch" in lane
            segments.append((a, b, nodes[a]["r"], nodes[b]["r"], lane_id,
                             junction))
        index[lane_id] = lane_nodes
        if "rejoin" in lane:
            lane2, node2 = lane["rejoin"]
            target = index[lane2][dense[lane2]["src"][node2]]
            segments.append((lane_nodes[-1], target,
                             nodes[lane_nodes[-1]]["r"], nodes[target]["r"],
                             lane_id, True))

    def node_of(ref):
        lane, i = ref
        return index[lane][dense[lane]["src"][i]]

    markers = {
        "start": node_of(spec["markers"]["start"]),
        "exit": node_of(spec["markers"]["exit"]),
        "shard": node_of(spec["markers"]["shard"]),
    }
    rooms = [{"kind": kind, "node": node_of((lane, i))}
             for kind, lane, i in spec.get("rooms", [])]

    enemies = []
    for lane, i in spec.get("enemies", []):
        n = nodes[node_of((lane, i))]
        enemies.append([n["p"][0], n["p"][1] + 1.2, n["p"][2]])

    return {
        "id": spec.get("id", ""),
        "name": spec["name"],
        "seed": spec["seed"],
        "nodes": nodes,
        "segments": [{"a": a, "b": b, "ra": ra, "rb": rb, "lane": lane,
                      "junction": junction}
                     for a, b, ra, rb, lane, junction in segments],
        "markers": markers,
        "rooms": rooms,
        "enemies": enemies,
    }


def validate(map_id, m):
    problems = []
    warnings = []
    nodes = m["nodes"]
    segs = m["segments"]

    if len(nodes) < 8:
        problems.append("only %d nodes" % len(nodes))
    for i, n in enumerate(nodes):
        if n["r"] < 5.5:
            problems.append("node %d radius %.2f under the hull's turn budget"
                            % (i, n["r"]))
    for s in segs:
        d = length(sub(nodes[s["b"]]["p"], nodes[s["a"]]["p"]))
        if d < 8.0:
            problems.append("segment %d-%d is %.1fm, too short to read"
                            % (s["a"], s["b"], d))
        if d > 34.0:
            problems.append("segment %d-%d is %.1fm, too long for the shell"
                            % (s["a"], s["b"], d))

    # Connectivity over the segment graph.
    seen = {m["markers"]["start"]}
    frontier = [m["markers"]["start"]]
    while frontier:
        cur = frontier.pop()
        for s in segs:
            for x, y in ((s["a"], s["b"]), (s["b"], s["a"])):
                if x == cur and y not in seen:
                    seen.add(y)
                    frontier.append(y)
    for label in ("exit", "shard"):
        if m["markers"][label] not in seen:
            problems.append("%s marker is not reachable from start" % label)
    if len(seen) != len(nodes):
        stray = sorted(set(range(len(nodes))) - seen)
        problems.append("unreachable nodes: %s" % stray)

    # Corridors that nearly touch at a non-junction read as a wall pinch.
    for i in range(len(segs)):
        for j in range(i + 1, len(segs)):
            s, t = segs[i], segs[j]
            if s.get("lane") == t.get("lane"):
                continue
            # Junctions are meant to be tight; that is where lanes meet.
            if s.get("junction") or t.get("junction"):
                continue
            if {s["a"], s["b"]} & {t["a"], t["b"]}:
                continue
            d = seg_seg_distance(nodes[s["a"]]["p"], nodes[s["b"]]["p"],
                                 nodes[t["a"]]["p"], nodes[t["b"]]["p"])
            limit = (s["ra"] + t["ra"]) * 0.5
            if d < limit:
                warnings.append("segments %d-%d and %d-%d run %.1fm apart"
                                % (s["a"], s["b"], t["a"], t["b"], d))

    for room in m["rooms"]:
        if not 0 <= room["node"] < len(nodes):
            problems.append("room %s points at missing node %d"
                            % (room["kind"], room["node"]))
    return problems, warnings


# ---------------------------------------------------------------- preview


def render_plan(m, path):
    from PIL import Image, ImageDraw, ImageFont

    nodes = m["nodes"]
    segs = m["segments"]
    xs = [n["p"][0] for n in nodes]
    zs = [n["p"][2] for n in nodes]
    radii = [n["r"] for n in nodes]
    pad = max(radii) + 8.0
    min_x, max_x = min(xs) - pad, max(xs) + pad
    min_z, max_z = min(zs) - pad, max(zs) + pad
    span_x = max(max_x - min_x, 1.0)
    span_z = max(max_z - min_z, 1.0)

    W = 1400
    scale = (W - 80) / span_x
    H = int(span_z * scale) + 80

    def screen(p):
        return (40 + (p[0] - min_x) * scale, 40 + (p[2] - min_z) * scale)

    img = Image.new("RGB", (W, H), (6, 12, 14))
    d = ImageDraw.Draw(img, "RGBA")

    try:
        font = ImageFont.truetype(
            "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 17)
        small = ImageFont.truetype(
            "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 13)
    except Exception:
        font = ImageFont.load_default()
        small = font

    # Corridor bodies.
    for s in segs:
        a, b = screen(nodes[s["a"]]["p"]), screen(nodes[s["b"]]["p"])
        w = int((s["ra"] + s["rb"]) * 0.5 * scale * 2)
        d.line([a, b], fill=(44, 92, 96, 90), width=max(2, w))
    for n in nodes:
        c = screen(n["p"])
        r = n["r"] * scale
        d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r],
                  fill=(46, 104, 108, 42), outline=(70, 140, 144, 120))

    # Rooms.
    for room in m["rooms"]:
        c = screen(nodes[room["node"]]["p"])
        r = nodes[room["node"]]["r"] * scale * 1.5
        d.ellipse([c[0] - r, c[1] - r, c[0] + r, c[1] + r],
                  outline=(210, 170, 90, 220), width=2)
        d.text((c[0] - 22, c[1] - r - 20), room["kind"].upper(),
               fill=(230, 190, 110), font=small)

    # Enemies.
    for e in m["enemies"]:
        c = screen(e)
        d.line([c[0] - 5, c[1] - 5, c[0] + 5, c[1] + 5], fill=(230, 90, 80), width=2)
        d.line([c[0] - 5, c[1] + 5, c[0] + 5, c[1] - 5], fill=(230, 90, 80), width=2)

    # Markers.
    marks = [("START", m["markers"]["start"], (110, 240, 200)),
             ("SHARD", m["markers"]["shard"], (110, 220, 250)),
             ("EXIT", m["markers"]["exit"], (250, 140, 110))]
    for label, idx, col in marks:
        c = screen(nodes[idx]["p"])
        d.ellipse([c[0] - 7, c[1] - 7, c[0] + 7, c[1] + 7], fill=col)
        d.text((c[0] + 12, c[1] - 8), label, fill=col, font=small)

    title = "%s  //  %s" % (m["id"].upper(), m["name"])
    d.text((40, 12), title, fill=(210, 235, 235), font=font)
    info = "%d nodes  %d segments  %d rooms  %d contacts" % (
        len(nodes), len(segs), len(m["rooms"]), len(m["enemies"]))
    d.text((W - 380, 14), info, fill=(110, 150, 152), font=small)
    d.text((40, H - 28), "PLAN VIEW  ·  +X RIGHT  ·  -Z DOWN THE TRENCH",
           fill=(88, 126, 128), font=small)

    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("plan", path, img.size)


# ---------------------------------------------------------------- main


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="abyssal_frontier/assets/maps")
    ap.add_argument("--preview", default="docs/art/maps")
    a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True)

    failures = 0
    for map_id in sorted(MAPS):
        spec = dict(MAPS[map_id])
        spec["id"] = map_id
        m = build_map(spec)
        problems, warnings = validate(map_id, m)
        path = os.path.join(a.out, map_id + ".json")
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(m, fh, indent=1)
        print("%s: %d nodes, %d segments" % (map_id, len(m["nodes"]),
                                             len(m["segments"])))
        for w in warnings:
            print("  warn:", w)
        for p in problems:
            print("  FAIL:", p)
        if problems:
            failures += 1
        render_plan(m, os.path.join(a.preview, map_id + "_plan.png"))

    if failures:
        raise SystemExit("%d map(s) failed validation" % failures)
    print("maps ok")


if __name__ == "__main__":
    main()
