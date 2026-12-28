"""Generates all 6 stylized cyberpunk vehicle GLBs for Neon-Crash using Blender 5.2.3.

Usage:
    blender -b --factory-startup -P tools/blender/build_vehicles.py
"""
import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models", "vehicles")
os.makedirs(OUT_DIR, exist_ok=True)


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, color, metallic=0.4, roughness=0.35, emission=None, emit_strength=0.0):
    m = bpy.data.materials.new(name=name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emit_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def shade_smooth(obj):
    if obj.type == "MESH":
        for p in obj.data.polygons:
            p.use_smooth = True


def add_bevel_box(name, size, loc, mat, rot_deg=(0, 0, 0), bevel=0.06, segs=2, taper_top=1.0, taper_front=1.0):
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        v.co.x *= sx
        v.co.y *= sy
        v.co.z *= sz
        if v.co.z > 0.0:
            v.co.x *= taper_top
            v.co.y *= taper_top
        if v.co.y < 0.0:
            v.co.x *= taper_front
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.38), segments=segs, affect="EDGES")
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
    obj.data.materials.append(mat)
    shade_smooth(obj)
    return obj


def add_cyl(name, r1, r2, depth, loc, mat, rot_deg=(0, 0, 0), segs=24):
    bpy.ops.mesh.primitive_cone_add(vertices=segs, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=tuple(math.radians(a) for a in rot_deg))
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    shade_smooth(obj)
    return obj


def add_torus(name, major_r, minor_r, loc, mat, rot_deg=(0, 0, 0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major_r, minor_radius=minor_r, major_segments=28, minor_segments=12, location=loc, rotation=tuple(math.radians(a) for a in rot_deg))
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(mat)
    shade_smooth(obj)
    return obj


def add_wheel(prefix, loc, radius, width, tire_mat, rim_mat, hub_mat):
    add_cyl(f"{prefix}_tire", radius, radius, width, loc, tire_mat, (0, 90, 0), 28)
    add_torus(f"{prefix}_neon_l", radius * 0.72, radius * 0.11, (loc[0] - width * 0.45, loc[1], loc[2]), rim_mat, (0, 90, 0))
    add_torus(f"{prefix}_neon_r", radius * 0.72, radius * 0.11, (loc[0] + width * 0.45, loc[1], loc[2]), rim_mat, (0, 90, 0))
    add_cyl(f"{prefix}_hub", radius * 0.42, radius * 0.42, width + 0.05, loc, hub_mat, (0, 90, 0), 16)


def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
    )
    print("EXPORTED:", path)


# Convention: Forward = -Y in Blender (becomes -Z forward in Godot glTF), Up = +Z (becomes +Y)

def build_kusanagi():
    clear_scene()
    red = make_mat("kusa_red", (0.86, 0.08, 0.14), metallic=0.65, roughness=0.22)
    dark = make_mat("kusa_dark", (0.08, 0.10, 0.14), metallic=0.5, roughness=0.45)
    chrome = make_mat("kusa_chrome", (0.72, 0.78, 0.86), metallic=0.9, roughness=0.18)
    glass = make_mat("kusa_glass", (0.04, 0.14, 0.24), metallic=0.8, roughness=0.1, emission=(0.0, 0.6, 0.9), emit_strength=0.4)
    cyan = make_mat("kusa_cyan", (0.0, 0.94, 1.0), metallic=0.1, roughness=0.15, emission=(0.0, 0.94, 1.0), emit_strength=3.8)
    mag = make_mat("kusa_mag", (1.0, 0.16, 0.52), metallic=0.1, roughness=0.15, emission=(1.0, 0.16, 0.52), emit_strength=3.2)
    tire = make_mat("kusa_tire", (0.07, 0.08, 0.10), metallic=0.05, roughness=0.85)

    add_wheel("fw", (0, -1.16, 0.44), 0.44, 0.28, tire, cyan, chrome)
    add_wheel("rw", (0, 1.08, 0.46), 0.46, 0.38, tire, cyan, chrome)
    # Sculpted superbike fairing & tail
    add_bevel_box("chassis", (0.58, 1.88, 0.52), (0, -0.04, 0.72), dark, bevel=0.10, taper_front=0.75)
    add_bevel_box("fairing", (0.64, 1.25, 0.48), (0, -0.58, 0.88), red, rot_deg=(14, 0, 0), bevel=0.14, taper_top=0.82, taper_front=0.65)
    add_bevel_box("tank", (0.54, 0.78, 0.34), (0, -0.18, 1.08), red, bevel=0.12, taper_top=0.78)
    add_bevel_box("tail", (0.46, 0.86, 0.24), (0, 0.88, 0.96), red, rot_deg=(-14, 0, 0), bevel=0.08, taper_front=0.6)
    add_bevel_box("windscreen", (0.42, 0.56, 0.16), (0, -0.78, 1.18), glass, rot_deg=(34, 0, 0), bevel=0.05)
    add_bevel_box("neon_side_l", (0.06, 1.32, 0.08), (-0.33, -0.18, 0.82), cyan, bevel=0.02)
    add_bevel_box("neon_side_r", (0.06, 1.32, 0.08), (0.33, -0.18, 0.82), cyan, bevel=0.02)
    add_bevel_box("headlight", (0.36, 0.12, 0.10), (0, -1.24, 0.86), cyan, bevel=0.02)
    add_bevel_box("taillight", (0.34, 0.08, 0.08), (0, 1.32, 1.02), mag, bevel=0.02)
    # Twin exhausts
    add_cyl("ex_l", 0.08, 0.06, 0.78, (-0.28, 0.78, 0.56), chrome, (82, 0, 0), 16)
    add_cyl("ex_r", 0.08, 0.06, 0.78, (0.28, 0.78, 0.56), chrome, (82, 0, 0), 16)
    # Cyber rider leaning forward
    add_bevel_box("rider_torso", (0.46, 0.62, 0.38), (0, 0.20, 1.34), dark, rot_deg=(-30, 0, 0), bevel=0.12)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.23, location=(0, -0.10, 1.62))
    helm = bpy.context.active_object
    helm.data.materials.append(dark)
    shade_smooth(helm)
    add_bevel_box("visor", (0.34, 0.18, 0.12), (0, -0.26, 1.60), mag, bevel=0.04)
    export_glb("kusanagi.glb")


def build_hazard():
    clear_scene()
    yellow = make_mat("haz_yel", (0.95, 0.72, 0.06), metallic=0.45, roughness=0.28)
    dark = make_mat("haz_dark", (0.10, 0.12, 0.16), metallic=0.55, roughness=0.45)
    chrome = make_mat("haz_chrome", (0.76, 0.80, 0.86), metallic=0.92, roughness=0.18)
    glass = make_mat("haz_glass", (0.06, 0.16, 0.26), metallic=0.85, roughness=0.08, emission=(0.0, 0.5, 0.8), emit_strength=0.35)
    cyan = make_mat("haz_cyan", (0.0, 0.94, 1.0), metallic=0.1, roughness=0.15, emission=(0.0, 0.94, 1.0), emit_strength=4.0)
    amber = make_mat("haz_amber", (1.0, 0.72, 0.15), metallic=0.1, roughness=0.2, emission=(1.0, 0.68, 0.1), emit_strength=2.8)
    red = make_mat("haz_red", (1.0, 0.15, 0.2), metallic=0.1, roughness=0.2, emission=(1.0, 0.15, 0.2), emit_strength=3.2)

    # Retro NYC hover-cab body
    add_bevel_box("lower_body", (1.88, 3.45, 0.62), (0, 0.0, 0.68), yellow, bevel=0.12, taper_front=0.92)
    add_bevel_box("cabin", (1.56, 1.72, 0.56), (0, 0.18, 1.24), yellow, bevel=0.14, taper_top=0.84)
    add_bevel_box("windshield", (1.46, 1.56, 0.40), (0, 0.18, 1.24), glass, bevel=0.08, taper_top=0.86)
    add_bevel_box("bumper_f", (1.96, 0.26, 0.24), (0, -1.72, 0.50), chrome, bevel=0.06)
    add_bevel_box("bumper_r", (1.94, 0.24, 0.24), (0, 1.72, 0.50), chrome, bevel=0.06)
    add_bevel_box("taxi_sign", (0.64, 0.26, 0.22), (0, 0.08, 1.62), amber, bevel=0.04)
    add_bevel_box("checker_l", (0.06, 3.05, 0.12), (-0.95, 0.0, 0.64), dark, bevel=0.01)
    add_bevel_box("checker_r", (0.06, 3.05, 0.12), (0.95, 0.0, 0.64), dark, bevel=0.01)
    # Twin hood turbo injectors
    add_cyl("inj_l", 0.16, 0.14, 0.72, (-0.34, -1.02, 1.06), chrome, (90, 0, 0), 20)
    add_cyl("inj_r", 0.16, 0.14, 0.72, (0.34, -1.02, 1.06), chrome, (90, 0, 0), 20)
    # 4 hover pods
    for idx, (hx, hy) in enumerate([(-0.96, -1.06), (0.96, -1.06), (-0.96, 1.06), (0.96, 1.06)]):
        add_cyl(f"pod_{idx}", 0.42, 0.34, 0.26, (hx, hy, 0.30), dark, (0, 0, 0), 24)
        add_torus(f"pod_glow_{idx}", 0.34, 0.06, (hx, hy, 0.18), cyan, (0, 0, 0))
    # Headlights & rocket rear exhausts
    add_cyl("hl_l", 0.14, 0.14, 0.10, (-0.64, -1.72, 0.72), cyan, (90, 0, 0), 16)
    add_cyl("hl_r", 0.14, 0.14, 0.10, (0.64, -1.72, 0.72), cyan, (90, 0, 0), 16)
    add_cyl("thr_l", 0.18, 0.14, 0.38, (-0.52, 1.82, 0.56), chrome, (90, 0, 0), 18)
    add_cyl("thr_r", 0.18, 0.14, 0.38, (0.52, 1.82, 0.56), chrome, (90, 0, 0), 18)
    add_bevel_box("tail_l", (0.34, 0.08, 0.14), (-0.68, 1.75, 0.78), red, bevel=0.02)
    add_bevel_box("tail_r", (0.34, 0.08, 0.14), (0.68, 1.75, 0.78), red, bevel=0.02)
    export_glb("hazard.glb")


def build_rambot():
    clear_scene()
    yellow = make_mat("ram_yel", (0.88, 0.56, 0.06), metallic=0.35, roughness=0.42)
    steel = make_mat("ram_steel", (0.22, 0.26, 0.32), metallic=0.75, roughness=0.38)
    dark = make_mat("ram_dark", (0.10, 0.12, 0.15), metallic=0.5, roughness=0.55)
    amber = make_mat("ram_amber", (1.0, 0.72, 0.15), metallic=0.1, roughness=0.2, emission=(1.0, 0.65, 0.08), emit_strength=3.2)
    tire = make_mat("ram_tire", (0.07, 0.08, 0.10), metallic=0.05, roughness=0.88)

    add_wheel("fl", (-1.04, -0.88, 0.48), 0.48, 0.44, tire, amber, steel)
    add_wheel("fr", (1.04, -0.88, 0.48), 0.48, 0.44, tire, amber, steel)
    add_wheel("rl", (-0.98, 0.96, 0.44), 0.44, 0.40, tire, amber, steel)
    add_wheel("rr", (0.98, 0.96, 0.44), 0.44, 0.40, tire, amber, steel)

    # Heavy chassis + counterweight
    add_bevel_box("chassis", (1.92, 2.38, 0.86), (0, 0.24, 0.82), yellow, bevel=0.10)
    add_bevel_box("counterweight", (1.84, 0.68, 0.72), (0, 1.38, 0.84), dark, bevel=0.14)
    # Protective industrial roll cage
    add_bevel_box("roof", (1.58, 1.54, 0.12), (0, 0.22, 2.08), dark, bevel=0.03)
    for px, py in [(-0.72, -0.44), (0.72, -0.44), (-0.72, 0.88), (0.72, 0.88)]:
        add_cyl(f"pillar_{px}_{py}", 0.06, 0.06, 0.92, (px, py, 1.62), dark, (0, 0, 0), 12)
    # Heavy front hydraulic mast + ramming bumper + twin steel forks
    add_bevel_box("mast_l", (0.18, 0.20, 1.92), (-0.58, -1.04, 1.24), yellow, bevel=0.03)
    add_bevel_box("mast_r", (0.18, 0.20, 1.92), (0.58, -1.04, 1.24), yellow, bevel=0.03)
    add_bevel_box("mast_bar", (1.36, 0.24, 0.22), (0, -1.14, 0.56), dark, bevel=0.03)
    add_bevel_box("fork_l", (0.18, 1.36, 0.08), (-0.48, -1.82, 0.28), steel, bevel=0.02, taper_front=0.6)
    add_bevel_box("fork_r", (0.18, 1.36, 0.08), (0.48, -1.82, 0.28), steel, bevel=0.02, taper_front=0.6)
    # Beacon & rear stacks
    add_cyl("beacon", 0.12, 0.10, 0.16, (0, 0.22, 2.22), amber, (0, 0, 0), 16)
    add_cyl("stack_l", 0.09, 0.09, 0.96, (-0.72, 1.32, 1.64), steel, (0, 0, 0), 14)
    add_cyl("stack_r", 0.09, 0.09, 0.96, (0.72, 1.32, 1.64), steel, (0, 0, 0), 14)
    export_glb("rambot.glb")


def build_prowler():
    clear_scene()
    gunmetal = make_mat("prow_gun", (0.18, 0.21, 0.29), metallic=0.78, roughness=0.25)
    chrome = make_mat("prow_chr", (0.78, 0.82, 0.88), metallic=0.92, roughness=0.16)
    dark = make_mat("prow_dark", (0.07, 0.08, 0.12), metallic=0.45, roughness=0.5)
    mag = make_mat("prow_mag", (1.0, 0.16, 0.58), metallic=0.1, roughness=0.15, emission=(1.0, 0.16, 0.58), emit_strength=4.0)
    cyan = make_mat("prow_cyan", (0.0, 0.94, 1.0), metallic=0.1, roughness=0.15, emission=(0.0, 0.94, 1.0), emit_strength=3.5)
    tire = make_mat("prow_tire", (0.06, 0.07, 0.09), metallic=0.05, roughness=0.85)

    add_wheel("fw", (0, -1.42, 0.45), 0.45, 0.26, tire, mag, chrome)
    add_wheel("rw", (0, 1.18, 0.48), 0.48, 0.46, tire, mag, chrome)
    # Stretched cruiser frame & teardrop fuel tank
    add_bevel_box("frame", (0.62, 2.08, 0.44), (0, -0.02, 0.64), dark, bevel=0.10)
    add_bevel_box("tank", (0.64, 0.96, 0.38), (0, -0.34, 0.98), gunmetal, rot_deg=(12, 0, 0), bevel=0.16, taper_top=0.72)
    add_bevel_box("seat", (0.48, 0.72, 0.20), (0, 0.48, 0.84), dark, bevel=0.08)
    add_bevel_box("fender_r", (0.54, 0.74, 0.22), (0, 1.16, 0.94), gunmetal, rot_deg=(-18, 0, 0), bevel=0.09)
    # Raked chrome forks & wide cruiser handlebars
    add_cyl("fork_l", 0.055, 0.055, 1.24, (-0.20, -1.04, 0.96), chrome, (-34, 0, 0), 14)
    add_cyl("fork_r", 0.055, 0.055, 1.24, (0.20, -1.04, 0.96), chrome, (-34, 0, 0), 14)
    add_cyl("bar", 0.04, 0.04, 1.12, (0, -0.66, 1.38), chrome, (0, 90, 0), 14)
    add_bevel_box("headlight", (0.32, 0.18, 0.16), (0, -1.16, 1.08), cyan, bevel=0.04)
    # Twin long plasma pipes
    add_cyl("pipe_l", 0.085, 0.075, 1.56, (-0.42, 0.56, 0.52), chrome, (90, 0, 0), 16)
    add_cyl("pipe_r", 0.085, 0.075, 1.56, (0.42, 0.56, 0.52), chrome, (90, 0, 0), 16)
    add_bevel_box("neon_l", (0.06, 1.48, 0.08), (-0.34, 0.0, 0.72), mag, bevel=0.02)
    add_bevel_box("neon_r", (0.06, 1.48, 0.08), (0.34, 0.0, 0.72), mag, bevel=0.02)
    export_glb("prowler.glb")


def build_express():
    clear_scene()
    teal = make_mat("exp_teal", (0.08, 0.68, 0.60), metallic=0.55, roughness=0.28)
    crate_m = make_mat("exp_crate", (0.68, 0.50, 0.30), metallic=0.1, roughness=0.72)
    dark = make_mat("exp_dark", (0.10, 0.12, 0.16), metallic=0.5, roughness=0.45)
    chrome = make_mat("exp_chr", (0.74, 0.78, 0.84), metallic=0.88, roughness=0.20)
    orange = make_mat("exp_org", (1.0, 0.52, 0.08), metallic=0.1, roughness=0.15, emission=(1.0, 0.48, 0.06), emit_strength=3.8)
    cyan = make_mat("exp_cyan", (0.0, 0.94, 1.0), metallic=0.1, roughness=0.15, emission=(0.0, 0.94, 1.0), emit_strength=3.2)
    tire = make_mat("exp_tire", (0.07, 0.08, 0.10), metallic=0.05, roughness=0.85)

    # Trike 3-wheel layout
    add_wheel("fw", (0, -1.28, 0.42), 0.42, 0.28, tire, cyan, chrome)
    add_wheel("rl", (-0.90, 0.88, 0.45), 0.45, 0.36, tire, orange, chrome)
    add_wheel("rr", (0.90, 0.88, 0.45), 0.45, 0.36, tire, orange, chrome)
    add_bevel_box("body", (0.76, 1.98, 0.48), (0, -0.18, 0.66), teal, bevel=0.12, taper_front=0.72)
    add_bevel_box("bed", (1.56, 1.24, 0.24), (0, 0.78, 0.60), dark, bevel=0.05)
    # Cyberpunk cargo box with glowing strap bands
    add_bevel_box("cargo", (1.24, 1.14, 0.94), (0, 0.80, 1.18), crate_m, bevel=0.08)
    add_bevel_box("strap_h", (1.28, 1.18, 0.12), (0, 0.80, 1.18), orange, bevel=0.02)
    add_bevel_box("strap_v", (0.14, 1.18, 0.98), (0, 0.80, 1.18), cyan, bevel=0.02)
    # Dual side rocket thrusters
    add_cyl("rkt_l", 0.22, 0.18, 1.02, (-0.86, 1.04, 0.88), chrome, (90, 0, 0), 20)
    add_cyl("rkt_r", 0.22, 0.18, 1.02, (0.86, 1.04, 0.88), chrome, (90, 0, 0), 20)
    add_torus("nozzle_l", 0.18, 0.04, (-0.86, 1.54, 0.88), orange, (90, 0, 0))
    add_torus("nozzle_r", 0.18, 0.04, (0.86, 1.54, 0.88), orange, (90, 0, 0))
    add_bevel_box("headlight", (0.34, 0.14, 0.16), (0, -1.24, 0.84), cyan, bevel=0.04)
    export_glb("express.glb")


def build_rebel():
    clear_scene()
    purple = make_mat("reb_purp", (0.16, 0.12, 0.28), metallic=0.62, roughness=0.26)
    dark = make_mat("reb_dark", (0.08, 0.10, 0.14), metallic=0.5, roughness=0.45)
    mag = make_mat("reb_mag", (1.0, 0.16, 0.56), metallic=0.1, roughness=0.15, emission=(1.0, 0.16, 0.56), emit_strength=3.8)
    cyan = make_mat("reb_cyan", (0.0, 0.94, 1.0), metallic=0.1, roughness=0.15, emission=(0.0, 0.94, 1.0), emit_strength=3.8)
    tire = make_mat("reb_tire", (0.06, 0.07, 0.10), metallic=0.05, roughness=0.86)
    chrome = make_mat("reb_chr", (0.72, 0.78, 0.86), metallic=0.88, roughness=0.20)

    add_wheel("fl", (-0.98, -0.98, 0.40), 0.40, 0.34, tire, mag, chrome)
    add_wheel("fr", (0.98, -0.98, 0.40), 0.40, 0.34, tire, mag, chrome)
    add_wheel("rl", (-1.04, 0.94, 0.46), 0.46, 0.42, tire, cyan, chrome)
    add_wheel("rr", (1.04, 0.94, 0.46), 0.46, 0.42, tire, cyan, chrome)

    # Low sculpted cyber-buggy chassis & nose wing
    add_bevel_box("tub", (1.42, 2.52, 0.44), (0, 0.02, 0.56), purple, bevel=0.12, taper_front=0.68)
    add_bevel_box("front_wing", (1.58, 0.38, 0.10), (0, -1.36, 0.46), cyan, bevel=0.03)
    # Neon tubular roll cage
    add_cyl("rc_top_l", 0.045, 0.045, 1.15, (-0.50, 0.12, 1.24), mag, (90, 0, 0), 12)
    add_cyl("rc_top_r", 0.045, 0.045, 1.15, (0.50, 0.12, 1.24), mag, (90, 0, 0), 12)
    add_cyl("rc_cross_f", 0.045, 0.045, 1.02, (0, -0.44, 1.24), cyan, (0, 90, 0), 12)
    add_cyl("rc_cross_r", 0.045, 0.045, 1.02, (0, 0.68, 1.24), mag, (0, 90, 0), 12)
    for px in (-0.50, 0.50):
        add_cyl(f"rc_af_{px}", 0.045, 0.045, 0.72, (px, -0.60, 0.94), mag, (28, 0, 0), 12)
        add_cyl(f"rc_ar_{px}", 0.045, 0.045, 0.66, (px, 0.68, 0.94), mag, (0, 0, 0), 12)
    # High downforce rear wing + nitro canisters
    add_bevel_box("wing_top", (1.72, 0.44, 0.10), (0, 1.24, 1.32), cyan, rot_deg=(-14, 0, 0), bevel=0.03)
    add_bevel_box("wing_sl", (0.08, 0.48, 0.54), (-0.58, 1.18, 1.02), dark, bevel=0.02)
    add_bevel_box("wing_sr", (0.08, 0.48, 0.54), (0.58, 1.18, 1.02), dark, bevel=0.02)
    add_cyl("nitro_l", 0.12, 0.12, 0.56, (-0.34, 0.88, 0.84), cyan, (85, 0, 0), 14)
    add_cyl("nitro_r", 0.12, 0.12, 0.56, (0.34, 0.88, 0.84), cyan, (85, 0, 0), 14)
    export_glb("rebel.glb")


if __name__ == "__main__":
    build_kusanagi()
    build_hazard()
    build_rambot()
    build_prowler()
    build_express()
    build_rebel()
    print("ALL 6 NEON-CRASH VEHICLES BUILT.")
