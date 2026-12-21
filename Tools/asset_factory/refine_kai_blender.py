"""Refines KAI.fbx without Voxel melting: preserves crisp anime silhouette, clean 20k mesh, symmetric rig, and clean 2K texture."""

import math
import os
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector

SRC_FBX = r"S:\ECHO BOUND\EchoBoundGame\assets\models\KAI.fbx"
OUT_BLEND = r"S:\ECHO BOUND\Models\characters\kai_refined.blend"
OUT_GLB = r"S:\ECHO BOUND\EchoBoundGame\entities\player\kai_refined.glb"
OUT_ALBEDO = r"S:\ECHO BOUND\EchoBoundGame\entities\player\kai_albedo.png"
PREVIEW_DIR = (
    r"C:\Users\GOPI GUNDLAPLLI\.gemini\antigravity\brain"
    r"\2bdd3b49-6e40-4f90-ab6c-d04d077d61ca\scratch"
)

TARGET_HEIGHT = 1.78
VOXEL_SIZE = 0.0028  # 2.8mm watertight remesh: welds 143k internal soup while keeping spiky hair & fingers crisp
TARGET_TRIS = 15000  # Clean hero polygon budget matching concept sheet silhouette
TEX_SIZE = 2048

POS_MIN = (-1.0, -0.6, -0.1)
POS_SPAN = (2.0, 1.2, 2.0)

# Clean KAI-normal.png anime color palette (sRGB — matched strictly to Kai Vance reference sheet)
SRGB_HAIR = np.array([0.095, 0.105, 0.145], dtype=np.float32)      # Deep charcoal spiky anime hair
SRGB_SKIN = np.array([0.915, 0.720, 0.585], dtype=np.float32)      # Warm stylized anime skin
SRGB_JACKET = np.array([0.145, 0.158, 0.195], dtype=np.float32)    # Matte dark charcoal courier hoodie
SRGB_TEE = np.array([0.235, 0.258, 0.312], dtype=np.float32)       # Inner charcoal tee
SRGB_AMBER = np.array([0.945, 0.575, 0.090], dtype=np.float32)     # Helios courier vibrant amber stripe
SRGB_BADGE = np.array([0.960, 0.970, 0.990], dtype=np.float32)     # Crisp white HCC triangle & markings
SRGB_PANTS = np.array([0.128, 0.140, 0.175], dtype=np.float32)     # Deep charcoal tactical cargo pants
SRGB_CARGO = np.array([0.185, 0.205, 0.250], dtype=np.float32)     # Pockets, utility belt & collar trim
SRGB_BAG = np.array([0.105, 0.115, 0.140], dtype=np.float32)       # Matte black HCC messenger satchel
SRGB_GLOVES = np.array([0.110, 0.120, 0.150], dtype=np.float32)    # Fingerless tactical gloves & cuffs
SRGB_SHOE_UP = np.array([0.130, 0.142, 0.178], dtype=np.float32)   # Sneaker upper
SRGB_SHOE_SOLE = np.array([0.910, 0.900, 0.860], dtype=np.float32) # Off-white sneaker outsole


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _keep_largest_component(mesh_obj: bpy.types.Object) -> tuple[int, int]:
    bm = bmesh.new()
    bm.from_mesh(mesh_obj.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.00015)
    bm.verts.ensure_lookup_table()

    visited = set()
    components = []
    for v in bm.verts:
        if v.index in visited:
            continue
        stack = [v]
        comp = []
        visited.add(v.index)
        while stack:
            cur = stack.pop()
            comp.append(cur)
            for e in cur.link_edges:
                other = e.other_vert(cur)
                if other.index not in visited:
                    visited.add(other.index)
                    stack.append(other)
        components.append(comp)

    components.sort(key=len, reverse=True)
    to_del = [v for comp in components[1:] for v in comp]
    if to_del:
        bmesh.ops.delete(bm, geom=to_del, context="VERTS")
    bm.to_mesh(mesh_obj.data)
    bm.free()
    mesh_obj.data.update()
    return len(components), len(to_del)


def _strip_raw_transform_and_islands() -> tuple[bpy.types.Object, bpy.types.Object, float, float, float]:
    bpy.ops.import_scene.fbx(filepath=SRC_FBX)
    raw_arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    raw_mesh = next(o for o in bpy.data.objects if o.type == "MESH")

    if raw_arm.animation_data:
        raw_arm.animation_data.action = None
    for pb in raw_arm.pose.bones:
        pb.matrix_basis.identity()
    bpy.context.view_layer.update()

    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)

    bpy.context.view_layer.objects.active = raw_mesh
    raw_mesh.select_set(True)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    for mod in list(raw_mesh.modifiers):
        if mod.type == "ARMATURE":
            raw_mesh.modifiers.remove(mod)

    n_comp, n_del = _keep_largest_component(raw_mesh)
    print(f"ISLANDS: total={n_comp}, removed_stray_verts={n_del}", flush=True)

    ws = [v.co for v in raw_mesh.data.vertices]
    min_z = min(v.z for v in ws)
    max_z = max(v.z for v in ws)
    raw_h = max_z - min_z
    scale_factor = TARGET_HEIGHT / raw_h if raw_h > 0.001 else 1.0

    hips_bone = raw_arm.data.bones.get("mixamorig:Hips")
    center_x = (raw_arm.matrix_world @ hips_bone.head_local).x if hips_bone else 0.0

    for v in raw_mesh.data.vertices:
        v.co = Vector((
            (v.co.x - center_x) * scale_factor,
            v.co.y * scale_factor,
            (v.co.z - min_z) * scale_factor,
        ))
    raw_mesh.data.update()
    print(f"NORMALIZED raw_h={raw_h:.4f} -> scale={scale_factor:.4f}, center_x={center_x:.5f}", flush=True)
    return raw_arm, raw_mesh, scale_factor, center_x, min_z


def _build_clean_armature(
    raw_arm: bpy.types.Object, scale_factor: float, center_x: float, min_z: float
) -> bpy.types.Object:
    raw_joints: dict[str, tuple[Vector, Vector]] = {}
    mw = raw_arm.matrix_world
    for b in raw_arm.data.bones:
        clean_name = b.name.replace("mixamorig:", "")
        h = mw @ b.head_local
        t = mw @ b.tail_local
        nh = Vector(((h.x - center_x) * scale_factor, h.y * scale_factor, (h.z - min_z) * scale_factor))
        nt = Vector(((t.x - center_x) * scale_factor, t.y * scale_factor, (t.z - min_z) * scale_factor))
        raw_joints[clean_name] = (nh, nt)

    sym_joints: dict[str, tuple[Vector, Vector]] = {}
    for name, (h, t) in raw_joints.items():
        if name.startswith("Left"):
            r_name = "Right" + name[4:]
            if r_name in raw_joints:
                rh, rt = raw_joints[r_name]
                sym_hx = (abs(h.x) + abs(rh.x)) * 0.5
                sym_hy = (h.y + rh.y) * 0.5
                sym_hz = (h.z + rh.z) * 0.5
                sym_tx = (abs(t.x) + abs(rt.x)) * 0.5
                sym_ty = (t.y + rt.y) * 0.5
                sym_tz = (t.z + rt.z) * 0.5
                sym_joints[name] = (Vector((sym_hx, sym_hy, sym_hz)), Vector((sym_tx, sym_ty, sym_tz)))
                sym_joints[r_name] = (Vector((-sym_hx, sym_hy, sym_hz)), Vector((-sym_tx, sym_ty, sym_tz)))
                continue
        if name.startswith("Right") and ("Left" + name[5:]) in raw_joints:
            continue
        sym_joints[name] = (Vector((0.0, h.y, h.z)), Vector((0.0, t.y, t.z)))

    arm_data = bpy.data.armatures.new("KaiArmatureData")
    arm_obj = bpy.data.objects.new("KaiArmature", arm_data)
    bpy.context.scene.collection.objects.link(arm_obj)
    bpy.context.view_layer.objects.active = arm_obj
    bpy.ops.object.mode_set(mode="EDIT")

    ebones = arm_data.edit_bones
    created: dict[str, bpy.types.EditBone] = {}
    for b in raw_arm.data.bones:
        cname = b.name.replace("mixamorig:", "")
        h, t = sym_joints[cname]
        eb = ebones.new(cname)
        eb.head = h
        eb.tail = (h + Vector((0.0, 0.0, 0.04))) if (t - h).length < 0.015 else t
        created[cname] = eb

    for b in raw_arm.data.bones:
        cname = b.name.replace("mixamorig:", "")
        if b.parent:
            pname = b.parent.name.replace("mixamorig:", "")
            created[cname].parent = created[pname]
            created[cname].use_connect = (created[cname].head - created[pname].tail).length < 0.012

    bpy.ops.armature.select_all(action="DESELECT")
    for cname, eb in created.items():
        eb.select = True
        arm_data.edit_bones.active = eb
        if any(k in cname for k in ["UpLeg", "Leg", "Foot", "Toe"]):
            bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
        elif any(k in cname for k in ["Shoulder", "Arm", "ForeArm", "Hand"]):
            bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Z")
        else:
            bpy.ops.armature.calculate_roll(type="GLOBAL_POS_Y")
        eb.select = False

    bpy.ops.object.mode_set(mode="OBJECT")
    arm_data.display_type = "STICK"
    return arm_obj


def _preserve_sculpt_decimate_and_rig(
    hi_ref: bpy.types.Object, arm_obj: bpy.types.Object
) -> bpy.types.Object:
    """Welds non-manifold internal triangle soup via 2.8mm watertight remesh, then QEM-decimates
    uniformly to ~22k tris so spiky hair, fingers, lapels, pockets, and face stay crisp without shards."""
    low_mesh = hi_ref.copy()
    low_mesh.data = hi_ref.data.copy()
    low_mesh.name = "KaiBody"
    low_mesh.data.name = "KaiBodyMesh"
    low_mesh.vertex_groups.clear()
    low_mesh.data.materials.clear()
    for uv in list(low_mesh.data.uv_layers):
        low_mesh.data.uv_layers.remove(uv)
    bpy.context.scene.collection.objects.link(low_mesh)

    bpy.context.view_layer.objects.active = low_mesh
    bpy.ops.object.select_all(action="DESELECT")
    low_mesh.select_set(True)

    # Step 1: Fine 2.8mm watertight voxel remesh (removes 143k internal non-manifold cracks while keeping bangs/fingers sharp)
    rem = low_mesh.modifiers.new("FineRemesh", "REMESH")
    rem.mode = "VOXEL"
    rem.voxel_size = VOXEL_SIZE
    rem.use_smooth_shade = True
    bpy.ops.object.modifier_apply(modifier=rem.name)

    # Step 2: Uniform QEM collapse to 22k tris (concentrates polygons cleanly on sharp silhouette features)
    raw_tris = sum(len(p.vertices) - 2 for p in low_mesh.data.polygons)
    dec = low_mesh.modifiers.new("SculptDecimate", "DECIMATE")
    dec.decimate_type = "COLLAPSE"
    dec.ratio = min(1.0, max(0.005, float(TARGET_TRIS) / max(float(raw_tris), 1.0)))
    dec.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=dec.name)

    # Fix soles flush with Z >= 0.0
    for v in low_mesh.data.vertices:
        if v.co.z < 0.0:
            v.co.z = 0.0
    low_mesh.data.update()

    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.delete_loose(use_verts=True, use_edges=True, use_faces=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    for poly in low_mesh.data.polygons:
        poly.use_smooth = True

    low_mesh.data.validate(verbose=False)

    # Clean non-overlapping Smart UV layout + 10x Hero Texel Boost for Front Face & Chest Crest
    low_mesh.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(68.0), island_margin=0.012)
    bpy.ops.object.mode_set(mode="OBJECT")

    bm_uv = bmesh.new()
    bm_uv.from_mesh(low_mesh.data)
    uv_lay = bm_uv.loops.layers.uv.active
    for face in bm_uv.faces:
        vs = [v.co for v in face.verts]
        is_face_tri = all(1.545 <= p.z <= 1.655 and p.y < -0.028 and abs(p.x) < 0.075 for p in vs) and face.normal.y < -0.15
        is_chest_tri = all(1.27 <= p.z <= 1.42 and 0.045 <= p.x <= 0.16 and p.y < -0.045 for p in vs) and face.normal.y < -0.20
        for loop in face.loops:
            if is_face_tri:
                co = loop.vert.co
                u_p = 0.04 + ((co.x + 0.075) / 0.150) * 0.44
                v_p = 0.75 + ((co.z - 1.545) / 0.110) * 0.23
                loop[uv_lay].uv = (u_p, v_p)
            elif is_chest_tri:
                co = loop.vert.co
                u_p = 0.54 + ((co.x - 0.045) / 0.115) * 0.42
                v_p = 0.75 + ((co.z - 1.27) / 0.15) * 0.23
                loop[uv_lay].uv = (u_p, v_p)
            else:
                uv = loop[uv_lay].uv
                loop[uv_lay].uv = (uv.x * 0.96 + 0.02, uv.y * 0.70 + 0.01)
    bm_uv.to_mesh(low_mesh.data)
    bm_uv.free()
    low_mesh.data.update()

    for vg in hi_ref.vertex_groups:
        vg.name = vg.name.replace("mixamorig:", "")
    for bone in arm_obj.data.bones:
        if bone.name not in low_mesh.vertex_groups:
            low_mesh.vertex_groups.new(name=bone.name)

    dt = low_mesh.modifiers.new("TransferWeights", "DATA_TRANSFER")
    dt.object = hi_ref
    dt.use_vert_data = True
    dt.data_types_verts = {"VGROUP_WEIGHTS"}
    dt.vert_mapping = "POLYINTERP_NEAREST"
    dt.layers_vgroup_select_src = "ALL"
    dt.layers_vgroup_select_dst = "NAME"
    bpy.ops.object.modifier_apply(modifier=dt.name)

    _refine_joint_weights(low_mesh, arm_obj)

    bpy.context.view_layer.objects.active = low_mesh
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_clean(group_select_mode="ALL", limit=0.015)
    bpy.ops.object.vertex_group_smooth(
        group_select_mode="ALL", factor=0.35, repeat=2, expand=0.0
    )
    bpy.ops.object.vertex_group_limit_total(group_select_mode="ALL", limit=4)
    bpy.ops.object.vertex_group_normalize_all(group_select_mode="ALL", lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    wn = low_mesh.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.keep_sharp = True
    wn.weight = 65
    bpy.ops.object.modifier_apply(modifier=wn.name)

    low_mesh.data.validate(verbose=False)
    tri_count = sum(len(p.vertices) - 2 for p in low_mesh.data.polygons)
    unweighted = sum(1 for v in low_mesh.data.vertices if len(v.groups) == 0)
    over4 = sum(1 for v in low_mesh.data.vertices if len(v.groups) > 4)
    print(f"PRESERVE_SCULPT_QA: verts={len(low_mesh.data.vertices)} tris={tri_count} unweighted={unweighted} over4={over4}", flush=True)

    # Parent body mesh cleanly to KaiArmature
    low_mesh.parent = arm_obj
    arm_mod = low_mesh.modifiers.new("Armature", "ARMATURE")
    arm_mod.object = arm_obj
    arm_mod.use_vertex_groups = True

    return low_mesh


def _refine_joint_weights(mesh_obj: bpy.types.Object, arm_obj: bpy.types.Object) -> None:
    bones = arm_obj.data.bones
    vgs = mesh_obj.vertex_groups
    for side in ("Left", "Right"):
        wrist_b = bones.get(f"{side}Hand")
        elbow_b = bones.get(f"{side}ForeArm")
        if not wrist_b or not elbow_b:
            continue
        wrist_pos = wrist_b.head_local
        forearm_dir = (wrist_pos - elbow_b.head_local).normalized()
        sign_x = 1.0 if side == "Left" else -1.0

        arm_vg = vgs.get(f"{side}Arm")
        forearm_vg = vgs.get(f"{side}ForeArm")
        hand_vg = vgs.get(f"{side}Hand")
        if not (arm_vg and forearm_vg and hand_vg):
            continue

        for v in mesh_obj.data.vertices:
            co = v.co
            if co.x * sign_x < 0.28 or co.z > 1.48 or co.z < 0.78:
                continue
            along_wrist = (co - wrist_pos).dot(forearm_dir)
            if along_wrist > 0.02:
                arm_vg.remove([v.index])
                fore_w = 0.0
                for g in v.groups:
                    if g.group == forearm_vg.index:
                        fore_w = g.weight
                if along_wrist > 0.045 and fore_w > 0.15:
                    blend = max(0.0, 1.0 - (along_wrist - 0.02) / 0.035)
                    forearm_vg.add([v.index], fore_w * blend, "REPLACE")
                    hand_vg.add([v.index], max(0.35, 1.0 - fore_w * blend), "ADD")


def _bake_utility_pass(mesh_obj: bpy.types.Object, img_name: str, mode: str) -> np.ndarray:
    img = bpy.data.images.new(img_name, width=TEX_SIZE, height=TEX_SIZE, alpha=True, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"

    mat = mesh_obj.data.materials[0]
    nt = mat.node_tree
    nt.nodes.clear()

    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    geo = nt.nodes.new("ShaderNodeNewGeometry")

    if mode == "POS":
        sub_n = nt.nodes.new("ShaderNodeVectorMath")
        sub_n.operation = "SUBTRACT"
        sub_n.inputs[1].default_value = POS_MIN
        div_n = nt.nodes.new("ShaderNodeVectorMath")
        div_n.operation = "DIVIDE"
        div_n.inputs[1].default_value = POS_SPAN
        nt.links.new(geo.outputs["Position"], sub_n.inputs[0])
        nt.links.new(sub_n.outputs["Vector"], div_n.inputs[0])
        nt.links.new(div_n.outputs["Vector"], emit.inputs["Color"])
    elif mode == "NRM":
        mul_n = nt.nodes.new("ShaderNodeVectorMath")
        mul_n.operation = "MULTIPLY_ADD"
        mul_n.inputs[1].default_value = (0.5, 0.5, 0.5)
        mul_n.inputs[2].default_value = (0.5, 0.5, 0.5)
        nt.links.new(geo.outputs["Normal"], mul_n.inputs[0])
        nt.links.new(mul_n.outputs["Vector"], emit.inputs["Color"])
    else:
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.inputs["Distance"].default_value = 0.08
        nt.links.new(ao.outputs["AO"], emit.inputs["Color"])

    nt.links.new(emit.outputs["Emission"], out_node.inputs["Surface"])

    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = img
    nt.nodes.active = tex_node

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4 if mode != "AO" else 8
    scene.render.bake.margin = 16
    scene.render.bake.margin_type = "EXTEND"

    bpy.context.view_layer.objects.active = mesh_obj
    bpy.ops.object.select_all(action="DESELECT")
    mesh_obj.select_set(True)
    bpy.ops.object.bake(type="EMIT")

    arr = np.array(img.pixels[:], dtype=np.float32).reshape((TEX_SIZE, TEX_SIZE, 4))
    bpy.data.images.remove(img)
    return arr


def _sstep(edge0: float, edge1: float, vals: np.ndarray) -> np.ndarray:
    t = np.clip((vals - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _blend(dst: np.ndarray, color: np.ndarray, alpha: np.ndarray) -> np.ndarray:
    a = np.clip(alpha, 0.0, 1.0)[:, :, None]
    return dst * (1.0 - a) + color[None, None, :] * a


def _paint_and_assign_albedo(mesh_obj: bpy.types.Object, arm_obj: bpy.types.Object) -> None:
    mat = bpy.data.materials.new("KaiStylizedMat")
    mat.use_nodes = True
    mesh_obj.data.materials.append(mat)

    pos_map = _bake_utility_pass(mesh_obj, "_pos_tmp", "POS")
    nrm_map = _bake_utility_pass(mesh_obj, "_nrm_tmp", "NRM")
    ao_map = _bake_utility_pass(mesh_obj, "_ao_tmp", "AO")

    valid = pos_map[:, :, 3] > 0.5
    x = pos_map[:, :, 0] * POS_SPAN[0] + POS_MIN[0]
    y = pos_map[:, :, 1] * POS_SPAN[1] + POS_MIN[1]
    z = pos_map[:, :, 2] * POS_SPAN[2] + POS_MIN[2]
    ax = np.abs(x)
    ny = nrm_map[:, :, 1] * 2.0 - 1.0

    # Measure clean symmetrical arm axes so Amber Sleeve Stripe follows arm cylinder cleanly (zero speckles!)
    l_arm_head = arm_obj.data.bones["LeftArm"].head_local
    l_fore_head = arm_obj.data.bones["LeftForeArm"].head_local
    arm_axis_l = (l_fore_head - l_arm_head).normalized()
    arm_top_perp = Vector((-arm_axis_l.z, 0.0, arm_axis_l.x)).normalized()

    rgb = np.zeros((TEX_SIZE, TEX_SIZE, 3), dtype=np.float32)
    rgb[:, :] = SRGB_JACKET

    # 1. Cargo Pants, Matte Belt & Clean Side Pocket Accent (feather edges with smoothstep!)
    a_pants = _sstep(0.994, 0.986, z)
    rgb = _blend(rgb, SRGB_PANTS, a_pants)

    a_pockets = a_pants * _sstep(0.556, 0.564, z) * _sstep(0.794, 0.786, z) * _sstep(0.145, 0.155, ax)
    rgb = _blend(rgb, SRGB_CARGO, a_pockets)
    rgb = _blend(rgb, SRGB_AMBER, a_pockets * _sstep(0.744, 0.750, z) * _sstep(0.768, 0.762, z))

    a_belt = a_pants * _sstep(0.950, 0.956, z) * _sstep(0.984, 0.978, z)
    rgb = _blend(rgb, SRGB_CARGO, a_belt)
    a_buckle = a_belt * _sstep(0.017, 0.012, ax) * _sstep(-0.095, -0.105, y) * _sstep(0.958, 0.962, z) * _sstep(0.974, 0.970, z)
    rgb = _blend(rgb, SRGB_AMBER * 0.85, a_buckle)

    # 2. Clean Bare Ankles ONLY behind shoe lacing tongue (zero skin patch on shoe front!)
    a_ankle = (
        _sstep(0.160, 0.168, z)
        * _sstep(0.204, 0.196, z)
        * _sstep(0.000, 0.012, y)
    )

    # 3. Sneakers (clean crisp sole + dark upper + sleek amber side stripe, zero tan tongue!)
    a_shoe = _sstep(0.158, 0.148, z) * _sstep(0.20, 0.16, z - np.maximum(0.0, (-y - 0.035) * 0.35))
    rgb = _blend(rgb, SRGB_SHOE_UP, a_shoe)
    a_sole = _sstep(0.155, 0.145, z) * np.clip(_sstep(0.052, 0.044, z) + _sstep(-0.138, -0.152, y) * _sstep(0.072, 0.064, z), 0.0, 1.0)
    rgb = _blend(rgb, SRGB_SHOE_SOLE, a_sole)
    a_shoe_accent = _sstep(0.155, 0.145, z) * _sstep(0.072, 0.078, z) * _sstep(0.096, 0.090, z) * _sstep(0.155, 0.168, ax) * _sstep(-0.07, -0.05, y) * _sstep(0.06, 0.04, y)
    rgb = _blend(rgb, SRGB_AMBER, a_shoe_accent)

    # 4. Forearms, Wristbands & Fingerless Gloves
    a_arm_zone = _sstep(0.78, 0.79, z) * _sstep(1.19, 1.18, z) * _sstep(0.292, 0.305, ax)
    a_forearm_skin = a_arm_zone * np.clip(_sstep(1.080, 1.092, z) + _sstep(0.954, 0.942, z), 0.0, 1.0)
    a_gloves = a_arm_zone * _sstep(0.946, 0.956, z) * _sstep(1.090, 1.078, z)
    rgb = _blend(rgb, SRGB_GLOVES, a_gloves)

    # 5. Hoodie Jacket, Inner T-Shirt, Clean Amber Sleeve Racing Panels (KAI-normal.png accurate!)
    a_torso = _sstep(0.985, 0.995, z) * _sstep(1.505, 1.495, z)
    rgb = _blend(rgb, SRGB_CARGO, a_torso * _sstep(1.042, 1.032, z) * _sstep(0.21, 0.195, ax))
    a_tee = a_torso * _sstep(0.054, 0.046, ax) * _sstep(-0.055, -0.065, y) * _sstep(1.028, 1.036, z) * _sstep(1.480, 1.470, z)
    rgb = _blend(rgb, SRGB_TEE, a_tee)
    a_zip = a_torso * _sstep(0.046, 0.051, ax) * _sstep(0.065, 0.059, ax) * _sstep(-0.055, -0.065, y) * _sstep(1.028, 1.036, z) * _sstep(1.465, 1.455, z)
    rgb = _blend(rgb, SRGB_GLOVES, a_zip)

    # Smooth vector-feathered Helios Amber sleeve panels along outer deltoid/upper sleeve
    for sign_s in (1.0, -1.0):
        px = x * sign_s - l_arm_head.x
        py = y - l_arm_head.y
        pz = z - l_arm_head.z
        along = px * arm_axis_l.x + py * arm_axis_l.y + pz * arm_axis_l.z
        radial_top = px * arm_top_perp.x + pz * arm_top_perp.z
        a_slv = (
            _sstep(0.145, 0.158, x * sign_s)
            * _sstep(1.182, 1.196, z)
            * _sstep(1.488, 1.474, z)
            * _sstep(-0.045, -0.025, along)
            * _sstep(0.235, 0.215, along)
            * _sstep(0.012, 0.024, radial_top)
            * _sstep(0.050, 0.036, np.abs(y - 0.022))
        )
        rgb = _blend(rgb, SRGB_AMBER, a_slv)

    # Crisp White Inverted Chevron Helios Chest Emblem + Thigh Cargo Crest (concept sheet accurate!)
    bx = x - 0.095
    bz = z - 1.344
    tri_base = np.maximum(0.0, (bz + 0.017) * 0.72)
    in_tri = (bz >= -0.017) & (bz <= 0.015) & (np.abs(bx) <= tri_base) & (y < -0.068)
    cut_inner = (bz >= -0.004) & (bz <= 0.008) & (np.abs(bx) <= tri_base * 0.38)
    rgb = _blend(rgb, SRGB_BADGE, (in_tri & (~cut_inner)).astype(np.float32) * a_torso)
    tbx = x - 0.145
    tbz = z - 0.785
    in_thigh_crest = (np.abs(tbx) < 0.014) & (np.abs(tbz) < 0.012) & (y < -0.055)
    rgb = _blend(rgb, SRGB_AMBER, in_thigh_crest.astype(np.float32))
    rgb = _blend(rgb, SRGB_CARGO, a_torso * _sstep(1.425, 1.438, z) * _sstep(0.020, 0.032, y) * _sstep(0.14, 0.125, ax))

    # 6. Messenger Bag cleanly outside right hip + full back pouch cover + Sleek Diagonal Strap
    side_bag = _sstep(-0.174, -0.186, x) * _sstep(-0.35, -0.32, x) * _sstep(-0.10, -0.08, y)
    back_bag = _sstep(-0.132, -0.146, x) * _sstep(-0.35, -0.32, x) * _sstep(0.015, 0.032, y)
    a_bag = np.maximum(side_bag, back_bag) * _sstep(0.785, 0.798, z) * _sstep(1.08, 1.05, z)
    rgb = _blend(rgb, SRGB_BAG, a_bag)
    rgb = _blend(rgb, SRGB_AMBER, a_bag * _sstep(0.932, 0.938, z) * _sstep(0.962, 0.956, z) * _sstep(-0.07, -0.04, y) * _sstep(0.10, 0.06, y))

    z_strap = 1.255 + 1.55 * x
    a_strap = (
        _sstep(-0.175, -0.160, x)
        * _sstep(0.135, 0.120, x)
        * _sstep(0.20, 0.185, ax)
        * _sstep(0.99, 1.005, z)
        * _sstep(0.024, 0.017, np.abs(z - z_strap))
        * _sstep(0.095, 0.075, y)
    )
    rgb = _blend(rgb, SRGB_BAG, a_strap)

    # 7. Clean Cylindrical Neck vs Collar & Face vs Spiky Hair Separation (ZERO goatee on chin!)
    neck_r = np.hypot(x, y + 0.015)
    a_neck_skin = _sstep(1.440, 1.455, z) * _sstep(1.580, 1.555, z) * _sstep(0.062, 0.052, neck_r)

    # Only paint HAIR on crown/back/overhanging bangs — NEVER lower jawline/chin tip (z >= 1.520)!
    hair_crown = z > (1.644 + 0.006 * np.cos(x * 50.0))
    overhanging_bangs = (z >= 1.612) & (y < -0.102)
    back_hair = (z >= 1.568) & (y >= -0.028)
    is_hair_region = (z >= 1.558) & (hair_crown | overhanging_bangs | back_hair)
    is_face = (z >= 1.520) & (~is_hair_region) & (y < -0.022) & (ax < 0.075)
    is_ear = (z >= 1.572) & (z <= 1.638) & (ax >= 0.052) & (ax <= 0.088) & (y >= -0.045) & (y <= 0.015)

    rgb = _blend(rgb, SRGB_HAIR, is_hair_region.astype(np.float32))
    total_skin_alpha = np.clip(a_ankle + a_forearm_skin + a_neck_skin + is_face.astype(np.float32) + is_ear.astype(np.float32), 0.0, 1.0)
    skin_layer_mask = total_skin_alpha > 0.5
    rgb = _blend(rgb, SRGB_SKIN, total_skin_alpha)

    # Subtle cavity shading ONLY on clothing/hair/shoes (Skin stays 100% pure & luminous!)
    ao_cloth = np.clip(0.89 + 0.11 * ao_map[:, :, 0], 0.87, 1.0)
    ao_factor = np.where(skin_layer_mask, 1.0, ao_cloth)
    rgb = np.clip(rgb * ao_factor[:, :, None], 0.0, 1.0)

    # 8. Crisp 10x-Texel Anime Eyes + Warm Amber Irises + Bold Brows + Nose/Mouth (concept sheet match!)
    face_front = is_face & (y <= -0.050) & (y >= -0.112) & (ny < -0.05)
    ff_float = face_front.astype(np.float32)
    for sx in (-1.0, 1.0):
        dx = x - sx * 0.0245
        dz = z - (1.615 + 0.0016 * ((ax - 0.024) / 0.010))
        d_sclera = np.hypot(dx / 0.0125, dz / 0.0068)
        rgb = _blend(rgb, np.array([0.97, 0.98, 0.99], dtype=np.float32), ff_float * _sstep(1.06, 0.88, d_sclera))

        # Bold dark curved upper eyeliner arch + crisp corner taper
        lash_arc = np.abs(dz - (0.0054 - 0.0022 * (dx / 0.0128) ** 2))
        a_lash = ff_float * _sstep(0.0138, 0.0112, np.abs(dx)) * _sstep(0.0024, 0.0009, lash_arc)
        rgb = _blend(rgb, np.array([0.04, 0.045, 0.065], dtype=np.float32), a_lash)

        # Warm chestnut-amber iris + dark pupil + crisp anime highlight
        d_iris = np.hypot(dx / 0.0066, (dz - 0.0002) / 0.0058)
        rgb = _blend(rgb, np.array([0.38, 0.23, 0.11], dtype=np.float32), ff_float * _sstep(1.06, 0.88, d_iris))
        d_pupil = np.hypot(dx / 0.0033, dz / 0.0033)
        rgb = _blend(rgb, np.array([0.045, 0.04, 0.05], dtype=np.float32), ff_float * _sstep(1.06, 0.86, d_pupil))
        d_glint = np.hypot((x - (sx * 0.0245 + 0.0026)) / 0.0021, (dz - 0.0024) / 0.0021)
        rgb = _blend(rgb, np.array([0.99, 0.99, 1.00], dtype=np.float32), ff_float * _sstep(1.08, 0.70, d_glint))

        # Expressive dark charcoal brow cleanly arched above eye (z ~ 1.630)
        brow_z = 1.631 + 0.0028 * ((ax - 0.014) / 0.022)
        a_brow = ff_float * _sstep(0.0115, 0.0145, x * sx) * _sstep(0.0395, 0.0355, x * sx) * _sstep(0.0032, 0.0014, np.abs(z - brow_z))
        rgb = _blend(rgb, SRGB_HAIR, a_brow)

    # Clean anime nose underside shadow & determined mouth line
    a_nose_sh = is_face.astype(np.float32) * _sstep(-0.088, -0.096, y) * _sstep(0.0052, 0.0022, ax) * _sstep(1.594, 1.597, z) * _sstep(1.604, 1.600, z)
    rgb = _blend(rgb, np.array([0.74, 0.52, 0.41], dtype=np.float32), a_nose_sh)
    a_mouth = ff_float * _sstep(0.0145, 0.0110, ax) * _sstep(0.0020, 0.0008, np.abs(z - 1.576))
    rgb = _blend(rgb, np.array([0.46, 0.26, 0.20], dtype=np.float32), a_mouth)

    # Clean outer UV margin without dark spots spilling into bangs/skin
    is_skin_or_face = skin_layer_mask | is_face.astype(bool)
    rgb[~valid] = SRGB_SKIN * 0.92
    rgb[(~valid) & (~is_skin_or_face)] = SRGB_JACKET * 0.92

    out_rgba = np.ones((TEX_SIZE, TEX_SIZE, 4), dtype=np.float32)
    out_rgba[:, :, :3] = rgb

    albedo_img = bpy.data.images.new("KaiAlbedo", width=TEX_SIZE, height=TEX_SIZE, alpha=False)
    albedo_img.colorspace_settings.name = "sRGB"
    albedo_img.pixels.foreach_set(out_rgba.ravel())
    albedo_img.filepath_raw = OUT_ALBEDO
    albedo_img.file_format = "PNG"
    albedo_img.save()
    albedo_img.pack()

    nt = mat.node_tree
    nt.nodes.clear()
    out_node = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = 0.85
    bsdf.inputs["Specular IOR Level"].default_value = 0.14
    tex_node = nt.nodes.new("ShaderNodeTexImage")
    tex_node.image = albedo_img
    nt.links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(bsdf.outputs["BSDF"], out_node.inputs["Surface"])
    print(f"ALBEDO_2K_SAVED: {OUT_ALBEDO}", flush=True)


def _cleanup_reference_objects(raw_arm: bpy.types.Object, hi_ref: bpy.types.Object) -> None:
    bpy.data.objects.remove(hi_ref, do_unlink=True)
    bpy.data.objects.remove(raw_arm, do_unlink=True)
    for block in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.actions, bpy.data.images):
        for item in list(block):
            if item.users == 0:
                block.remove(item)


def _render_verification_views(arm_obj: bpy.types.Object) -> None:
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 640
    scene.render.resolution_y = 800

    cam_d = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_d)
    scene.collection.objects.link(cam)
    scene.camera = cam

    views = [
        ("kai_v2_front.png", Vector((0.0, -2.50, 0.95)), Vector((0.0, 0.0, 0.90))),
        ("kai_v2_face.png", Vector((0.0, -0.75, 1.63)), Vector((0.0, -0.05, 1.58))),
        ("kai_v2_back.png", Vector((0.0, 2.50, 0.95)), Vector((0.0, 0.0, 0.90))),
        ("kai_v2_side.png", Vector((2.50, -0.35, 0.95)), Vector((0.0, 0.0, 0.90))),
    ]
    for fname, loc, target in views:
        cam.location = loc
        cam.rotation_euler = (target - loc).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(PREVIEW_DIR, fname)
        bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.cameras.remove(cam_d)


def main() -> None:
    os.makedirs(os.path.dirname(OUT_BLEND), exist_ok=True)
    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)

    _clear_scene()
    raw_arm, hi_ref, scale_factor, center_x, min_z = _strip_raw_transform_and_islands()
    arm_obj = _build_clean_armature(raw_arm, scale_factor, center_x, min_z)
    low_mesh = _preserve_sculpt_decimate_and_rig(hi_ref, arm_obj)
    _paint_and_assign_albedo(low_mesh, arm_obj)
    _cleanup_reference_objects(raw_arm, hi_ref)

    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print(f"SAVED_BLEND: {OUT_BLEND}", flush=True)

    bpy.ops.object.select_all(action="DESELECT")
    arm_obj.select_set(True)
    low_mesh.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_skins=True,
        export_all_influences=False,
        export_def_bones=True,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
        export_animations=False,
    )
    print(f"EXPORTED_GLB: {OUT_GLB}", flush=True)

    _render_verification_views(arm_obj)


if __name__ == "__main__":
    main()
