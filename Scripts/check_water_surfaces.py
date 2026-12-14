#!/usr/bin/env python3
"""Audit the seven bundled waterline fixtures without Apple SDKs or third-party packages.

This checks source geometry against the rule in WaterSurfaceGeometry. It does NOT
exercise RealityKit import, native collisions, preview/confirmation or an iPhone.
"""
import ast
from collections import Counter, defaultdict
import json
import math
from pathlib import Path
import re
import zipfile

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = {
    "calm_low_level_water": [1.0],
    "shallow_lagoon_ripples": [0.5],
    "high_tide_ocean_swell": [3.0],
    "choppy_storm_seas": [3.5],
    "boiling_magical_springs": [2.5, 3.5],
    "swampy_green_bubbling_water": [1.5],
    "turquoise_river": [2.0],
}


def projected_area(t):
    a, b, c = t
    return abs((b[0] - a[0]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[0] - a[0])) / 2


def boundary(triangles, tolerance):
    counts = Counter()
    for triangle in triangles:
        vertices = [(round(p[0] / tolerance), round(p[2] / tolerance)) for p in triangle]
        for i in range(3):
            counts[tuple(sorted((vertices[i], vertices[(i + 1) % 3])))] += 1
    return {edge for edge, count in counts.items() if count == 1}


def select(triangles):
    points = [p for t in triangles for p in t]
    assert points and all(math.isfinite(v) for p in points for v in p)
    low = [min(p[i] for p in points) for i in range(3)]
    high = [max(p[i] for p in points) for i in range(3)]
    span = max(b - a for a, b in zip(low, high))
    tolerance = span * 0.00001
    groups, areas = defaultdict(list), defaultdict(float)
    for t in triangles:
        area = projected_area(t)
        if max(p[1] for p in t) - min(p[1] for p in t) <= tolerance and area > span * span * 1e-12:
            key = round((min(p[1] for p in t) - low[1]) / tolerance)
            groups[key].append(t)
            areas[key] += area
    broad = sorted(k for k in groups if areas[k] >= max(areas.values()) * 0.20)
    assert len(broad) >= 2, "No distinct broad underside and waterline sheets"
    bottom = groups[broad[0]]
    outline = boundary(bottom, tolerance)
    retained, methods = [], []
    for key in broad[1:]:
        sheet = groups[key]
        y = sheet[0][0][1]
        method = "source sheet triangles"
        if areas[key] < areas[broad[0]] * 0.999 and outline and outline <= boundary(sheet, tolerance):
            sheet = [[(p[0], y, p[2]) for p in t] for t in bottom]
            method = "measured sheet height + exact matching outline (decorative cutout filled)"
        retained.extend(sheet)
        methods.append((y, method))
    return retained, methods


def height(triangles, x, z):
    heights = []
    for a, b, c in triangles:
        u, v, delta = (b[0] - a[0], b[2] - a[2]), (c[0] - a[0], c[2] - a[2]), (x - a[0], z - a[2])
        denominator = u[0] * v[1] - u[1] * v[0]
        if denominator == 0:
            continue
        s = (delta[0] * v[1] - delta[1] * v[0]) / denominator
        t = (u[0] * delta[1] - u[1] * delta[0]) / denominator
        if s >= -0.00001 and t >= -0.00001 and s + t <= 1.00001:
            heights.append(a[1] + s * (b[1] - a[1]) + t * (c[1] - a[1]))
    return max(heights) if heights else None


def source_triangles(filename):
    with zipfile.ZipFile(ROOT / "App Ready USDZ" / filename) as archive:
        assert archive.testzip() is None, filename
        scenes = [name for name in archive.namelist() if name.endswith(".usda")]
        assert len(scenes) == 1, "Audit expects the current single-USDA water exports"
        text = archive.read(scenes[0]).decode()
    assert re.search(r'upAxis\s*=\s*"Y"', text) and "xformOp" not in text
    triangles = []
    for block in re.split(r'\bdef Mesh "[^"]+"', text)[1:]:
        points = ast.literal_eval(re.search(r'point3f\[\] points\s*=\s*(\[.*?\])', block, re.S)[1])
        indices = ast.literal_eval(re.search(r'int\[\] faceVertexIndices\s*=\s*(\[.*?\])', block, re.S)[1])
        counts = ast.literal_eval(re.search(r'int\[\] faceVertexCounts\s*=\s*(\[.*?\])', block, re.S)[1])
        assert all(count == 3 for count in counts) and len(indices) == 3 * len(counts)
        triangles.extend([[points[i] for i in indices[offset:offset + 3]] for offset in range(0, len(indices), 3)])
    return triangles


def main():
    entries = json.loads((ROOT / "Little World Builder" / "AssetManifest.json").read_text())
    waters = [e for e in entries if e["category"] == e["placementRole"] == "water"]
    assert {e["id"] for e in waters} == set(EXPECTED)
    for entry in waters:
        selected, methods = select(source_triangles(entry["fileName"]))
        ys = sorted({round(p[1], 4) for t in selected for p in t})
        assert ys == EXPECTED[entry["id"]], (entry["id"], ys)
        assert height(selected, 0, 0) == max(ys)
        assert height(selected, 14, 0) == min(ys)
        assert height(selected, 20, 20) is None
        assert height(selected, 16, 16) is None, "Do not extend the circular footprint to its bounding box"
        print(f'{entry["id"]}: {methods}; {len(selected)} triangles; center/outer/edge checks pass')
    print("Source geometry audit passed for all seven tiles. RealityKit and device verification remain pending.")


if __name__ == "__main__":
    main()
