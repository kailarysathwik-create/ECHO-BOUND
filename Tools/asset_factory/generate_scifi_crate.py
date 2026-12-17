"""Procedural low-poly cel-friendly Sci-Fi Crate generator for Blender 5.1+.

Usage:
  blender.exe -b --python S:\\ECHO BOUND\\Tools\\asset_factory\\generate_scifi_crate.py
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


PROJECT_ROOT = Path(__file__).resolve().parents[2]
BLEND_OUT = PROJECT_ROOT / "Models" / "props" / "scifi_crate.blend"
GLB_OUT = PROJECT_ROOT / "EchoBoundGame" / "assets" / "props" / "scifi_crate" / "scifi_crate.glb"

CRATE_WIDTH = 1.20
CRATE_DEPTH = 1.20
CRATE_HEIGHT = 1.00


def make_material(
    name: str,
    base_color: tuple[float, float, float, float],
    metallic: float = 0.0,
    roughness: float = 0.5,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    if bpy.app.version < (5, 0, 0):
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    if "Base Color" in bsdf.inputs:
        bsdf.inputs["Base Color"].default_value = base_color
    if "Metallic" in bsdf.inputs:
        bsdf.inputs["Metallic"].default_value = metallic
    if "Roughness" in bsdf.inputs:
        bsdf.inputs["Roughness"].default_value = roughness
    if emission_color and "Emission Color" in bsdf.inputs:
        bsdf.inputs["Emission Color"].default_value = emission_color
    if emission_strength > 0.0 and "Emission Strength" in bsdf.inputs:
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def add_box(bm: bmesh.types.BMesh, size: Vector, center: Vector, mat_index: int) -> None:
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    scale_m = Matrix.Diagonal((size.x, size.y, size.z, 1.0))
    trans_m = Matrix.Translation(center)
    bmesh.ops.transform(bm, matrix=trans_m @ scale_m, verts=verts)

    vert_set = set(verts)
    for face in bm.faces:
        if all(v in vert_set for v in face.verts):
            face.material_index = mat_index


def build_crate() -> bpy.types.Object:
    bpy.ops.wm.read_factory_settings(use_empty=True)

    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0

    mat_chassis = make_material(
        "M_Crate_Chassis", (0.18, 0.22, 0.30, 1.0), metallic=0.25, roughness=0.45
    )
    mat_trim = make_material(
        "M_Crate_Trim", (0.07, 0.08, 0.12, 1.0), metallic=0.15, roughness=0.65
    )
    mat_emissive = make_material(
        "M_Crate_Emissive",
        (0.05, 0.72, 0.92, 1.0),
        metallic=0.0,
        roughness=0.25,
        emission_color=(0.10, 0.85, 1.00, 1.0),
        emission_strength=2.2,
    )

    bm = bmesh.new()

    # 1. Core armored hull slightly inset inside structural corner frame
    hull_w = CRATE_WIDTH - 0.08
    hull_d = CRATE_DEPTH - 0.08
    hull_h = CRATE_HEIGHT - 0.06
    add_box(bm, Vector((hull_w, hull_d, hull_h)), Vector((0.0, 0.0, hull_h * 0.5 + 0.03)), 0)

    # 2. Structural corner vertical bumpers & top/bottom protective collars (trim material = 1)
    pillar_t = 0.14
    for sx in (-1.0, 1.0):
        for sy in (-1.0, 1.0):
            px = sx * (CRATE_WIDTH * 0.5 - pillar_t * 0.5)
            py = sy * (CRATE_DEPTH * 0.5 - pillar_t * 0.5)
            add_box(
                bm,
                Vector((pillar_t, pillar_t, CRATE_HEIGHT)),
                Vector((px, py, CRATE_HEIGHT * 0.5)),
                1,
            )

    # Bottom skid rails & top lid rim
    rail_h = 0.09
    add_box(bm, Vector((CRATE_WIDTH, 0.24, rail_h)), Vector((0.0, -0.34, rail_h * 0.5)), 1)
    add_box(bm, Vector((CRATE_WIDTH, 0.24, rail_h)), Vector((0.0, 0.34, rail_h * 0.5)), 1)
    add_box(
        bm,
        Vector((CRATE_WIDTH * 0.94, CRATE_DEPTH * 0.94, 0.06)),
        Vector((0.0, 0.0, CRATE_HEIGHT - 0.03)),
        1,
    )

    # 3. Raised armored lid center cap (chassis = 0)
    add_box(
        bm,
        Vector((CRATE_WIDTH * 0.56, CRATE_DEPTH * 0.56, 0.04)),
        Vector((0.0, 0.0, CRATE_HEIGHT - 0.02)),
        0,
    )

    # 4. Crisp diagnostic cyan emissive strips on front/back/sides (emissive = 2)
    strip_w = 0.52
    strip_h = 0.06
    strip_z = CRATE_HEIGHT * 0.68
    for sy in (-1.0, 1.0):
        add_box(
            bm,
            Vector((strip_w, 0.03, strip_h)),
            Vector((0.0, sy * (hull_d * 0.5 + 0.012), strip_z)),
            2,
        )
    for sx in (-1.0, 1.0):
        add_box(
            bm,
            Vector((0.03, strip_w, strip_h)),
            Vector((sx * (hull_w * 0.5 + 0.012), 0.0, strip_z)),
            2,
        )

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    # Subtle outer chamfer on hard edges for stylized low-poly highlight readability
    bmesh.ops.bevel(
        bm,
        geom=list(bm.edges),
        offset=0.012,
        segments=1,
        affect="EDGES",
        clamp_overlap=True,
    )

    # Normalize exact floor rest at Z = 0 and centered X/Y = 0
    coords = [v.co.copy() for v in bm.verts]
    min_v = Vector((min(c.x for c in coords), min(c.y for c in coords), min(c.z for c in coords)))
    max_v = Vector((max(c.x for c in coords), max(c.y for c in coords), max(c.z for c in coords)))
    cx = (min_v.x + max_v.x) * 0.5
    cy = (min_v.y + max_v.y) * 0.5
    bmesh.ops.translate(bm, verts=bm.verts, vec=Vector((-cx, -cy, -min_v.z)))

    mesh = bpy.data.meshes.new("SciFiCrateMesh")
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new("SciFiCrate", mesh)
    scene.collection.objects.link(obj)

    obj.data.materials.append(mat_chassis)
    obj.data.materials.append(mat_trim)
    obj.data.materials.append(mat_emissive)

    # Ensure active selection and flat/crisp shaded low-poly look
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)

    # Smart UV projection so TEXCOORD_0 exists cleanly for shaders
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66.0), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)

    # Add a subtle sun light & camera in .blend so inspecting in Blender GUI looks clean
    light_data = bpy.data.lights.new(name="StudioSun", type="SUN")
    light_data.energy = 2.5
    light_obj = bpy.data.objects.new(name="StudioSun", object_data=light_data)
    light_obj.rotation_euler = (math.radians(50), math.radians(15), math.radians(35))
    scene.collection.objects.link(light_obj)

    cam_data = bpy.data.cameras.new(name="StudioCam")
    cam_obj = bpy.data.objects.new(name="StudioCam", object_data=cam_data)
    cam_obj.location = (2.6, -2.6, 1.9)
    direction = Vector((0.0, 0.0, 0.5)) - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    return obj


def main() -> int:
    BLEND_OUT.parent.mkdir(parents=True, exist_ok=True)
    GLB_OUT.parent.mkdir(parents=True, exist_ok=True)

    crate = build_crate()

    # Save Blender master source (.blend)
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND_OUT))

    # Select only crate mesh for clean GLB asset export (no camera/light clutter)
    bpy.ops.object.select_all(action="DESELECT")
    crate.select_set(True)
    bpy.context.view_layer.objects.active = crate

    bpy.ops.export_scene.gltf(
        filepath=str(GLB_OUT),
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
    )

    print(f"BLENDER_ASSET_OK blend={BLEND_OUT} glb={GLB_OUT}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
