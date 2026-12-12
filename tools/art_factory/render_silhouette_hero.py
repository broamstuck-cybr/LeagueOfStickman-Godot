#!/usr/bin/env python3
"""Headless Blender 5.3 3D-to-2D Armored Dark-Silhouette Hero & Slash Sprite Sheet Generator.

Produces crisp League-of-Stickman-style pitch-black armored silhouettes with glowing
rim accents, eyes, flowing scarf, and matching additive crescent slash arcs ready
for Godot's AtlasAnimator (role + effup PNG sprite sheets and JSON atlases).

Usage:
    blender --background --factory-startup --python tools/art_factory/render_silhouette_hero.py -- \
      --hero-id shadow_vanguard \
      --accent-hex 1CE6FF \
      --out-dir game
"""

from __future__ import annotations

import argparse
import json
import math
import sys
import tempfile
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

import bmesh
import bpy
from mathutils import Euler, Vector

SCRIPT_DIR = Path(__file__).resolve().parent


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Render 2D dark-silhouette hero sprite sheets in Blender.")
    parser.add_argument("--hero-id", default="shadow_vanguard")
    parser.add_argument("--accent-hex", default="1CE6FF", help="Hex accent color without # (default cyan).")
    parser.add_argument("--out-dir", default="game", help="Godot project directory (default: game).")
    parser.add_argument("--frame-size", type=int, default=256)
    parser.add_argument("--samples", type=int, default=12)
    return parser.parse_args(argv)


def hex_to_linear_rgb(hex_str: str) -> Tuple[float, float, float]:
    clean = hex_str.strip().lstrip("#")
    if len(clean) != 6:
        clean = "1CE6FF"
    r, g, b = (int(clean[i : i + 2], 16) / 255.0 for i in (0, 2, 4))
    # Convert sRGB to linear approximation for Cycles emission/shader correctness.
    return tuple(pow(c, 2.2) for c in (r, g, b))


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_armor_silhouette_material(
    name: str,
    accent: Tuple[float, float, float],
    rim_boost: float = 0.65,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    if not mat.use_nodes:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    core_em = nt.nodes.new("ShaderNodeEmission")
    rim_em = nt.nodes.new("ShaderNodeEmission")
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    ramp = nt.nodes.new("ShaderNodeValToRGB")

    # Near-pitch-black body core with crisp rim silhouette contour
    core_em.inputs["Color"].default_value = (0.005, 0.007, 0.011, 1.0)
    core_em.inputs["Strength"].default_value = 1.0

    rim_color = (
        0.04 + accent[0] * rim_boost,
        0.05 + accent[1] * rim_boost,
        0.08 + accent[2] * rim_boost,
        1.0,
    )
    rim_em.inputs["Color"].default_value = rim_color
    rim_em.inputs["Strength"].default_value = 1.6

    lw.inputs["Blend"].default_value = 0.42
    ramp.color_ramp.elements[0].position = 0.66
    ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp.color_ramp.elements[1].position = 0.88
    ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)

    nt.links.new(lw.outputs["Facing"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], mix_sh.inputs["Fac"])
    nt.links.new(core_em.outputs["Emission"], mix_sh.inputs[1])
    nt.links.new(rim_em.outputs["Emission"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return mat


def make_emissive_material(name: str, color: Tuple[float, float, float], strength: float) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    if not mat.use_nodes:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (color[0], color[1], color[2], 1.0)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def add_mesh_object(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, parent: bpy.types.Object | None = None) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def build_profile_loft(
    rings: Sequence[Tuple[float, float, float, float, float, float]],
    sides: int = 8,
    cap_ends: bool = True,
) -> bmesh.types.BMesh:
    """Loft a series of (cx, cy, cz, rx, ry, rot_y_rad) elliptical armor rings."""
    bm = bmesh.new()
    loop_verts: List[List[bmesh.types.BMVert]] = []
    for cx, cy, cz, rx, ry, tilt in rings:
        ring_v: List[bmesh.types.BMVert] = []
        cos_t, sin_t = math.cos(tilt), math.sin(tilt)
        for s in range(sides):
            ang = 2.0 * math.pi * s / sides
            lx = rx * math.cos(ang)
            ly = ry * math.sin(ang)
            # Tilt ring along XZ if needed for armor flares
            wx = cx + lx * cos_t
            wz = cz + lx * sin_t
            wy = cy + ly
            ring_v.append(bm.verts.new((wx, wy, wz)))
        loop_verts.append(ring_v)

    for i in range(len(loop_verts) - 1):
        r0, r1 = loop_verts[i], loop_verts[i + 1]
        for s in range(sides):
            ns = (s + 1) % sides
            bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))

    if cap_ends and loop_verts:
        bm.faces.new(list(reversed(loop_verts[0])))
        bm.faces.new(loop_verts[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def build_polygon_prism(points_xz: Sequence[Tuple[float, float]], half_y: float) -> bmesh.types.BMesh:
    """Extrude a sharp 2D XZ silhouette polygon into 3D depth."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -half_y, z)) for x, z in points_xz]
    back = [bm.verts.new((x, half_y, z)) for x, z in points_xz]
    n = len(points_xz)
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((front[i], front[ni], back[ni], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm


def make_pivot(name: str, loc: Tuple[float, float, float], parent: bpy.types.Object | None = None) -> bpy.types.Object:
    empty = bpy.data.objects.new(name, None)
    empty.empty_display_size = 0.1
    empty.location = loc
    bpy.context.collection.objects.link(empty)
    if parent is not None:
        empty.parent = parent
    return empty


def build_shadow_warrior(accent: Tuple[float, float, float]) -> Tuple[Dict[str, bpy.types.Object], List[bpy.types.Object]]:
    mat_armor = make_armor_silhouette_material("PitchArmor", accent, rim_boost=0.55)
    mat_dark_cloth = make_armor_silhouette_material("DarkCloth", accent, rim_boost=0.28)
    mat_eye_glow = make_emissive_material("EyeGlow", (0.75 + 0.25 * accent[0], 0.85 + 0.15 * accent[1], 1.0), 2.2)
    mat_scarf_glow = make_emissive_material("ScarfGlow", accent, 1.35)
    mat_edge_glow = make_emissive_material("BladeEdgeGlow", (0.35 + 0.65 * accent[0], 0.45 + 0.55 * accent[1], 0.6 + 0.4 * accent[2]), 1.6)

    rig: Dict[str, bpy.types.Object] = {}
    meshes: List[bpy.types.Object] = []

    root = make_pivot("Root", (0.0, 0.0, 0.0))
    pelvis = make_pivot("Pelvis", (0.0, 0.0, 0.82), root)
    chest = make_pivot("Chest", (0.02, 0.0, 0.12), pelvis)
    head = make_pivot("Head", (0.03, 0.0, 0.46), chest)

    rig.update({"root": root, "pelvis": pelvis, "chest": chest, "head": head})

    # Torso: athletic V-taper armor
    torso_bm = build_profile_loft(
        [
            (0.0, 0.0, -0.04, 0.14, 0.10, 0.0),
            (0.01, 0.0, 0.14, 0.13, 0.09, 0.0),
            (0.03, 0.0, 0.34, 0.24, 0.15, 0.05),
            (0.02, 0.0, 0.45, 0.19, 0.13, 0.0),
        ],
        sides=10,
    )
    meshes.append(add_mesh_object("TorsoMesh", torso_bm, mat_armor, chest))

    # Armored waist tassets / warrior belt skirt (gives heroic flare like LoS1 sprite)
    tasset_front = build_polygon_prism(
        [(-0.08, 0.04), (0.14, 0.05), (0.28, -0.26), (0.08, -0.32), (-0.12, -0.14)], 0.08
    )
    tasset_back = build_polygon_prism(
        [(0.06, 0.03), (-0.18, 0.02), (-0.40, -0.34), (-0.15, -0.36), (0.02, -0.12)], 0.085
    )
    meshes.append(add_mesh_object("TassetFront", tasset_front, mat_dark_cloth, pelvis))
    meshes.append(add_mesh_object("TassetBack", tasset_back, mat_dark_cloth, pelvis))

    # Helmet / sculpted head + swept warrior crest horns
    helm_bm = build_profile_loft(
        [
            (0.0, 0.0, -0.02, 0.11, 0.09, 0.0),
            (0.02, 0.0, 0.08, 0.15, 0.13, -0.05),
            (0.01, 0.0, 0.20, 0.16, 0.13, -0.08),
            (-0.02, 0.0, 0.28, 0.10, 0.09, -0.12),
        ],
        sides=10,
    )
    meshes.append(add_mesh_object("HelmMesh", helm_bm, mat_armor, head))

    crest_bm = build_polygon_prism(
        [(-0.02, 0.24), (-0.28, 0.42), (-0.18, 0.26), (-0.42, 0.30), (-0.12, 0.12), (0.08, 0.22)],
        0.03,
    )
    meshes.append(add_mesh_object("HelmCrest", crest_bm, mat_armor, head))

    # Glowing sharp slanted warrior eyes (front-facing cheek plane)
    for idx, y_off in enumerate((-0.115, -0.070)):
        eye_bm = build_polygon_prism(
            [(0.07, 0.125), (0.205, 0.175), (0.165, 0.10)], 0.018
        )
        eye_obj = add_mesh_object(f"EyeGlow_{idx}", eye_bm, mat_eye_glow, head)
        eye_obj.location = (0.012 * idx, y_off, 0.0)
        meshes.append(eye_obj)

    # Flowing 4-segment glowing neck scarf
    scarf_parent = chest
    for i in range(4):
        s_piv = make_pivot(f"Scarf_{i+1}", (-0.10 if i == 0 else -0.25, -0.02 if i == 0 else 0.0, 0.40 if i == 0 else -0.01), scarf_parent)
        rig[f"scarf_{i+1}"] = s_piv
        seg_w = 0.27
        seg_h = 0.085 - i * 0.014
        s_bm = build_polygon_prism(
            [(0.02, seg_h * 0.5), (-seg_w, seg_h * 0.42), (-seg_w * 1.06, -seg_h * 0.45), (0.02, -seg_h * 0.38)],
            0.035,
        )
        meshes.append(add_mesh_object(f"ScarfSeg_{i+1}", s_bm, mat_scarf_glow, s_piv))
        scarf_parent = s_piv

    # Helper to attach tapered armor arms & heavy shoulder pauldrons
    def build_arm(side: str, y_off: float, x_off: float) -> Tuple[bpy.types.Object, bpy.types.Object]:
        sh = make_pivot(f"Shoulder_{side}", (x_off, y_off, 0.39), chest)
        pauldron_bm = build_polygon_prism(
            [(-0.14, 0.02), (-0.22, 0.17), (0.04, 0.20), (0.20, 0.08), (0.10, -0.04)], 0.095
        )
        meshes.append(add_mesh_object(f"Pauldron_{side}", pauldron_bm, mat_armor, sh))

        # Accent gem line on front pauldron
        gem_bm = build_polygon_prism([(-0.04, 0.06), (0.08, 0.10), (0.02, 0.02)], 0.018)
        gem_obj = add_mesh_object(f"PauldronGem_{side}", gem_bm, mat_scarf_glow, sh)
        gem_obj.location = (0.0, -0.092 if y_off < 0 else 0.092, 0.02)
        meshes.append(gem_obj)

        upper_bm = build_profile_loft(
            [(0.0, 0.0, 0.0, 0.085, 0.075, 0.0), (0.0, 0.0, -0.28, 0.068, 0.062, 0.0)], sides=8
        )
        meshes.append(add_mesh_object(f"UpperArm_{side}", upper_bm, mat_armor, sh))

        elbow = make_pivot(f"Elbow_{side}", (0.0, 0.0, -0.28), sh)
        gauntlet_bm = build_profile_loft(
            [
                (0.0, 0.0, 0.0, 0.072, 0.065, 0.0),
                (0.02, 0.0, -0.15, 0.092, 0.078, 0.0),
                (0.01, 0.0, -0.30, 0.075, 0.065, 0.0),
            ],
            sides=8,
        )
        meshes.append(add_mesh_object(f"Gauntlet_{side}", gauntlet_bm, mat_armor, elbow))
        return sh, elbow

    sh_f, el_f = build_arm("F", -0.18, 0.05)
    sh_b, el_b = build_arm("B", 0.18, -0.03)
    rig.update({"sh_f": sh_f, "el_f": el_f, "sh_b": sh_b, "el_b": el_b})

    # Heroic Heavy Greatblade in front hand
    hand_sword = make_pivot("SwordPivot", (0.02, 0.0, -0.29), el_f)
    rig["sword"] = hand_sword

    hilt_bm = build_polygon_prism([(-0.04, -0.16), (0.04, -0.16), (0.03, 0.12), (-0.03, 0.12)], 0.028)
    guard_bm = build_polygon_prism([(-0.15, 0.06), (0.17, 0.09), (0.12, 0.17), (-0.11, 0.14)], 0.045)
    blade_core_bm = build_polygon_prism(
        [(-0.07, 0.15), (0.08, 0.15), (0.13, 0.85), (0.16, 1.24), (0.0, 1.46), (-0.10, 1.05), (-0.08, 0.55)],
        0.022,
    )
    blade_edge_bm = build_polygon_prism(
        [(0.07, 0.18), (0.11, 0.18), (0.16, 0.86), (0.19, 1.25), (0.02, 1.49), (0.0, 1.44), (0.13, 1.22)],
        0.012,
    )
    meshes.append(add_mesh_object("SwordHilt", hilt_bm, mat_armor, hand_sword))
    meshes.append(add_mesh_object("SwordGuard", guard_bm, mat_armor, hand_sword))
    meshes.append(add_mesh_object("SwordBlade", blade_core_bm, mat_armor, hand_sword))
    meshes.append(add_mesh_object("SwordEdgeGlow", blade_edge_bm, mat_edge_glow, hand_sword))

    # Armored Legs (thighs + winged greaves)
    def build_leg(side: str, y_off: float, x_off: float) -> Tuple[bpy.types.Object, bpy.types.Object]:
        hip = make_pivot(f"Hip_{side}", (x_off, y_off, 0.0), pelvis)
        thigh_bm = build_profile_loft(
            [(0.0, 0.0, 0.0, 0.095, 0.085, 0.0), (0.02, 0.0, -0.39, 0.075, 0.070, 0.0)], sides=8
        )
        meshes.append(add_mesh_object(f"Thigh_{side}", thigh_bm, mat_armor, hip))

        knee = make_pivot(f"Knee_{side}", (0.02, 0.0, -0.39), hip)
        greave_bm = build_profile_loft(
            [
                (0.03, 0.0, 0.03, 0.085, 0.075, 0.15),
                (0.0, 0.0, -0.18, 0.080, 0.072, 0.0),
                (0.01, 0.0, -0.39, 0.068, 0.065, 0.0),
            ],
            sides=8,
        )
        foot_bm = build_polygon_prism(
            [(-0.09, -0.35), (0.21, -0.36), (0.25, -0.43), (-0.11, -0.43)], 0.068
        )
        meshes.append(add_mesh_object(f"Greave_{side}", greave_bm, mat_armor, knee))
        meshes.append(add_mesh_object(f"Boot_{side}", foot_bm, mat_armor, knee))
        return hip, knee

    hip_f, knee_f = build_leg("F", -0.11, 0.04)
    hip_b, knee_b = build_leg("B", 0.11, -0.04)
    rig.update({"hip_f": hip_f, "knee_f": knee_f, "hip_b": hip_b, "knee_b": knee_b})

    return rig, meshes


def build_slash_crescent_object(
    name: str,
    start_deg: float,
    end_deg: float,
    r_inner: float,
    r_outer: float,
    center_xz: Tuple[float, float],
    mat_outer: bpy.types.Material,
    mat_core: bpy.types.Material,
    spark_seeds: Sequence[Tuple[float, float, float]],
) -> List[bpy.types.Object]:
    """Create a tapered glowing 2D crescent blade arc + flying energy shards."""
    objs: List[bpy.types.Object] = []
    segs = 28

    def make_arc(r0: float, r1_max: float, y_plane: float, obj_name: str, mat: bpy.types.Material) -> bpy.types.Object:
        bm = bmesh.new()
        in_verts: List[bmesh.types.BMVert] = []
        out_verts: List[bmesh.types.BMVert] = []
        for i in range(segs + 1):
            t = i / segs
            # Outer arc stays at r1_max; inner arc pulls inward smoothly for razor-sharp tips with zero crossover
            taper = (math.sin(math.pi * t) ** 0.78) * (0.35 + 0.65 * t)
            ang = math.radians(start_deg + (end_deg - start_deg) * t)
            thickness = (r1_max - r0) * taper
            ro = r1_max
            ri = r1_max - max(0.004, thickness)
            ca, sa = math.cos(ang), math.sin(ang)
            in_verts.append(bm.verts.new((center_xz[0] + ca * ri, y_plane, center_xz[1] + sa * ri)))
            out_verts.append(bm.verts.new((center_xz[0] + ca * ro, y_plane, center_xz[1] + sa * ro)))
        for i in range(segs):
            bm.faces.new((in_verts[i], out_verts[i], out_verts[i + 1], in_verts[i + 1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return add_mesh_object(obj_name, bm, mat)

    objs.append(make_arc(r_inner, r_outer, -0.25, f"{name}_Outer", mat_outer))
    core_in = r_inner + (r_outer - r_inner) * 0.65
    objs.append(make_arc(core_in, r_outer * 0.992, -0.27, f"{name}_Core", mat_core))

    # Sharp kinetic spark shards
    bm_shards = bmesh.new()
    for s_ang_deg, s_rad, s_size in spark_seeds:
        ang = math.radians(s_ang_deg)
        cx = center_xz[0] + math.cos(ang) * s_rad
        cz = center_xz[1] + math.sin(ang) * s_rad
        tx, tz = -math.sin(ang), math.cos(ang)
        nx, nz = math.cos(ang), math.sin(ang)
        v1 = bm_shards.verts.new((cx + tx * s_size * 1.4, -0.28, cz + tz * s_size * 1.4))
        v2 = bm_shards.verts.new((cx - tx * s_size * 1.2 + nx * s_size * 0.3, -0.28, cz - tz * s_size * 1.2 + nz * s_size * 0.3))
        v3 = bm_shards.verts.new((cx - tx * s_size * 0.8 - nx * s_size * 0.35, -0.28, cz - tz * s_size * 0.8 - nz * s_size * 0.35))
        bm_shards.faces.new((v1, v2, v3))
    bmesh.ops.recalc_face_normals(bm_shards, faces=bm_shards.faces)
    objs.append(add_mesh_object(f"{name}_Shards", bm_shards, mat_core))
    return objs


def pose_warrior(rig: Dict[str, bpy.types.Object], anim: str, step: int, total: int) -> None:
    """Apply clean, dynamic combat key-poses in Y-up-to-Z Euler degrees."""
    t = step / max(1, total - 1)
    # Default neutral fighting stance
    rot: Dict[str, Tuple[float, float, float]] = {
        "root": (0, 0, 0),
        "pelvis": (0, 8, 0),
        "chest": (0, 12, -8),
        "head": (0, -6, 6),
        "sh_f": (12, -32, -8),
        "el_f": (0, -48, 0),
        "sword": (0, -18, 0),
        "sh_b": (-14, 34, 8),
        "el_b": (0, -52, 0),
        "hip_f": (0, -28, 0),
        "knee_f": (0, 32, 0),
        "hip_b": (0, 26, 0),
        "knee_b": (0, 18, 0),
        "scarf_1": (0, -10, 0),
        "scarf_2": (0, -6, 0),
        "scarf_3": (0, 4, 0),
        "scarf_4": (0, 8, 0),
    }
    root_loc = (0.0, 0.0, 0.0)

    if anim == "stand":
        wave = math.sin(t * 2.0 * math.pi)
        wave2 = math.cos(t * 2.0 * math.pi)
        root_loc = (0.0, 0.0, -0.02 * (0.5 + 0.5 * wave))
        rot["chest"] = (0, 11 + 3.0 * wave, -8)
        rot["head"] = (0, -6 - 2.0 * wave, 6)
        rot["sh_f"] = (12, -34 + 4.0 * wave, -8)
        rot["el_f"] = (0, -48 - 4.0 * wave, 0)
        rot["sword"] = (0, -20 + 5.0 * wave2, 0)
        rot["scarf_1"] = (0, -12 + 8.0 * wave, 0)
        rot["scarf_2"] = (0, -6 + 11.0 * wave2, 0)
        rot["scarf_3"] = (0, 4 - 14.0 * wave, 0)
        rot["scarf_4"] = (0, 8 - 16.0 * wave2, 0)
    elif anim == "attack":
        # 8-frame kinetic heavy cleave: Windup (0..1) -> Lunge Cleave (2..4) -> Impact Follow-through (5..6) -> Recover (7)
        keyframes = [
            # 0: Windup coil back, heavy blade raised high behind head
            {"loc": (-0.16, 0, -0.05), "pelvis": (0, -10, 0), "chest": (0, -18, 12), "head": (0, 14, -8),
             "sh_f": (-8, -148, -10), "el_f": (0, -32, 0), "sword": (0, -28, 0), "sh_b": (10, -45, 0),
             "hip_f": (0, -15, 0), "knee_f": (0, 28, 0), "hip_b": (0, 32, 0), "knee_b": (0, 24, 0),
             "s1": -25, "s2": -18, "s3": -10, "s4": 12},
            # 1: Apex coil before burst
            {"loc": (-0.22, 0, -0.08), "pelvis": (0, -14, 0), "chest": (0, -24, 15), "head": (0, 18, -10),
             "sh_f": (-10, -162, -12), "el_f": (0, -22, 0), "sword": (0, -32, 0), "sh_b": (14, -55, 0),
             "hip_f": (0, -12, 0), "knee_f": (0, 36, 0), "hip_b": (0, 36, 0), "knee_b": (0, 26, 0),
             "s1": -32, "s2": -22, "s3": -12, "s4": 18},
            # 2: Forward explosive lunge + high diagonal cleave start
            {"loc": (0.14, 0, 0.03), "pelvis": (0, 16, 0), "chest": (0, 22, -12), "head": (0, -14, 8),
             "sh_f": (10, -96, -8), "el_f": (0, -10, 0), "sword": (0, 14, 0), "sh_b": (-18, 62, 10),
             "hip_f": (0, -48, 0), "knee_f": (0, 52, 0), "hip_b": (0, 44, 0), "knee_b": (0, 12, 0),
             "s1": -28, "s2": -10, "s3": 8, "s4": 12},
            # 3: Mid-slash peak horizontal-downward arc extension
            {"loc": (0.28, 0, -0.02), "pelvis": (0, 22, 0), "chest": (0, 32, -16), "head": (0, -20, 10),
             "sh_f": (14, -46, -4), "el_f": (0, -4, 0), "sword": (0, 38, 0), "sh_b": (-20, 74, 12),
             "hip_f": (0, -56, 0), "knee_f": (0, 62, 0), "hip_b": (0, 50, 0), "knee_b": (0, 10, 0),
             "s1": -36, "s2": -12, "s3": 6, "s4": 14},
            # 4: Deep follow-through cleave near ground
            {"loc": (0.32, 0, -0.08), "pelvis": (0, 26, 0), "chest": (0, 38, -18), "head": (0, -24, 12),
             "sh_f": (14, -12, 0), "el_f": (0, -6, 0), "sword": (0, 58, 0), "sh_b": (-22, 82, 14),
             "hip_f": (0, -58, 0), "knee_f": (0, 66, 0), "hip_b": (0, 52, 0), "knee_b": (0, 12, 0),
             "s1": -42, "s2": -10, "s3": 8, "s4": 10},
            # 5: Impact hold (weight sunk forward)
            {"loc": (0.28, 0, -0.09), "pelvis": (0, 24, 0), "chest": (0, 34, -14), "head": (0, -20, 10),
             "sh_f": (12, -2, 0), "el_f": (0, -10, 0), "sword": (0, 64, 0), "sh_b": (-18, 76, 12),
             "hip_f": (0, -52, 0), "knee_f": (0, 58, 0), "hip_b": (0, 48, 0), "knee_b": (0, 14, 0),
             "s1": -38, "s2": -8, "s3": 4, "s4": 8},
            # 6: Pull-back recovery begins
            {"loc": (0.14, 0, -0.04), "pelvis": (0, 16, 0), "chest": (0, 20, -10), "head": (0, -12, 8),
             "sh_f": (12, -18, -5), "el_f": (0, -28, 0), "sword": (0, 24, 0), "sh_b": (-16, 52, 8),
             "hip_f": (0, -38, 0), "knee_f": (0, 42, 0), "hip_b": (0, 36, 0), "knee_b": (0, 16, 0),
             "s1": 0, "s2": -6, "s3": -14, "s4": -10},
            # 7: Settling back to fighting guard
            {"loc": (0.04, 0, -0.01), "pelvis": (0, 10, 0), "chest": (0, 13, -8), "head": (0, -7, 6),
             "sh_f": (12, -28, -8), "el_f": (0, -44, 0), "sword": (0, -10, 0), "sh_b": (-14, 38, 8),
             "hip_f": (0, -30, 0), "knee_f": (0, 34, 0), "hip_b": (0, 28, 0), "knee_b": (0, 18, 0),
             "s1": -8, "s2": -8, "s3": 2, "s4": 6},
        ]
        kf = keyframes[min(step, len(keyframes) - 1)]
        root_loc = kf["loc"]
        rot.update({
            "pelvis": kf["pelvis"], "chest": kf["chest"], "head": kf["head"],
            "sh_f": kf["sh_f"], "el_f": kf["el_f"], "sword": kf["sword"],
            "sh_b": kf["sh_b"], "hip_f": kf["hip_f"], "knee_f": kf["knee_f"],
            "hip_b": kf["hip_b"], "knee_b": kf["knee_b"],
            "scarf_1": (0, kf["s1"], 0), "scarf_2": (0, kf["s2"], 0),
            "scarf_3": (0, kf["s3"], 0), "scarf_4": (0, kf["s4"], 0),
        })

    rig["root"].location = root_loc
    for key, degs in rot.items():
        if key in rig:
            rig[key].rotation_euler = Euler(tuple(math.radians(a) for a in degs), "XYZ")


def setup_camera_and_render(frame_size: int, samples: int) -> bpy.types.Object:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.max_bounces = 2
    scene.cycles.diffuse_bounces = 0
    scene.cycles.glossy_bounces = 0
    scene.cycles.transmission_bounces = 0
    scene.render.film_transparent = True
    scene.render.resolution_x = frame_size
    scene.render.resolution_y = frame_size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    # Pitch dark background light so only emissive & LayerWeight shaders contribute cleanly
    world = bpy.data.worlds.new("SilhouetteWorld")
    if not world.use_nodes:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.0, 0.0, 0.0, 1.0)
        bg.inputs["Strength"].default_value = 0.0
    scene.world = world

    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 3.15
    cam = bpy.data.objects.new("OrthoCam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = Vector((0.36, -8.0, 1.18))
    target = Vector((0.18, 0.0, 1.08))
    direction = target - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    return cam


def pack_frames_blender(
    entries: List[Dict[str, object]],
    sheet_out: Path,
    json_out: Path,
    res_texture_path: str,
    frame_size: int,
) -> None:
    """Assemble rendered frame PNGs into an AtlasAnimator sheet using Blender's built-in image API."""
    cols = max(1, math.ceil(math.sqrt(len(entries))))
    rows = max(1, math.ceil(len(entries) / cols))
    sheet_w = cols * frame_size
    sheet_h = rows * frame_size

    buf = [0.0] * (sheet_w * sheet_h * 4)
    frames_meta: Dict[str, Dict[str, object]] = {}

    for idx, item in enumerate(entries):
        frame_name = str(item["name"])
        src_path = str(item["path"])
        col = idx % cols
        row = idx // cols
        x_json = col * frame_size
        y_json = row * frame_size

        src_img = bpy.data.images.load(src_path, check_existing=False)
        src_pixels = list(src_img.pixels[:])
        bpy.data.images.remove(src_img)

        # Blender stores pixels bottom-to-top, while PNG / Godot Rect2 counts top-to-bottom.
        dst_y_base = (rows - 1 - row) * frame_size
        row_stride_src = frame_size * 4
        row_stride_dst = sheet_w * 4
        for py_y in range(frame_size):
            src_off = py_y * row_stride_src
            dst_off = (dst_y_base + py_y) * row_stride_dst + x_json * 4
            buf[dst_off : dst_off + row_stride_src] = src_pixels[src_off : src_off + row_stride_src]

        frames_meta[frame_name] = {
            "region": [float(x_json), float(y_json), float(frame_size), float(frame_size)],
            "offset": item.get("offset", [0.0, 0.0]),
            "rotated": False,
        }

    sheet_out.parent.mkdir(parents=True, exist_ok=True)
    json_out.parent.mkdir(parents=True, exist_ok=True)

    sheet_img = bpy.data.images.new(f"Sheet_{sheet_out.stem}", width=sheet_w, height=sheet_h, alpha=True)
    sheet_img.colorspace_settings.name = "sRGB"
    sheet_img.pixels.foreach_set(buf)
    sheet_img.filepath_raw = str(sheet_out)
    sheet_img.file_format = "PNG"
    sheet_img.save()
    bpy.data.images.remove(sheet_img)

    atlas_doc = {
        "texture": res_texture_path,
        "frames": frames_meta,
    }
    json_out.write_text(json.dumps(atlas_doc, indent=2) + "\n", encoding="utf-8")


def render_hero(args: argparse.Namespace) -> None:
    clear_scene()
    accent = hex_to_linear_rgb(args.accent_hex)
    setup_camera_and_render(args.frame_size, args.samples)
    rig, hero_meshes = build_shadow_warrior(accent)

    mat_slash_outer = make_emissive_material("SlashOuter", accent, 1.45)
    mat_slash_core = make_emissive_material(
        "SlashCore",
        (0.72 + 0.28 * accent[0], 0.88 + 0.12 * accent[1], 1.0),
        1.9,
    )

    slash_configs: Dict[str, Tuple[float, float, float, float, Tuple[float, float], List[Tuple[float, float, float]]]] = {
        "attack_02": (24.0, 118.0, 0.68, 1.42, (0.10, 0.98), [(42.0, 1.38, 0.065), (78.0, 1.44, 0.08), (104.0, 1.36, 0.055)]),
        "attack_03": (-30.0, 92.0, 0.64, 1.46, (0.16, 0.96), [(-20.0, 1.42, 0.085), (14.0, 1.48, 0.095), (50.0, 1.44, 0.07), (80.0, 1.36, 0.055)]),
        "attack_04": (-56.0, 50.0, 0.68, 1.44, (0.18, 0.92), [(-44.0, 1.44, 0.085), (-14.0, 1.46, 0.08), (24.0, 1.38, 0.06)]),
        "attack_05": (-62.0, 18.0, 0.78, 1.36, (0.20, 0.90), [(-48.0, 1.38, 0.07), (-18.0, 1.34, 0.055)]),
        "attack_06": (-52.0, -6.0, 0.90, 1.24, (0.18, 0.88), [(-38.0, 1.28, 0.055)]),
    }
    slash_groups: Dict[str, List[bpy.types.Object]] = {}
    for fname, (a0, a1, ri, ro, center, sparks) in slash_configs.items():
        objs = build_slash_crescent_object(f"VFX_{fname}", a0, a1, ri, ro, center, mat_slash_outer, mat_slash_core, sparks)
        for o in objs:
            o.hide_render = True
        slash_groups[fname] = objs

    raw_out = Path(args.out_dir)
    out_dir = raw_out if raw_out.is_absolute() else (SCRIPT_DIR.parents[1] / raw_out).resolve()
    assets_dir = out_dir / "assets" / "original_heroes"
    atlases_dir = out_dir / "data" / "atlases"
    assets_dir.mkdir(parents=True, exist_ok=True)
    atlases_dir.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory() as tmp_str:
        tmp_dir = Path(tmp_str)
        role_manifest: List[Dict[str, object]] = []
        effup_manifest: List[Dict[str, object]] = []

        # Pass 1: Dark Armored Silhouette Role Frames (stand_00..07, attack_00..07)
        for anim in ("stand", "attack"):
            for step in range(8):
                frame_name = f"{anim}_{step:02d}"
                pose_warrior(rig, anim, step, 8)
                bpy.context.view_layer.update()
                out_png = tmp_dir / f"role_{frame_name}.png"
                bpy.context.scene.render.filepath = str(out_png)
                bpy.ops.render.render(write_still=True)
                role_manifest.append({"name": frame_name, "path": str(out_png), "offset": [0.0, 0.0]})

        # Pass 2: Synchronized Additive Blade Slash VFX (attack_02..06)
        for m in hero_meshes:
            m.hide_render = True
        for fname, objs in slash_groups.items():
            for o in objs:
                o.hide_render = False
            bpy.context.view_layer.update()
            out_png = tmp_dir / f"effup_{fname}.png"
            bpy.context.scene.render.filepath = str(out_png)
            bpy.ops.render.render(write_still=True)
            effup_manifest.append({"name": fname, "path": str(out_png), "offset": [0.0, 0.0]})
            for o in objs:
                o.hide_render = True

        pack_frames_blender(
            entries=role_manifest,
            sheet_out=assets_dir / f"{args.hero_id}_role.png",
            json_out=atlases_dir / f"{args.hero_id}_role.json",
            res_texture_path=f"res://assets/original_heroes/{args.hero_id}_role.png",
            frame_size=args.frame_size,
        )
        pack_frames_blender(
            entries=effup_manifest,
            sheet_out=assets_dir / f"{args.hero_id}_effup.png",
            json_out=atlases_dir / f"{args.hero_id}_effup.json",
            res_texture_path=f"res://assets/original_heroes/{args.hero_id}_effup.png",
            frame_size=args.frame_size,
        )


def main() -> int:
    args = parse_args()
    render_hero(args)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
