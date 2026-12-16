#!/usr/bin/env python3
"""Read-only manifest USDZ audit. Requires usd-core; emits JSON to stdout.

python3 Scripts/audit_asset_parts.py > /path/outside/repo/asset-parts.json
No USDZ, thumbnail, manifest or layer is written. USD selectors are NOT RealityKit selectors.
"""
import hashlib
import json
from pathlib import Path
from pxr import Usd, UsdGeom, UsdShade, UsdSkel

ROOT = Path(__file__).resolve().parents[1]


def numbers(value):
    if value is None:
        return None
    try:
        return [float(x) for x in value]
    except TypeError:
        return float(value) if isinstance(value, (float, int)) else str(value)


def connected_components(points, counts, indices):
    parents = list(range(len(points)))
    def find(i):
        while parents[i] != i:
            parents[i] = parents[parents[i]]; i = parents[i]
        return i
    offset = 0
    for count in counts:
        face = indices[offset:offset + count]; offset += count
        for vertex in face[1:]:
            parents[find(vertex)] = find(face[0])
    groups = {}
    for i in range(len(points)):
        groups.setdefault(find(i), []).append(i)
    return [dict(vertices=len(ids), min=[min(float(points[i][k]) for i in ids) for k in range(3)],
                 max=[max(float(points[i][k]) for i in ids) for k in range(3)]) for ids in groups.values()]


def audit(entry):
    path = ROOT / 'App Ready USDZ' / entry['fileName']
    data = path.read_bytes()
    if data.startswith(b'version https://git-lfs.github.com/spec/v1'):
        raise ValueError(f'unresolved LFS pointer: {path}')
    stage = Usd.Stage.Open(str(path))
    if stage is None:
        raise ValueError(f'cannot open {path}')
    result = dict(id=entry['id'], file=str(path.relative_to(ROOT)), sha256=hashlib.sha256(data).hexdigest(),
                  defaultPrim=str(stage.GetDefaultPrim().GetPath()), upAxis=str(UsdGeom.GetStageUpAxis(stage)),
                  metersPerUnit=UsdGeom.GetStageMetersPerUnit(stage), time=[stage.GetStartTimeCode(), stage.GetEndTimeCode()],
                  fps=stage.GetTimeCodesPerSecond(), meshes=[], materials=[], skeletons=[], animations=[], animatedAttributes=[])
    for prim in stage.Traverse():
        for attr in prim.GetAttributes():
            if attr.GetNumTimeSamples():
                result['animatedAttributes'].append(dict(path=str(attr.GetPath()), samples=attr.GetNumTimeSamples()))
        if prim.IsA(UsdGeom.Mesh):
            mesh = UsdGeom.Mesh(prim); points = mesh.GetPointsAttr().Get() or []
            counts = list(mesh.GetFaceVertexCountsAttr().Get() or []); indices = list(mesh.GetFaceVertexIndicesAttr().Get() or [])
            api = UsdShade.MaterialBindingAPI(prim); material, _ = api.ComputeBoundMaterial()
            subsets = []
            for subset in UsdGeom.Subset.GetAllGeomSubsets(mesh):
                mat, _ = UsdShade.MaterialBindingAPI(subset.GetPrim()).ComputeBoundMaterial()
                subsets.append(dict(path=str(subset.GetPath()), family=str(subset.GetFamilyNameAttr().Get()),
                                    elementType=str(subset.GetElementTypeAttr().Get()), indices=list(subset.GetIndicesAttr().Get() or []),
                                    material=str(mat.GetPath()) if mat else None))
            binding = UsdSkel.BindingAPI(prim)
            result['meshes'].append(dict(path=str(prim.GetPath()), vertices=len(points), faces=len(counts),
                material=str(material.GetPath()) if material else None, subsets=subsets,
                materialBindingAPIApplied=prim.HasAPI(UsdShade.MaterialBindingAPI),
                components=connected_components(points, counts, indices),
                skeleton=[str(p) for p in binding.GetSkeletonRel().GetTargets()],
                jointIndices=bool(binding.GetJointIndicesPrimvar()) and binding.GetJointIndicesPrimvar().Get() is not None,
                jointWeights=bool(binding.GetJointWeightsPrimvar()) and binding.GetJointWeightsPrimvar().Get() is not None))
        if prim.IsA(UsdShade.Material):
            shaders=[]
            for child in Usd.PrimRange(prim):
                if child.IsA(UsdShade.Shader):
                    shader = UsdShade.Shader(child)
                    shaders.append(dict(path=str(child.GetPath()), shaderID=shader.GetIdAttr().Get(),
                                        inputs={i.GetBaseName(): numbers(i.Get()) for i in shader.GetInputs()}))
            result['materials'].append(dict(path=str(prim.GetPath()), shaders=shaders))
        if prim.IsA(UsdSkel.Skeleton):
            skel = UsdSkel.Skeleton(prim)
            result['skeletons'].append(dict(path=str(prim.GetPath()), joints=list(skel.GetJointsAttr().Get() or []),
                animation=[str(p) for p in UsdSkel.BindingAPI(prim).GetAnimationSourceRel().GetTargets()]))
        if prim.IsA(UsdSkel.Animation):
            anim=UsdSkel.Animation(prim)
            result['animations'].append(dict(path=str(prim.GetPath()), joints=list(anim.GetJointsAttr().Get() or [])))
    return result


def main():
    entries=json.loads((ROOT/'Little World Builder/AssetManifest.json').read_text())
    results=[]
    for entry in entries:
        try: results.append(audit(entry))
        except Exception as error: results.append(dict(id=entry['id'], error=str(error)))
    print(json.dumps(dict(usdVersion=Usd.GetVersion(), assets=results), indent=2))
    if any('error' in r for r in results):
        raise SystemExit(1)

if __name__ == '__main__':
    main()
