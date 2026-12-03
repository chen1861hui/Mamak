from pathlib import Path
import json
import math
import os
import re
import struct
import sys
import zlib

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

WORK = Path(os.environ["LOCALAPPDATA"]) / "Temp" / "mamak-mpfb"
ASSETS = WORK / "assets"
OUT = Path.cwd() / "game" / "people"
METRICS_OUT = Path.cwd() / "tools" / "people" / "metrics.json"

repo = bpy.context.preferences.extensions.repos.new(
    name="Mamak MPFB",
    module="mamak_mpfb",
    custom_directory=str(WORK / "mpfb2-2.0.18" / "src"),
)
repo.use_custom_directory = True
import addon_utils  # noqa: E402

addon_utils.enable("bl_ext.mamak_mpfb.mpfb", default_set=True)
from bl_ext.mamak_mpfb.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.mamak_mpfb.mpfb.services.locationservice import LocationService  # noqa: E402
from bl_ext.mamak_mpfb.mpfb.services.targetservice import TargetService  # noqa: E402

TARGETS_ROOT = Path(LocationService.get_mpfb_data("targets"))

# Canonical atlas slots (shared by all 7 variants so Godot shaders know skin/eye/cloth/shoe/hair/brow regions):
# Blender UV has v=0 at bottom; Godot UV has v=0 at top (v_godot = 1 - v_blender).
# Opaque 2048x2048:
#   slot 0: (0,    0, 1024) -> Skin        (Godot u:[0.00, 0.50], v:[0.50, 1.00])
#   slot 1: (1024, 0,  512) -> Eyes        (Godot u:[0.50, 0.75], v:[0.75, 1.00])
#   slot 2: (1536, 0,  512) -> Top / Suit  (Godot u:[0.75, 1.00], v:[0.75, 1.00]) -- shirt mask lives here
#   slot 3: (1024, 512,512) -> Bottoms     (Godot u:[0.50, 0.75], v:[0.50, 0.75])
#   slot 4: (1536, 512,512) -> Shoes       (Godot u:[0.75, 1.00], v:[0.50, 0.75])
OPAQUE_SLOTS = {
    "skin": (0, 0, 1024),
    "eye": (1024, 0, 512),
    "top": (1536, 0, 512),
    "bottom": (1024, 512, 512),
    "shoes": (1536, 512, 512),
}

# Cutout 2048x1024:
#   slot 0: (0,    0, 1024) -> Hair        (Godot u:[0.00, 0.50], v:[0.00, 1.00])
#   slot 1: (1024, 0,  512) -> Eyebrows    (Godot u:[0.50, 0.75], v:[0.50, 1.00])
#   slot 2: (1536, 0,  512) -> Lashes/Stache (Godot u:[0.75, 1.00], v:[0.50, 1.00])
ALPHA_SLOTS = {
    "hair": (0, 0, 1024),
    "brow": (1024, 0, 512),
    "detail": (1536, 0, 512),
}


def activate(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)


def reset_scene():
    for obj in list(bpy.data.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    for img in list(bpy.data.images):
        bpy.data.images.remove(img)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)


def set_face_smoothing(obj):
    for face in obj.data.polygons:
        face.use_smooth = True


def apply_targets(body, targets):
    for rel_path, weight in targets:
        full_path = TARGETS_ROOT / rel_path
        if not full_path.exists():
            print("MISSING TARGET:", full_path, flush=True)
            continue
        TargetService.load_target(body, str(full_path), weight=weight)
    if body.data.shape_keys:
        activate(body)
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)


def cut_mesh(obj, discard):
    if obj.data.shape_keys:
        activate(obj)
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    drop = [face for face in bm.faces if discard(face)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    loose = [vert for vert in bm.verts if not vert.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def hide_body(body, delete_names, cfg, arm_cut):
    visible = body.vertex_groups["body"].index
    masks = {g.index: g.name for g in body.vertex_groups if g.name in delete_names}
    arm_groups = {
        g.index
        for g in body.vertex_groups
        if any(g.name.startswith(p) for p in ("upperarm_", "lowerarm_", "hand_", "thumb_", "index_", "middle_", "ring_", "pinky_"))
    }
    two_piece = cfg["outfit"] in ("polo_pants",)
    female_suit = cfg["outfit"] in ("female_casual", "auntie_casual")
    short_sleeve_suit = cfg["outfit"] in ("older_casual", "office_casual")
    male_tee_jeans = cfg["outfit"] in ("tee_jeans",)
    # Measure torso/hip half-width strictly excluding arms (never fingertips!)
    hip_half_x = 0.285 if cfg["weight"] > 0.75 else 0.232

    bm = bmesh.new()
    bm.from_mesh(body.data)
    weights = bm.verts.layers.deform.active

    def is_arm_vert(v):
        return any(g in v[weights] and v[weights][g] > 0.20 for g in arm_groups)

    def hidden(face):
        if not all(visible in v[weights] for v in face.verts):
            return True

        def covered(v):
            x, y, z = v.co
            arm_v = is_arm_vert(v)
            if not arm_v:
                if two_piece and (
                    (abs(x) < hip_half_x and 0.14 < z < 0.96)
                    or (abs(x) < hip_half_x * 0.84 and 0.96 <= z < 1.28)
                ):
                    return True
                if (female_suit or male_tee_jeans) and abs(x) < 0.19 and 0.66 < z < 1.05:
                    return True
            for group in masks:
                if group not in v[weights]:
                    continue
                if short_sleeve_suit and masks[group].endswith("casualsuit03") and arm_cut(v.co) > -0.018:
                    continue
                return True
            return False

        return all(covered(v) for v in face.verts)

    drop = [face for face in bm.faces if hidden(face)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    loose = [vert for vert in bm.verts if not vert.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(body.data)
    bm.free()
    for mod in list(body.modifiers):
        if mod.type == "MASK":
            body.modifiers.remove(mod)
    body.data.update()


def asset(body, kind, slug, texture=None):
    path = ASSETS / kind / slug
    definition = next(path.glob("*.mhclo"))
    obj = HumanService.add_mhclo_asset(
        str(definition),
        body,
        asset_type=kind.capitalize(),
        subdiv_levels=0,
        material_type="SKIP",
        import_subrig=False,
        import_weights=False,
    )
    obj.name = slug
    if texture is None:
        material = next(path.glob("*.mhmat"))
        m = re.search(r"(?m)^diffuseTexture\s+(.+)$", material.read_text(encoding="utf-8", errors="ignore"))
        texture = path / m.group(1).strip()
    return obj, texture


def texture_pixels(path, n):
    img = bpy.data.images.load(str(path), check_existing=False)
    img.scale(n, n)
    data = np.empty(n * n * 4, dtype=np.float32)
    img.pixels.foreach_get(data)
    bpy.data.images.remove(img)
    return data.reshape(n, n, 4)


def dilate_alpha(alpha, radius=2):
    out = alpha.copy()
    for dy in range(-radius, radius + 1):
        for dx in range(-radius, radius + 1):
            if dx * dx + dy * dy <= radius * radius + 1:
                shifted = np.roll(np.roll(alpha, dy, axis=0), dx, axis=1)
                out = np.maximum(out, shifted)
    return out


def blur_2d(arr, passes=2):
    out = arr.copy()
    for _ in range(passes):
        out = (
            out * 0.25
            + np.roll(out, 1, axis=0) * 0.125
            + np.roll(out, -1, axis=0) * 0.125
            + np.roll(out, 1, axis=1) * 0.125
            + np.roll(out, -1, axis=1) * 0.125
            + np.roll(np.roll(out, 1, axis=0), 1, axis=1) * 0.0625
            + np.roll(np.roll(out, 1, axis=0), -1, axis=1) * 0.0625
            + np.roll(np.roll(out, -1, axis=0), 1, axis=1) * 0.0625
            + np.roll(np.roll(out, -1, axis=0), -1, axis=1) * 0.0625
        )
    return out


def bleed_transparent_rgb(pixels, iterations=8):
    """Propagate nearby opaque hair/brow color into transparent pixels to prevent mipmap fringes."""
    out = pixels.copy()
    a = out[:, :, 3]
    valid = a > 0.20
    if not valid.any():
        return out
    rgb = out[:, :, :3].copy()
    mean_col = rgb[valid].mean(axis=0)
    rgb[~valid] = mean_col
    known = valid.copy()
    for _ in range(iterations):
        acc = np.zeros_like(rgb)
        cnt = np.zeros(known.shape, dtype=np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)):
            sk = np.roll(np.roll(known, dy, axis=0), dx, axis=1)
            sr = np.roll(np.roll(rgb, dy, axis=0), dx, axis=1)
            acc += sr * sk[:, :, None]
            cnt += sk.astype(np.float32)
        fill = (~known) & (cnt > 0)
        if not fill.any():
            break
        rgb[fill] = acc[fill] / cnt[fill, None]
        known |= fill
    out[:, :, :3] = rgb
    return out


def deterministic_grain(h, w, seed=17):
    rng = np.random.default_rng(seed)
    fine = rng.normal(0.0, 1.0, (h, w)).astype(np.float32)
    med = blur_2d(fine, passes=3)
    coarse = blur_2d(med, passes=6)
    return fine * 0.45 + med * 0.35 + coarse * 0.20


def enhance_face_skin(pixels, skin_ref, hair_root_col, hairline_u=0.778, age_factor=0.3, stubble=0.0, seed=11):
    """Add organic facial blood-flow undertones, micro-pore texture, eyelid/brow AO, and natural hairline root blend."""
    h, w, _ = pixels.shape
    yy, xx = np.indices((h, w))
    u = xx / float(w)
    # NOTE: Blender image row 0 is UV v=0 (bottom). MakeHuman face is centered horizontally at v=0.50!
    v = yy / float(h)

    rgb = pixels[:, :, :3].copy()

    # 1. Soften harsh built-in scalp stubble, then blend a natural feathered hair-root shadow behind the hairline
    head_zone = (u > 0.60) & (u < 0.87) & (v > 0.10) & (v < 0.90)
    face_core = (u > hairline_u) & (v > 0.36) & (v < 0.64)
    ear1 = ((u - 0.84) / 0.048) ** 2 + ((v - 0.34) / 0.048) ** 2 < 1.0
    ear2 = ((u - 0.84) / 0.048) ** 2 + ((v - 0.66) / 0.048) ** 2 < 1.0
    scalp_clear = head_zone & (~face_core) & (~ear1) & (~ear2)
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    ref_lum = float(skin_ref @ np.array([0.299, 0.587, 0.114]))
    darkness = np.clip((ref_lum - lum) / max(0.05, ref_lum * 0.52), 0.0, 1.0)
    clear_blend = np.where(scalp_clear, darkness * 0.72, 0.0)[:, :, None]
    rgb = rgb * (1.0 - clear_blend) + skin_ref[None, None, :] * clear_blend

    # Natural feathered root shadow behind the hairline (eliminates bright plastic forehead peeking under hair parts!)
    grain = deterministic_grain(h, w, seed=seed)
    root_t = np.clip((hairline_u + 0.008 - u) / 0.026, 0.0, 1.0)
    # Keep ears clean and feather smoothly near temples
    temple_fade = np.clip((np.abs(v - 0.50) - 0.11) / 0.12, 0.0, 1.0)
    root_w = root_t * (1.0 - 0.45 * temple_fade) * (~ear1) * (~ear2) * head_zone
    root_w = np.clip(root_w * (0.58 + 0.12 * grain), 0.0, 0.68)[:, :, None]
    rgb = rgb * (1.0 - root_w) + hair_root_col[None, None, :] * root_w

    # 2. Subtle anatomical hemoglobin warmth (cheeks, nose tip/bridge, ears) — kills flat mannequin look!
    cheek_l = np.exp(-(((u - 0.874) / 0.028) ** 2 + ((v - 0.428) / 0.036) ** 2))
    cheek_r = np.exp(-(((u - 0.874) / 0.028) ** 2 + ((v - 0.572) / 0.036) ** 2))
    nose = np.exp(-(((u - 0.870) / 0.022) ** 2 + ((v - 0.500) / 0.018) ** 2))
    ears = (
        np.exp(-(((u - 0.840) / 0.026) ** 2 + ((v - 0.340) / 0.026) ** 2))
        + np.exp(-(((u - 0.840) / 0.026) ** 2 + ((v - 0.660) / 0.026) ** 2))
    )
    blush = np.clip(cheek_l * 0.55 + cheek_r * 0.55 + nose * 0.48 + ears * 0.40, 0.0, 1.0)[:, :, None]
    rgb *= 1.0 + blush * np.array([0.055, -0.022, -0.032], dtype=np.float32)

    # 3. Soft eyelid crease & lash-line AO (grounds eyeballs inside sockets!)
    eye_l = np.exp(-(((u - 0.835) / 0.011) ** 2 + ((v - 0.457) / 0.017) ** 2))
    eye_r = np.exp(-(((u - 0.835) / 0.011) ** 2 + ((v - 0.543) / 0.017) ** 2))
    lid_ao = np.clip(eye_l + eye_r, 0.0, 1.0)[:, :, None]
    rgb *= 1.0 - lid_ao * np.array([0.10, 0.14, 0.16], dtype=np.float32)

    # 4. Very subtle brow-bone skin shadow directly under eyebrows (integrates eyebrow cards seamlessly!)
    brow_l = np.exp(-(((u - 0.816) / 0.0085) ** 2 + ((v - 0.454) / 0.024) ** 2))
    brow_r = np.exp(-(((u - 0.816) / 0.0085) ** 2 + ((v - 0.546) / 0.024) ** 2))
    brow_ao = np.clip(brow_l + brow_r, 0.0, 1.0)[:, :, None]
    rgb *= 1.0 - brow_ao * np.array([0.075, 0.095, 0.105], dtype=np.float32)

    # 5. Subtle lip warmth & natural tone (never chalky pale plastic lips)
    lip = np.exp(-(((u - 0.908) / 0.011) ** 2 + ((v - 0.500) / 0.021) ** 2))[:, :, None]
    rgb *= 1.0 + lip * np.array([0.05, -0.055, -0.065], dtype=np.float32)

    # 6. Optional subtle 5-o'clock jaw/chin stubble (for heavy uncle realism)
    if stubble > 0.0:
        jaw = np.exp(-(((u - 0.928) / 0.034) ** 2 + ((v - 0.500) / 0.068) ** 2))
        upper_lip = np.exp(-(((u - 0.892) / 0.010) ** 2 + ((v - 0.500) / 0.028) ** 2))
        st_mask = np.clip(jaw * 0.85 + upper_lip * 0.60, 0.0, 1.0)
        st_noise = np.clip(0.55 + 0.45 * grain, 0.15, 1.0)
        st_w = (st_mask * st_noise * stubble)[:, :, None]
        rgb *= 1.0 - st_w * np.array([0.24, 0.27, 0.25], dtype=np.float32)

    # 7. Organic epidermal pore & micro-pigment variation across skin
    pore_amp = 0.019 + 0.014 * age_factor
    rgb *= 1.0 + (grain * pore_amp)[:, :, None] * np.array([0.92, 1.04, 1.08], dtype=np.float32)

    pixels[:, :, :3] = np.clip(rgb, 0.0, 1.0)
    return pixels


def process_eye_texture(pixels):
    """Crisp dark-brown Malaysian iris, limbal ring, natural sclera warmth, and upper-eyelid occlusion."""
    h, w, _ = pixels.shape
    out = pixels.copy()
    rgb = pixels[:, :, :3]
    lum = rgb @ np.array([0.299, 0.587, 0.114])
    yy, xx = np.indices((h, w))

    centers = []
    for (y0, y1, x0, x1) in (
        (int(h * 0.10), int(h * 0.50), int(w * 0.10), int(w * 0.50)),
        (int(h * 0.50), int(h * 0.90), int(w * 0.50), int(w * 0.90)),
    ):
        sub = lum[y0:y1, x0:x1]
        dark = sub < 0.06
        if dark.any():
            ys, xs = np.where(dark)
            centers.append((x0 + float(np.mean(xs)), y0 + float(np.mean(ys))))

    # Gentle iris enlargement for warm realistic gaze
    scale = 1.15
    for cx, cy in centers:
        dx = xx - cx
        dy = yy - cy
        dist = np.sqrt(dx * dx + dy * dy)
        r_max = h * 0.24
        mask = dist < r_max
        t = np.clip(dist / r_max, 0.0, 1.0)
        factor = (1.0 / scale) * (1.0 - t ** 3) + 1.0 * (t ** 3)
        sx = np.clip(np.round(cx + dx * factor).astype(np.int32), 0, w - 1)
        sy = np.clip(np.round(cy + dy * factor).astype(np.int32), 0, h - 1)
        out[mask] = pixels[sy[mask], sx[mask]]

    orgb = out[:, :, :3]
    olum = orgb @ np.array([0.299, 0.587, 0.114])
    is_sclera = np.clip((olum - 0.28) / 0.18, 0.0, 1.0)[:, :, None]
    # Natural moist sclera (slightly off-white warm ivory, never harsh synthetic paper white)
    sclera_col = np.clip(orgb * np.array([1.04, 1.06, 1.08]) + np.array([0.04, 0.045, 0.05]), 0.0, 0.87)
    # Rich warm dark-brown iris with enhanced radial fiber contrast
    iris_col = np.clip((orgb ** 1.12) * np.array([0.82, 0.68, 0.58]), 0.0, 1.0)
    out[:, :, :3] = iris_col * (1.0 - is_sclera) + sclera_col * is_sclera

    for cx, cy in centers:
        dx = xx - cx
        dy = yy - cy
        dist = np.sqrt(dx * dx + dy * dy)
        # Crisp dark limbal ring around the outer edge of the iris
        r_limbus = h * 0.072
        limbus = np.exp(-((dist - r_limbus) / (h * 0.011)) ** 2) * 0.52
        out[:, :, :3] *= (1.0 - limbus)[:, :, None]

        # Upper-eyelid ambient occlusion shadow across top of eyeball (huge for killing doll stare!)
        upper = np.clip((dy - h * 0.012) / (h * 0.085), 0.0, 1.0)
        near_eye = np.exp(-(dist / (h * 0.20)) ** 2)
        lid_shadow = upper * near_eye * 0.34
        out[:, :, :3] *= (1.0 - lid_shadow)[:, :, None]

        # Very subtle ambient fill catchlight (real dynamic catchlights come from Godot clearcoat specular!)
        lx = cx - h * 0.020
        ly = cy + h * 0.022
        d2 = (xx - lx) ** 2 + (yy - ly) ** 2
        spot = np.exp(-d2 / (2.0 * (h * 0.0065) ** 2)) * 0.22
        out[:, :, :3] = np.clip(out[:, :, :3] + spot[:, :, None], 0.0, 1.0)

    return out


def enhance_hair_pixels(pixels, mode):
    """Rich multi-tone hair strand color + preserved smooth alpha + fine hairline wisp breakup."""
    rgb = pixels[:, :, :3]
    alpha = pixels[:, :, 3].copy()
    lum = rgb @ np.array([0.24, 0.61, 0.15])
    h, w = lum.shape
    a_mask = alpha > 0.12

    if mode == "regular_hair":
        s_raw = np.clip(rgb[:, :, 0] * 0.70 + rgb[:, :, 1] * 0.25 + rgb[:, :, 2] * 0.05, 0.0, 1.0)
        lo = np.percentile(s_raw[a_mask], 5) if a_mask.any() else 0.0
        hi = np.percentile(s_raw[a_mask], 96) if a_mask.any() else 1.0
        s = np.clip((s_raw - lo) / max(0.08, hi - lo), 0.0, 1.0)
        # Preserve visible strand depth & subtle warm brown-black micro-streaks
        rgb[:] = np.clip((0.018 + (s ** 1.15) * 0.105)[:, :, None] * [1.08, 0.96, 0.86], 0.0, 1.0)
        # Break up overly smooth border alpha into fine vertical strand wisps at the hairline!
        rng = np.random.default_rng(41)
        strand_cols = rng.normal(0.0, 1.0, (1, w)).astype(np.float32)
        strand_cols = (strand_cols + np.roll(strand_cols, 1, axis=1) * 0.5) / 1.5
        edge = (alpha > 0.04) & (alpha < 0.88)
        alpha = np.where(edge, np.clip(alpha + strand_cols * 0.22 * (1.0 - np.abs(alpha - 0.45) * 1.8), 0.0, 1.0), alpha)
        pixels[:, :, 3] = alpha
    elif mode == "black_hair":
        lo = np.percentile(lum[a_mask], 4) if a_mask.any() else 0.0
        hi = np.percentile(lum[a_mask], 96) if a_mask.any() else 1.0
        s = np.clip((lum - lo) / max(0.08, hi - lo), 0.0, 1.0)
        rgb[:] = np.clip((0.018 + (s ** 1.12) * 0.118)[:, :, None] * [1.10, 0.96, 0.85], 0.0, 1.0)
        # Keep fine feathery tips cleanly readable under alpha-to-coverage
        pixels[:, :, 3] = np.clip((alpha ** 0.86) * 1.06, 0.0, 1.0)
    elif mode == "dark_chestnut_hair":
        lo = np.percentile(lum[a_mask], 4) if a_mask.any() else 0.0
        hi = np.percentile(lum[a_mask], 96) if a_mask.any() else 1.0
        s = np.clip((lum - lo) / max(0.08, hi - lo), 0.0, 1.0)
        rgb[:] = np.clip((0.022 + (s ** 1.10) * 0.125)[:, :, None] * [1.16, 0.95, 0.80], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((alpha ** 0.88) * 1.05, 0.0, 1.0)
    elif mode == "salt_pepper_dark":
        # Heavy uncle / auntie: predominantly dark natural hair with realistic scattered silver strands
        lo = np.percentile(lum[a_mask], 5) if a_mask.any() else 0.0
        hi = np.percentile(lum[a_mask], 96) if a_mask.any() else 1.0
        s = np.clip((lum - lo) / max(0.08, hi - lo), 0.0, 1.0)
        silver = np.clip((s - 0.68) / 0.32, 0.0, 1.0) ** 1.4
        base = (0.025 + s * 0.11)[:, :, None] * np.array([1.06, 0.98, 0.92], dtype=np.float32)
        grey = (0.28 + s * 0.24)[:, :, None] * np.array([0.96, 0.97, 1.00], dtype=np.float32)
        rgb[:] = np.clip(base * (1.0 - silver[:, :, None] * 0.72) + grey * (silver[:, :, None] * 0.72), 0.0, 1.0)
        pixels[:, :, 3] = np.clip((alpha ** 0.88) * 1.06, 0.0, 1.0)
    elif mode == "auntie_greying_hair":
        # Malaysian auntie dark hair with fine vertical silver-grey strands (de-glaring baked horizontal highlight bands).
        # Remove horizontal row-level baked specular stripes while preserving crisp vertical strand structure.
        row_sums = (lum * a_mask).sum(axis=1, keepdims=True)
        row_cnts = np.maximum(1.0, a_mask.sum(axis=1, keepdims=True))
        row_mean = row_sums / row_cnts
        global_mean = float(lum[a_mask].mean()) if a_mask.any() else 0.45
        flat_lum = lum - (row_mean - global_mean) * 0.88
        lo = np.percentile(flat_lum[a_mask], 5) if a_mask.any() else 0.0
        hi = np.percentile(flat_lum[a_mask], 95) if a_mask.any() else 1.0
        s = np.clip((flat_lum - lo) / max(0.06, hi - lo), 0.0, 1.0)
        # Fine vertical silver-grey streaks running along strand direction (V), concentrated lightly near temples/part
        rng = np.random.default_rng(73)
        col_noise = rng.normal(0.0, 1.0, (1, w)).astype(np.float32)
        col_noise = (
            col_noise * 0.45
            + np.roll(col_noise, 1, axis=1) * 0.275
            + np.roll(col_noise, -1, axis=1) * 0.275
        )
        # Combine vertical strand columns with fine high-frequency strand variation
        strand_sig = np.clip(0.55 * s + 0.45 * np.clip(col_noise * 0.42 + 0.50, 0.0, 1.0), 0.0, 1.0)
        silver = np.clip((strand_sig - 0.67) / 0.28, 0.0, 1.0) ** 1.55
        base = (0.020 + (s ** 1.15) * 0.072)[:, :, None] * np.array([1.06, 0.96, 0.88], dtype=np.float32)
        grey = (0.24 + s * 0.22)[:, :, None] * np.array([0.97, 0.98, 1.01], dtype=np.float32)
        rgb[:] = np.clip(base * (1.0 - silver[:, :, None] * 0.72) + grey * (silver[:, :, None] * 0.72), 0.0, 1.0)
        # Keep feathered wispy hairline edges crisp without solid helmet border
        pixels[:, :, 3] = np.clip((alpha ** 0.90) * 1.04, 0.0, 1.0)
    elif mode == "grey_hair":
        lo = np.percentile(lum[a_mask], 5) if a_mask.any() else 0.0
        hi = np.percentile(lum[a_mask], 96) if a_mask.any() else 1.0
        s = np.clip((lum - lo) / max(0.08, hi - lo), 0.0, 1.0)
        salt_pepper = np.clip(0.08 + (s ** 1.28) * 0.44, 0.0, 1.0)
        rgb[:] = np.clip(salt_pepper[:, :, None] * [0.97, 0.98, 1.01], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((alpha ** 0.90) * 1.04, 0.0, 1.0)

    return bleed_transparent_rgb(pixels, iterations=10)


def enhance_brow_pixels(pixels, mode):
    """Preserve fine individual feathered eyebrow hairs — NEVER stamp solid dark blocks!"""
    rgb = pixels[:, :, :3]
    alpha = pixels[:, :, 3].copy()
    lum = rgb @ np.array([0.24, 0.61, 0.15])
    # Boost fine-hair separation by gently sharpening alpha contrast while keeping feathered edges
    local = blur_2d(alpha, passes=2)
    detail = np.clip(alpha + (alpha - local) * 0.65, 0.0, 1.0)
    # Taper inner & outer brow alpha softly so ends feather realistically into forehead skin
    h, w = alpha.shape
    u = np.linspace(0.0, 1.0, w, dtype=np.float32)[None, :]
    edge_soft = np.clip(np.minimum(u / 0.12, (1.0 - u) / 0.12), 0.35, 1.0)

    if mode == "brow_dark":
        rgb[:] = np.clip((0.038 + lum * 0.13)[:, :, None] * [1.08, 0.96, 0.86], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((detail ** 0.95) * 0.88 * edge_soft, 0.0, 0.92)
    elif mode == "brow_soft":
        rgb[:] = np.clip((0.055 + lum * 0.17)[:, :, None] * [1.10, 0.96, 0.84], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((detail ** 0.98) * 0.76 * edge_soft, 0.0, 0.84)
    elif mode == "brow_auntie":
        rgb[:] = np.clip((0.085 + lum * 0.22)[:, :, None] * [1.06, 0.96, 0.90], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((detail ** 1.02) * 0.70 * edge_soft, 0.0, 0.78)
    elif mode == "brow_grey":
        rgb[:] = np.clip((0.20 + lum * 0.34)[:, :, None] * [0.98, 0.98, 1.00], 0.0, 1.0)
        pixels[:, :, 3] = np.clip((detail ** 1.02) * 0.72 * edge_soft, 0.0, 0.80)
    elif mode == "lash_dark":
        rgb[:] = np.clip((0.025 + lum * 0.08)[:, :, None] * [1.04, 0.96, 0.90], 0.0, 1.0)
        pixels[:, :, 3] = np.clip(alpha * 0.88, 0.0, 0.95)
    elif mode == "moustache":
        a_thick = dilate_alpha(alpha, radius=3)
        feathered = np.clip(a_thick * 0.62 + detail * 0.55, 0.0, 0.94)
        pixels[:, :, 3] = feathered
        rgb[:] = np.clip((0.020 + lum * 0.075)[:, :, None] * [1.06, 0.97, 0.88], 0.0, 1.0)

    return bleed_transparent_rgb(pixels, iterations=8)


def tint_pixels(pixels, mode, extra=None):
    """Returns (pixels, optional_shirt_bool_mask_in_tile_space)."""
    extra = extra or {}
    rgb = pixels[:, :, :3]
    lum = rgb @ np.array([0.24, 0.61, 0.15])
    shirt_mask = None

    if mode in ("regular_hair", "black_hair", "dark_chestnut_hair", "salt_pepper_dark", "auntie_greying_hair", "grey_hair"):
        return enhance_hair_pixels(pixels, mode), None
    if mode in ("brow_dark", "brow_soft", "brow_auntie", "brow_grey", "lash_dark", "moustache"):
        return enhance_brow_pixels(pixels, mode), None

    if mode == "eye":
        return process_eye_texture(pixels), None

    # --- SKINS ---
    if mode == "skin_indian":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        desat = rgb * 0.72 + gray * 0.28
        brown = (desat ** 1.46) * np.array([0.62, 0.54, 0.47]) + np.array([0.014, 0.009, 0.005])
        rgb[:] = np.clip(brown, 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.40, 0.25, 0.17], dtype=np.float32),
            np.array([0.08, 0.055, 0.04], dtype=np.float32),
            hairline_u=0.778,
            age_factor=0.48,
            seed=101,
        )
    elif mode == "skin_chinese_young":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        warm = (rgb * 0.90 + gray * 0.10) ** 1.06
        rgb[:] = np.clip(warm * np.array([0.95, 0.89, 0.80]) + np.array([0.018, 0.011, 0.005]), 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.67, 0.50, 0.39], dtype=np.float32),
            np.array([0.11, 0.08, 0.06], dtype=np.float32),
            hairline_u=0.782,
            age_factor=0.18,
            seed=102,
        )
    elif mode == "skin_chinese_old":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        soft = (rgb * 0.78 + gray * 0.22) ** 0.98
        rgb[:] = np.clip(soft * np.array([0.94, 0.89, 0.82]) + np.array([0.018, 0.014, 0.008]), 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.66, 0.50, 0.38], dtype=np.float32),
            np.array([0.36, 0.34, 0.33], dtype=np.float32),
            hairline_u=0.760,
            age_factor=0.82,
            seed=103,
        )
    elif mode == "skin_malay_young":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        warm = (rgb * 0.84 + gray * 0.16) ** 1.24
        rgb[:] = np.clip(warm * np.array([0.82, 0.74, 0.63]) + np.array([0.015, 0.010, 0.006]), 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.55, 0.38, 0.26], dtype=np.float32),
            np.array([0.08, 0.06, 0.045], dtype=np.float32),
            hairline_u=0.778,
            age_factor=0.22,
            seed=104,
        )
    elif mode == "skin_malay_uncle":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        desat = rgb * 0.78 + gray * 0.22
        tan = (desat ** 1.34) * np.array([0.74, 0.65, 0.55]) + np.array([0.016, 0.010, 0.006])
        rgb[:] = np.clip(tan, 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.48, 0.32, 0.22], dtype=np.float32),
            np.array([0.11, 0.085, 0.07], dtype=np.float32),
            hairline_u=0.774,
            age_factor=0.65,
            stubble=0.40,
            seed=105,
        )
    elif mode == "skin_auntie":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        soft = (rgb * 0.84 + gray * 0.16) ** 0.96
        rgb[:] = np.clip(soft * np.array([0.99, 0.92, 0.84]) + np.array([0.020, 0.014, 0.008]), 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.62, 0.46, 0.36], dtype=np.float32),
            np.array([0.18, 0.15, 0.14], dtype=np.float32),
            hairline_u=0.776,
            age_factor=0.72,
            seed=106,
        )
    elif mode == "skin_office_malay":
        gray = (rgb @ np.array([0.299, 0.587, 0.114]))[:, :, None]
        warm = (rgb * 0.82 + gray * 0.18) ** 1.18
        rgb[:] = np.clip(warm * np.array([0.86, 0.79, 0.69]) + np.array([0.016, 0.011, 0.006]), 0.0, 1.0)
        pixels = enhance_face_skin(
            pixels,
            np.array([0.58, 0.41, 0.29], dtype=np.float32),
            np.array([0.09, 0.07, 0.055], dtype=np.float32),
            hairline_u=0.778,
            age_factor=0.34,
            seed=107,
        )

    # --- OUTFITS ---
    elif mode == "polo_teal":
        np.clip((0.78 + (lum - np.median(lum)) * 0.92)[:, :, None] * [0.25, 0.51, 0.48], 0, 1, out=rgb)
        shirt_mask = np.ones(lum.shape, dtype=bool)
    elif mode == "polo_ochre":
        np.clip((0.78 + (lum - np.median(lum)) * 0.92)[:, :, None] * [0.62, 0.49, 0.31], 0, 1, out=rgb)
        shirt_mask = np.ones(lum.shape, dtype=bool)
    elif mode == "wool_khaki":
        np.clip((0.29 + (lum - np.median(lum)) * 0.47)[:, :, None] * [1.12, 1.02, 0.87], 0, 1, out=rgb)
    elif mode == "wool_charcoal":
        np.clip((0.21 + (lum - np.median(lum)) * 0.42)[:, :, None] * [0.96, 0.98, 1.06], 0, 1, out=rgb)
    elif mode == "female_outfit":
        yy, xx = np.indices(lum.shape)
        shirt = yy > lum.shape[0] * 0.55
        shirt |= (xx > lum.shape[0] * 0.756) & (yy > lum.shape[0] * 0.129) & (yy < lum.shape[0] * 0.44)
        consistent = rgb[:, :, 2] - rgb[:, :, 0] > 0.12
        fabric = np.where(consistent, lum, 0.31)
        ux, vy = xx / lum.shape[0], yy / lum.shape[0]
        crest = ((ux - 0.81) / 0.117) ** 2 + ((vy - 0.77) / 0.126) ** 2
        blend = np.clip((1.0 - crest) * 4.0, 0.0, 1.0)
        fabric = fabric * (1.0 - blend) + 0.31 * blend
        reddish = (0.82 + (fabric - 0.31) * 0.46)[:, :, None] * [0.65, 0.34, 0.30]
        rgb[shirt] = reddish[shirt]
        shirt_mask = shirt
    elif mode == "auntie_outfit":
        yy, xx = np.indices(lum.shape)
        shirt = yy > lum.shape[0] * 0.55
        shirt |= (xx > lum.shape[0] * 0.756) & (yy > lum.shape[0] * 0.129) & (yy < lum.shape[0] * 0.44)
        consistent = rgb[:, :, 2] - rgb[:, :, 0] > 0.12
        fabric = np.where(consistent, lum, 0.31)
        ux, vy = xx / lum.shape[0], yy / lum.shape[0]
        crest = ((ux - 0.81) / 0.117) ** 2 + ((vy - 0.77) / 0.126) ** 2
        blend = np.clip((1.0 - crest) * 4.0, 0.0, 1.0)
        fabric = fabric * (1.0 - blend) + 0.31 * blend
        blouse = np.clip((0.78 + (fabric - 0.31) * 0.48)[:, :, None] * [0.56, 0.44, 0.50], 0.0, 1.0)
        # Recolor denim jeans into comfortable dark espresso-charcoal auntie trousers
        pants = np.clip((0.20 + (lum - 0.28) * 0.36)[:, :, None] * [1.04, 0.96, 0.94], 0.0, 1.0)
        rgb[:] = np.where(shirt[:, :, None], blouse, pants)
        shirt_mask = shirt
    elif mode == "older_outfit":
        blue = rgb[:, :, 2] > rgb[:, :, 0] + 0.045
        slacks = (0.36 + (lum - 0.33) * 0.33)[:, :, None] * [1.09, 1.02, 0.88]
        stripes = (0.60 + (lum - 0.16) * 0.46)[:, :, None] * [0.46, 0.64, 0.70]
        rgb[:] = np.where(blue[:, :, None], slacks, stripes)
        shirt_mask = (~blue) & (lum > 0.03)
    elif mode == "office_outfit":
        # Same clean button-up mesh as male_casualsuit03, but solid crisp oxford sky-slate shirt + charcoal slacks
        blue = rgb[:, :, 2] > rgb[:, :, 0] + 0.045
        slacks = np.clip((0.20 + (lum - 0.33) * 0.30)[:, :, None] * [0.95, 0.98, 1.05], 0.0, 1.0)
        smooth_lum = blur_2d(lum, passes=4)
        oxford = np.clip((0.76 + (smooth_lum - 0.24) * 0.42)[:, :, None] * [0.68, 0.77, 0.85], 0.0, 1.0)
        rgb[:] = np.where(blue[:, :, None], slacks, oxford)
        shirt_mask = (~blue) & (lum > 0.03)
    elif mode == "tee_jeans_outfit":
        # male_casualsuit06: top half (v_blender > 0.56) is white tee with MakeHuman logo; bottom half is denim jeans
        h, w = lum.shape
        yy, xx = np.indices((h, w))
        shirt = yy > int(h * 0.555)
        # Strip orange/grey MakeHuman logo cleanly by clamping colored or sharp dark pixels inside the white tee
        chroma = rgb.max(axis=2) - rgb.min(axis=2)
        logo = shirt & ((chroma > 0.035) | (lum < 0.72))
        clean_lum = np.where(logo, 0.83, lum)
        clean_lum = blur_2d(clean_lum, passes=2)
        tee = np.clip((0.72 + (clean_lum - 0.82) * 1.15)[:, :, None] * [0.45, 0.56, 0.54], 0.0, 1.0)
        # Slightly deeper natural Malaysian denim wash
        jeans = np.clip((rgb ** 1.14) * np.array([0.84, 0.87, 0.92]), 0.0, 1.0)
        rgb[:] = np.where(shirt[:, :, None], tee, jeans)
        shirt_mask = shirt
    elif mode == "sandals":
        np.clip((0.15 + lum * 0.26)[:, :, None] * [1.13, 1.02, 0.86], 0, 1, out=rgb)
    elif mode == "shoes_dark_flat":
        np.clip((0.14 + lum * 0.22)[:, :, None] * [1.05, 0.96, 0.92], 0, 1, out=rgb)

    return pixels, shirt_mask


def write_gray_png(path, arr_u8):
    """Write a compact 8-bit grayscale PNG using Python stdlib (no PIL needed)."""
    h, w = arr_u8.shape
    raw = b"".join(b"\x00" + arr_u8[y].tobytes() for y in range(h))

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 0, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
    Path(path).write_bytes(png)


def rasterize_shirt_mask(name, shirt_obj, shirt_bool_tile, tile_rect):
    """Rasterize exact 1024x1024 shirt mask PNG (top-origin image space) for Godot shirt_tint.gdshader."""
    size = 1024
    mask_arr = np.zeros((size, size), dtype=np.uint8)

    # Pure-NumPy exact UV triangle rasterizer (Blender v=0 bottom -> PNG y=0 top)
    mesh = shirt_obj.data
    mesh.calc_loop_triangles()
    uv_layer = mesh.uv_layers.active.data
    for tri in mesh.loop_triangles:
        u0, v0 = uv_layer[tri.loops[0]].uv
        u1, v1 = uv_layer[tri.loops[1]].uv
        u2, v2 = uv_layer[tri.loops[2]].uv
        x0, y0 = u0 * (size - 1), (1.0 - v0) * (size - 1)
        x1, y1 = u1 * (size - 1), (1.0 - v1) * (size - 1)
        x2, y2 = u2 * (size - 1), (1.0 - v2) * (size - 1)
        xmin = max(0, int(math.floor(min(x0, x1, x2))))
        xmax = min(size - 1, int(math.ceil(max(x0, x1, x2))))
        ymin = max(0, int(math.floor(min(y0, y1, y2))))
        ymax = min(size - 1, int(math.ceil(max(y0, y1, y2))))
        if xmax < xmin or ymax < ymin:
            continue
        area = (x1 - x0) * (y2 - y0) - (y1 - y0) * (x2 - x0)
        if abs(area) < 1e-6:
            mask_arr[ymin : ymax + 1, xmin : xmax + 1] = 255
            continue
        yy, xx = np.mgrid[ymin : ymax + 1, xmin : xmax + 1]
        px = xx.astype(np.float32) + 0.5
        py = yy.astype(np.float32) + 0.5
        w0 = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
        w1 = (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)
        w2 = (x0 - x2) * (py - y2) - (y0 - y2) * (px - x2)
        if area > 0:
            inside = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        else:
            inside = (w0 <= 1e-4) & (w1 <= 1e-4) & (w2 <= 1e-4)
        mask_arr[ymin : ymax + 1, xmin : xmax + 1][inside] = 255

    # If the object is a combined casualsuit (shirt + pants in same mesh), intersect with the exact shirt pixel mask
    if shirt_bool_tile is not None and not shirt_bool_tile.all():
        x, y, n = tile_rect
        pad = 8
        full_bool = np.zeros((2048, 2048), dtype=np.uint8)
        tile_u8 = (dilate_alpha(shirt_bool_tile.astype(np.float32), radius=3) > 0.5).astype(np.uint8) * 255
        full_bool[y : y + n, x : x + n] = np.pad(tile_u8, ((pad, pad), (pad, pad)), mode="edge")
        # Flip vertically for PNG top-origin and downsample 2048 -> 1024 via max pooling
        top_origin = full_bool[::-1, :]
        tile_mask_1024 = top_origin.reshape(size, 2, size, 2).max(axis=(1, 3))
        mask_arr = np.where((mask_arr > 127) & (tile_mask_1024 > 127), 255, 0).astype(np.uint8)

    # Dilate by 2 pixels so mipmapping never leaks untinted seams at UV island borders
    dilated = (dilate_alpha(mask_arr.astype(np.float32) / 255.0, radius=2) > 0.5).astype(np.uint8) * 255
    out_path = OUT / f"{name}_shirt_mask.png"
    write_gray_png(out_path, dilated)
    return out_path


def atlas(rig, parts, alpha, name):
    width = 2048
    height = 1024 if alpha else 2048
    pixels = np.zeros((height, width, 4), dtype=np.float32) if alpha else np.ones((height, width, 4), dtype=np.float32)
    if alpha:
        pixels[:, :, :3] = 0.04
        pixels[:, :, 3] = 0.0
    slots = ALPHA_SLOTS if alpha else OPAQUE_SLOTS
    img_name = rig.name + (" Cutout" if alpha else " Opaque")
    img = bpy.data.images.new(img_name, width=width, height=height, alpha=alpha)
    mat = bpy.data.materials.new("Hair and Brows" if alpha else "Character")
    mat.use_nodes = True
    mat.use_backface_culling = False
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = 0.55 if alpha else 0.62
    if "Specular IOR Level" in shader.inputs:
        shader.inputs["Specular IOR Level"].default_value = 0.35 if alpha else 0.42
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = img
    mat.node_tree.links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    if alpha:
        # Preserve FULL continuous feathered alpha channel (no hard binary GREATER_THAN cutoff!)
        mat.surface_render_method = "DITHERED"
        mat.node_tree.links.new(tex.outputs["Alpha"], shader.inputs["Alpha"])

    shirt_info = None
    for slot_name, obj, texture, mode in parts:
        x, y, n = slots[slot_name]
        pad = 8
        tile, shirt_bool = tint_pixels(texture_pixels(texture, n - 2 * pad), mode)
        pixels[y : y + n, x : x + n] = np.pad(tile, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
        uv_data = obj.data.uv_layers.active.data
        for loop in uv_data:
            u, v = loop.uv
            u = max(0.0, min(1.0, u))
            v = max(0.0, min(1.0, v))
            loop.uv = (
                (x + pad + u * (n - 2 * pad)) / width,
                (y + pad + v * (n - 2 * pad)) / height,
            )
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        set_face_smoothing(obj)
        if not alpha and slot_name == "top":
            shirt_info = (obj, shirt_bool, (x, y, n))

    if shirt_info is not None:
        rasterize_shirt_mask(name, shirt_info[0], shirt_info[1], shirt_info[2])

    img.pixels.foreach_set(pixels.reshape(-1))
    img.update()
    img.pack()

    objs = [part[1] for part in parts]
    activate(objs[0])
    for obj in objs[1:]:
        obj.select_set(True)
    bpy.ops.object.join()
    joined = bpy.context.object
    joined.name = "Hair and Brows" if alpha else "Body and Outfit"
    return joined


def rest_human(rig):
    for bone in rig.pose.bones:
        bone.location = (0, 0, 0)
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = Quaternion()


def set_bone_world_quat(rig, bone_name, quat):
    bpy.context.view_layer.update()
    bone = rig.pose.bones[bone_name]
    bone.matrix = Matrix.Translation(bone.head) @ quat.to_matrix().to_4x4()
    bpy.context.view_layer.update()


def rotate_bone_world(rig, bone_name, axis, radians):
    bpy.context.view_layer.update()
    bone = rig.pose.bones[bone_name]
    q = Quaternion(axis, radians) @ bone.matrix.to_quaternion()
    bone.matrix = Matrix.Translation(bone.head) @ q.to_matrix().to_4x4()
    bpy.context.view_layer.update()


def curl_fingers(rig, amount=0.26):
    for side in ("l", "r"):
        for finger in ("index", "middle", "ring", "pinky"):
            for seg, mult in (("01", 0.75), ("02", 1.0), ("03", 0.85)):
                b = rig.pose.bones.get(f"{finger}_{seg}_{side}")
                if b:
                    b.rotation_quaternion = Quaternion((1, 0, 0), amount * mult)
        th1 = rig.pose.bones.get(f"thumb_02_{side}")
        if th1:
            th1.rotation_quaternion = Quaternion((0, 0, 1), (0.20 if side == "l" else -0.20) * (amount / 0.26))


def compute_mpfb_rest_elbow_bend(rig):
    u = rig.data.bones["upperarm_l"]
    l = rig.data.bones["lowerarm_l"]
    du = (u.tail_local - u.head_local).normalized()
    dl = (l.tail_local - l.head_local).normalized()
    return math.acos(max(-1.0, min(1.0, du.dot(dl))))


def set_elbow_bend(rig, side, target_bend_rad, rest_bend_rad):
    b = rig.pose.bones["lowerarm_" + side]
    b.rotation_quaternion = Quaternion((1, 0, 0), target_bend_rad - rest_bend_rad)
    bpy.context.view_layer.update()


def write_animation(rig, name, frames, evaluator):
    rig.animation_data_create()
    action = bpy.data.actions.new(name)
    rig.animation_data.action = action
    for frame in frames:
        rest_human(rig)
        evaluator(frame)
        for bone in rig.pose.bones:
            if bone.name != "Root":
                bone.keyframe_insert(data_path="rotation_quaternion", frame=frame, group=bone.name)
        rig.pose.bones["Root"].keyframe_insert(data_path="location", frame=frame, group="Root")
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 1, action).name = name
    track.mute = True


def fit_polo_and_trousers(polo, trousers, is_heavy=False):
    """Remove detached hem strip in Polo_t-shirt.obj and cleanly fit polo over trousers for medium and heavy builds."""
    bm = bmesh.new()
    bm.from_mesh(polo.data)
    visited = set()
    comps = []
    for f in bm.faces:
        if f in visited:
            continue
        stack = [f]
        comp = []
        while stack:
            cur = stack.pop()
            if cur in visited:
                continue
            visited.add(cur)
            comp.append(cur)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf not in visited:
                        stack.append(nf)
        min_z = min(v.co.z for fc in comp for v in fc.verts)
        max_z = max(v.co.z for fc in comp for v in fc.verts)
        comps.append((len(comp), min_z, max_z, comp))
    drop_faces = []
    for count, min_z, max_z, comp in comps:
        if count < 400 and max_z < 0.98:
            drop_faces.extend(comp)
    if drop_faces:
        bmesh.ops.delete(bm, geom=drop_faces, context="FACES")
        loose = [v for v in bm.verts if not v.link_faces]
        bmesh.ops.delete(bm, geom=loose, context="VERTS")
    bm.to_mesh(polo.data)
    bm.free()
    polo.data.update()

    polo_hem = min(v.co.z for v in polo.data.vertices)
    cut_mesh(trousers, lambda f: f.calc_center_median().z > polo_hem + 0.075)
    top = max(v.co.z for v in trousers.data.vertices)
    for v in trousers.data.vertices:
        if v.co.z > polo_hem - 0.03:
            t = max(0.0, min(1.0, (v.co.z - (polo_hem - 0.03)) / max(0.02, top - (polo_hem - 0.03))))
            v.co.x *= 1.0 - 0.09 * t
            v.co.y = (v.co.y + 0.015) * (1.0 - 0.13 * t) - 0.015

    x_lim = 0.34 if is_heavy else 0.27
    extra_y = 0.014 if is_heavy else 0.010
    extra_open = 0.024 if is_heavy else 0.020
    for v in polo.data.vertices:
        x, y, z = v.co
        if abs(x) < x_lim and z < 1.40:
            c = min(1.0, max(0.0, (1.40 - z) / 0.20))
            opening = min(1.0, max(0.0, (polo_hem + 0.18 - z) / 0.18))
            v.co.y -= (extra_y * c + extra_open * opening) if y < -0.04 else -(0.008 * c + 0.016 * opening)
            v.co.x *= 1.0 + 0.025 * c + 0.048 * opening

    activate(polo)
    smooth = polo.modifiers.new("Relax polo mesh", "SMOOTH")
    smooth.factor = 0.42
    smooth.iterations = 3
    bpy.ops.object.modifier_move_to_index(modifier=smooth.name, index=0)
    bpy.ops.object.modifier_apply(modifier=smooth.name)

    by_name = {g.name: g.index for g in polo.vertex_groups}
    if "pelvis" in by_name:
        for v in polo.data.vertices:
            if v.co.z < polo_hem + 0.14:
                w_tl, w_tr, w_p = 0.0, 0.0, 0.0
                for g in v.groups:
                    gn = polo.vertex_groups[g.group].name
                    if gn == "thigh_l":
                        w_tl = g.weight
                    elif gn == "thigh_r":
                        w_tr = g.weight
                    elif gn == "pelvis":
                        w_p = g.weight
                if w_tl > 0.01 or w_tr > 0.01:
                    if "thigh_l" in by_name and w_tl > 0:
                        polo.vertex_groups["thigh_l"].add([v.index], w_tl * 0.30, "REPLACE")
                    if "thigh_r" in by_name and w_tr > 0:
                        polo.vertex_groups["thigh_r"].add([v.index], w_tr * 0.30, "REPLACE")
                    polo.vertex_groups["pelvis"].add([v.index], w_p + (w_tl + w_tr) * 0.70, "REPLACE")


def shorten_sleeves_dynamic(obj, rig):
    """Cut sleeves cleanly mid-bicep using actual upperarm bone coordinates."""
    ua = rig.data.bones["upperarm_l"]
    la = rig.data.bones["lowerarm_l"]
    mid = ua.head_local.lerp(la.head_local, 0.56)
    arm_dir = (la.head_local - ua.head_local).normalized()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    for side in (-1, 1):
        p_co = Vector((side * mid.x, mid.y, mid.z))
        p_no = Vector((side * arm_dir.x, arm_dir.y, arm_dir.z)).normalized()
        shoulder_x = ua.head_local.x + 0.02
        sleeve = [
            f for f in bm.faces
            if f.calc_center_median().x * side > shoulder_x and f.calc_center_median().z > 0.90
        ]
        geom = set(sleeve)
        for f in sleeve:
            geom.update(f.verts)
            geom.update(f.edges)
        bmesh.ops.bisect_plane(
            bm,
            geom=list(geom),
            dist=0.0001,
            plane_co=p_co,
            plane_no=p_no,
            clear_outer=True,
            clear_inner=False,
        )
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return mid, arm_dir, ua.head_local.x + 0.02


def shape_moustache(moustache):
    coords = [v.co for v in moustache.data.vertices]
    min_z = min(v.z for v in coords)
    max_z = max(v.z for v in coords)
    span_z = max(0.001, max_z - min_z)
    for co in coords:
        frac_down = (max_z - co.z) / span_z
        tip_lift = max(0.0, (abs(co.x) - 0.016) / 0.025) * 0.0055 * frac_down
        co.z = max_z - frac_down * span_z * 0.65 + tip_lift
        co.x *= 1.12
        co.y -= 0.0028 + 0.0016 * (1.0 - frac_down)
    moustache.data.update()


def soften_eyebrow_shape(brow_mesh, inner_lift=0.0032, outer_drop=0.0006, hug_y=0.0008):
    """Level inner brow corners gently upward and hug brow mesh close to forehead skin."""
    xs = [abs(v.co.x) for v in brow_mesh.data.vertices]
    x_min, x_max = min(xs), max(xs)
    span = max(0.001, x_max - x_min)
    for v in brow_mesh.data.vertices:
        t = (abs(v.co.x) - x_min) / span
        v.co.z += inner_lift * ((1.0 - t) ** 1.6) - outer_drop * (t ** 2)
        v.co.y += hug_y
    brow_mesh.data.update()


def pin_hair_to_head(hair_mesh, rig):
    for g in list(hair_mesh.vertex_groups):
        hair_mesh.vertex_groups.remove(g)
    head_vg = hair_mesh.vertex_groups.new(name="head")
    neck_vg = hair_mesh.vertex_groups.new(name="neck_01")
    head_z = rig.data.bones["head"].head_local.z
    for v in hair_mesh.data.vertices:
        if v.co.z < head_z - 0.03:
            t = max(0.0, min(0.25, (head_z - 0.03 - v.co.z) / 0.14 * 0.25))
            head_vg.add([v.index], 1.0 - t, "REPLACE")
            neck_vg.add([v.index], t, "REPLACE")
        else:
            head_vg.add([v.index], 1.0, "REPLACE")


def flatten_regular_hair(hair_mesh, head_top_z):
    crown_z = head_top_z + 0.017
    for v in hair_mesh.data.vertices:
        x, y, z = v.co
        r2 = (x / 0.084) ** 2 + ((y - 0.015) / 0.102) ** 2
        cap = crown_z - 0.018 * min(1.5, r2)
        if z > cap:
            v.co.z = cap + (z - cap) * 0.14
        # Ensure top crown always clears skull surface cleanly (zero bald spot!)
        if r2 < 0.85 and z > head_top_z - 0.025:
            min_z = head_top_z + 0.010 - 0.014 * r2
            if v.co.z < min_z:
                v.co.z = min_z
        if y < -0.055 and z > head_top_z - 0.065:
            v.co.y += 0.004
    hair_mesh.data.update()
    activate(hair_mesh)
    sm = hair_mesh.modifiers.new("Neat comb smooth", "SMOOTH")
    sm.factor = 0.50
    sm.iterations = 4
    bpy.ops.object.modifier_move_to_index(modifier=sm.name, index=0)
    bpy.ops.object.modifier_apply(modifier=sm.name)


def frame_young_woman_hair(hair_mesh, head_top_z):
    for v in hair_mesh.data.vertices:
        x, y, z = v.co
        if y < -0.03 and (head_top_z - 0.22) < z < (head_top_z - 0.04):
            if abs(x) < 0.088:
                sign = 1.0 if x >= 0 else -1.0
                push = 0.012 if x > 0 else 0.008
                w = max(0.0, 1.0 - abs(x) / 0.090)
                v.co.x += sign * push * (0.45 + 0.55 * w)
        if z < head_top_z - 0.22 and abs(x) < 0.12:
            sign = 1.0 if x >= 0 else -1.0
            v.co.x += sign * 0.008
    hair_mesh.data.update()


def shape_auntie_updo(hair_mesh, head_top_z):
    """Relax elvs_50s_updo into a natural everyday Malaysian auntie neat low/mid tucked bun."""
    for v in hair_mesh.data.vertices:
        x, y, z = v.co
        # Soften the tall 1950s crown height into a realistic everyday volume (~1.8 cm above skull)
        if z > head_top_z - 0.032:
            t = max(0.0, min(1.0, (z - (head_top_z - 0.032)) / 0.068))
            v.co.z -= 0.028 * (t ** 1.15)
            v.co.y += 0.014 * t
        # Gently settle the back updo twist slightly lower & fuller like a tidy low-mid bun
        if y > 0.01 and (head_top_z - 0.16) < z < (head_top_z + 0.01):
            back_w = max(0.0, min(1.0, (y - 0.01) / 0.10))
            mid_z = math.exp(-((z - (head_top_z - 0.095)) / 0.055) ** 2)
            v.co.y += 0.008 * back_w * mid_z
            v.co.z -= 0.006 * back_w
        # Add subtle natural side fullness above temples/ears so it frames the face warmly
        if (head_top_z - 0.14) < z < (head_top_z - 0.015) and y > -0.095:
            side = max(0.0, (abs(x) - 0.052) / 0.048)
            v.co.x += (1.0 if x >= 0 else -1.0) * 0.005 * side
    hair_mesh.data.update()


def frame_auntie_bob(hair_mesh, head_top_z):
    """Trim o4saken_long01 cleanly to a neat Malaysian auntie chin-length bob with both eyes fully open."""
    cut_mesh(hair_mesh, lambda f: f.calc_center_median().z < head_top_z - 0.255)
    for v in hair_mesh.data.vertices:
        x, y, z = v.co
        # Frame front strands softly away from eyes & cheekbones
        if y < -0.025 and (head_top_z - 0.23) < z < (head_top_z - 0.04) and abs(x) < 0.092:
            sign = 1.0 if x >= 0 else -1.0
            w = max(0.0, 1.0 - abs(x) / 0.095)
            v.co.x += sign * 0.011 * (0.45 + 0.55 * w)
        # Taper lower chin-length tips softly inward for a tidy bob silhouette
        if z < head_top_z - 0.20:
            t = max(0.0, min(1.0, ((head_top_z - 0.20) - z) / 0.06))
            v.co.x *= 1.0 - 0.06 * t
    hair_mesh.data.update()


def tidy_messy_hair(hair_mesh, head_top_z):
    """Tuck stray protruding spikes of cortu_short_messy_hair gently inward toward the head."""
    center = Vector((0.0, 0.012, head_top_z - 0.085))
    max_r = 0.122
    for v in hair_mesh.data.vertices:
        d = v.co - center
        r = d.length
        if r > max_r:
            v.co = center + d.normalized() * (max_r + (r - max_r) * 0.30)
        # Keep front forehead bangs neatly above the eyebrows
        if v.co.y < -0.055 and v.co.z < head_top_z - 0.055:
            v.co.z += 0.010
    hair_mesh.data.update()


def recede_older_hair(hair_mesh, head_top_z):
    center = Vector((0.0, 0.015, head_top_z - 0.085))
    for v in hair_mesh.data.vertices:
        x, y, z = v.co
        if y < 0.018 and z > head_top_z - 0.13:
            front = max(0.0, min(1.0, (0.018 - y) / 0.095))
            temple = math.exp(-((abs(x) - 0.052) / 0.028) ** 2)
            v.co.y += (0.009 + 0.013 * temple) * front
            v.co.z += (0.004 + 0.007 * temple) * front
            radial = v.co - center
            if radial.length > 0.001:
                v.co += radial.normalized() * (0.0045 * front)
        if z > head_top_z - 0.025:
            v.co.z = head_top_z - 0.025 + (z - (head_top_z - 0.025)) * 0.85
    hair_mesh.data.update()


def normalize_weights(rig, obj):
    by_name = {g.index: g.name for g in obj.vertex_groups}
    valid = {b.name for b in rig.data.bones}
    for vertex in obj.data.vertices:
        values = sorted(
            (
                (group.weight, by_name[group.group])
                for group in vertex.groups
                if by_name[group.group] in valid and group.weight > 0.00001
            ),
            reverse=True,
        )
        for group_index in [g.group for g in vertex.groups]:
            obj.vertex_groups[group_index].remove([vertex.index])
        if not values:
            values = [(1.0, "head")]
        total = sum(weight for weight, name in values[:4])
        for weight, name in values[:4]:
            obj.vertex_groups[name].add([vertex.index], weight / total, "REPLACE")


SOURCE_CLIPS = {
    "Idle": "Idle_Loop",
    "Walk": "Walk_Loop",
    "Sit": "Sitting_Idle_Loop",
    "Reach": "Interact",
}


def read_motion_source():
    bpy.ops.import_scene.gltf(filepath=str(next(WORK.rglob("UAL1_Standard.glb"))))
    source = next(obj for obj in bpy.data.objects if obj.type == "ARMATURE")
    rest = {bone.name: bone.matrix_local.copy() for bone in source.data.bones}
    rest_dirs = {bone.name: (bone.tail_local - bone.head_local).normalized() for bone in source.data.bones}
    for track in source.animation_data.nla_tracks:
        track.mute = True
    clips = {}
    for local_name, source_name in SOURCE_CLIPS.items():
        action = bpy.data.actions[source_name]
        source.animation_data.action = action
        source.animation_data.action_slot = action.slots[0]
        duration = (action.frame_range[1] - action.frame_range[0]) / bpy.context.scene.render.fps
        frames = round(duration * 30)
        cache = []
        for i in range(frames + 1):
            frame = action.frame_range[0] + i * (action.frame_range[1] - action.frame_range[0]) / frames
            bpy.context.scene.frame_set(int(frame), subframe=frame - int(frame))
            fdict = {}
            for bone in source.pose.bones:
                fdict[bone.name] = (bone.matrix.copy(), (bone.tail - bone.head).normalized())
            cache.append(fdict)
        clips[local_name] = cache
    return rest, rest_dirs, clips


def evaluated_world_verts(obj):
    deps = bpy.context.evaluated_depsgraph_get()
    eo = obj.evaluated_get(deps)
    mesh = eo.to_mesh()
    mw = eo.matrix_world
    coords = np.array([(mw @ v.co)[:] for v in mesh.vertices], dtype=np.float32)
    eo.to_mesh_clear()
    return coords


def build_idle_pose(rig, t, first_frame, cur_frame, cfg, rest_elbow, sole_ball_gap):
    for bn, sn, w in (("spine_02", "spine_02", 0.32), ("spine_03", "spine_03", 0.32), ("head", "Head", 0.32)):
        q0 = first_frame[sn][0].to_quaternion()
        qc = cur_frame[sn][0].to_quaternion()
        dq = Quaternion().slerp(qc @ q0.inverted(), w)
        set_bone_world_quat(rig, bn, dq @ rig.data.bones[bn].matrix_local.to_quaternion())

    hang_deg = cfg["hang_deg"]
    thigh_splay = cfg.get("thigh_splay", 4.6)
    for side, sign in (("l", 1), ("r", -1)):
        rotate_bone_world(rig, "thigh_" + side, (0, 1, 0), sign * math.radians(thigh_splay))
        rotate_bone_world(rig, "calf_" + side, (0, 1, 0), -sign * math.radians(0.8))
        rotate_bone_world(rig, "clavicle_" + side, (0, 1, 0), sign * math.radians(7.5))
        rotate_bone_world(rig, "upperarm_" + side, (0, 1, 0), sign * math.radians(hang_deg))
        rotate_bone_world(rig, "upperarm_" + side, (1, 0, 0), math.radians(-2.5))
        set_elbow_bend(rig, side, math.radians(15.0), rest_elbow)
        hand = rig.pose.bones["hand_" + side]
        hand.rotation_quaternion = Quaternion((0, 0, 1), -sign * math.radians(5.0))
    curl_fingers(rig, 0.26)
    bpy.context.view_layer.update()
    # Keep foot soles accurately on ground z=0
    lowest_ball_z = min((rig.matrix_world @ rig.pose.bones["ball_" + s].head).z for s in ("l", "r"))
    dz_world = sole_ball_gap - lowest_ball_z
    root = rig.pose.bones["Root"]
    root.location = root.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, dz_world / rig.scale.z))


def sagittal_pitch(dir_vec):
    return math.atan2(-dir_vec.y, -dir_vec.z)


def add_motion(rig, base_mesh, cfg):
    source_rest, source_rest_dirs, clips = MOTION
    rest_elbow = compute_mpfb_rest_elbow_bend(rig)
    mpfb_hip_z = rig.data.bones["pelvis"].head_local.z
    ual_hip_z = source_rest["pelvis"].translation.z
    hip_scale = mpfb_hip_z / max(0.1, ual_hip_z)

    # Measure exact vertical distance from ball bone head to actual lowest mesh sole vertex in rest pose
    rest_human(rig)
    bpy.context.view_layer.update()
    rest_verts = evaluated_world_verts(base_mesh)
    rest_low_z = float(rest_verts[:, 2].min())
    rest_ball_z = min((rig.matrix_world @ rig.pose.bones["ball_" + s].head).z for s in ("l", "r"))
    sole_ball_gap = max(0.008, rest_ball_z - rest_low_z)

    # Desired seated hip joint world Z (calibrated per build so thigh underside sits cleanly on 0.457 m plastic seat!)
    in_seat = cfg["in_seat"]
    sit_y_shift = cfg.get("sit_y_shift", 0.0)  # Blender -Y is forward!
    sit_thigh_spread = cfg.get("sit_thigh_spread", 4.5)

    ua_dir_l = (rig.data.bones["upperarm_l"].tail_local - rig.data.bones["upperarm_l"].head_local).normalized()
    a_to_t_angle = math.atan2(-ua_dir_l.z, ua_dir_l.x)

    walk_frames = clips["Walk"]
    mean_walk_hip_z = sum(f["pelvis"][0].translation.z for f in walk_frames) / len(walk_frames)
    hang_deg = cfg["hang_deg"]

    for name, frames in clips.items():

        def frame_pose(frame):
            cur = frames[frame - 1]
            if name == "Idle":
                build_idle_pose(
                    rig,
                    (frame - 1) * math.tau / max(1, len(frames) - 1),
                    frames[0],
                    cur,
                    cfg,
                    rest_elbow,
                    sole_ball_gap,
                )
                return

            if name == "Reach":
                build_idle_pose(rig, 0.0, frames[0], frames[0], cfg, rest_elbow, sole_ball_gap)
                u = (frame - 1) / max(1, len(frames) - 1)
                s = math.sin(u * math.pi) ** 1.4
                rotate_bone_world(rig, "spine_02", (1, 0, 0), math.radians(-5.0 * s))
                rotate_bone_world(rig, "clavicle_r", (0, 1, 0), -math.radians(4.0 * s))
                rotate_bone_world(rig, "upperarm_r", (1, 0, 0), math.radians(52.0 * s))
                rotate_bone_world(rig, "upperarm_r", (0, 0, 1), math.radians(10.0 * s))
                set_elbow_bend(rig, "r", math.radians(14.0 + 34.0 * s), rest_elbow)
                return

            root = rig.pose.bones["Root"]

            if name == "Walk":
                source_hip = cur["pelvis"][0].translation
                dx = (source_hip.x - source_rest["pelvis"].translation.x) * hip_scale * 0.40
                dz = (source_hip.z - mean_walk_hip_z) * hip_scale * 0.55
                root.location = root.bone.matrix_local.to_3x3().inverted() @ Vector((dx, 0.0, dz))

                th_l_pitch = sagittal_pitch(cur["thigh_l"][1])
                th_r_pitch = sagittal_pitch(cur["thigh_r"][1])
                stride_asym = th_l_pitch - th_r_pitch

                pelvis_q = (
                    Quaternion((0, 0, 1), stride_asym * 0.085)
                    @ Quaternion((0, 1, 0), -stride_asym * 0.025)
                    @ rig.data.bones["pelvis"].matrix_local.to_quaternion()
                )
                set_bone_world_quat(rig, "pelvis", pelvis_q)

                for bn, yaw_k, pitch_deg in (
                    ("spine_01", -0.025, 0.0),
                    ("spine_02", -0.055, -1.5),
                    ("spine_03", -0.055, -1.0),
                    ("neck_01", 0.03, 1.0),
                    ("head", 0.03, 1.0),
                ):
                    q = (
                        Quaternion((0, 0, 1), stride_asym * yaw_k)
                        @ Quaternion((1, 0, 0), math.radians(pitch_deg))
                        @ rig.data.bones[bn].matrix_local.to_quaternion()
                    )
                    set_bone_world_quat(rig, bn, q)

                for side, sign in (("l", 1), ("r", -1)):
                    ual_th_p = sagittal_pitch(cur["thigh_" + side][1])
                    ual_cf_p = sagittal_pitch(cur["calf_" + side][1])
                    ual_knee_flex = max(0.0, ual_th_p - ual_cf_p)

                    th_p = ual_th_p * (0.56 if ual_th_p > 0 else 0.72)
                    swing_factor = max(0.0, min(1.0, (ual_knee_flex - math.radians(22.0)) / math.radians(45.0)))
                    knee_flex = max(
                        math.radians(3.0),
                        min(math.radians(46.0), ual_knee_flex * (0.28 + 0.36 * swing_factor)),
                    )
                    cf_p = th_p - knee_flex

                    base_th = (
                        Quaternion((0, 1, 0), sign * math.radians(5.2))
                        @ rig.data.bones["thigh_" + side].matrix_local.to_quaternion()
                    )
                    set_bone_world_quat(rig, "thigh_" + side, Quaternion((1, 0, 0), -th_p) @ base_th)

                    base_cf = (
                        Quaternion((0, 1, 0), sign * math.radians(4.8))
                        @ rig.data.bones["calf_" + side].matrix_local.to_quaternion()
                    )
                    set_bone_world_quat(rig, "calf_" + side, Quaternion((1, 0, 0), -cf_p) @ base_cf)

                    if ual_th_p > 0.15 and knee_flex < math.radians(20.0):
                        foot_p = -th_p * 0.35
                    elif cf_p < -math.radians(15.0):
                        foot_p = cf_p * 0.65
                    else:
                        foot_p = 0.0
                    base_ft = rig.data.bones["foot_" + side].matrix_local.to_quaternion()
                    set_bone_world_quat(rig, "foot_" + side, Quaternion((1, 0, 0), -foot_p) @ base_ft)

                    rotate_bone_world(rig, "clavicle_" + side, (0, 1, 0), sign * math.radians(7.5))
                    opp_th = th_r_pitch if side == "l" else th_l_pitch
                    arm_swing = max(-math.radians(16.0), min(math.radians(18.0), opp_th * 0.42))
                    rotate_bone_world(rig, "clavicle_" + side, (0, 0, 1), -sign * arm_swing * 0.14)

                    ua_base = (
                        Quaternion((0, 1, 0), sign * math.radians(hang_deg))
                        @ rig.data.bones["upperarm_" + side].matrix_local.to_quaternion()
                    )
                    set_bone_world_quat(rig, "upperarm_" + side, Quaternion((1, 0, 0), -arm_swing) @ ua_base)

                    elbow_rad = math.radians(18.0) + max(0.0, arm_swing) * 0.42 + min(0.0, arm_swing) * 0.18
                    set_elbow_bend(rig, side, elbow_rad, rest_elbow)

                    rig.pose.bones["hand_" + side].rotation_quaternion = Quaternion(
                        (0, 0, 1), -sign * math.radians(5.0)
                    )

                curl_fingers(rig, 0.30)
                bpy.context.view_layer.update()
                # Pin lowest stance foot ball+heel accurately to ground z=0
                lowest_ball_z = min((rig.matrix_world @ rig.pose.bones["ball_" + s].head).z for s in ("l", "r"))
                lowest_foot_z = min((rig.matrix_world @ rig.pose.bones["foot_" + s].head).z for s in ("l", "r")) - 0.045
                lowest_z = min(lowest_ball_z, lowest_foot_z)
                dz_world = sole_ball_gap - lowest_z
                root.location += root.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, dz_world / rig.scale.z))
                return

            # === SIT ===
            source_hip = cur["pelvis"][0].translation
            delta = (source_hip - source_rest["pelvis"].translation) * hip_scale
            delta.x *= 0.22
            delta.y = sit_y_shift / rig.scale.y
            delta.z = (in_seat - rig.location.z) / rig.scale.z - mpfb_hip_z
            root.location = root.bone.matrix_local.to_3x3().inverted() @ delta

            for bn, damp in (
                ("pelvis", 0.85),
                ("spine_01", 0.85),
                ("spine_02", 0.85),
                ("spine_03", 0.85),
                ("neck_01", 0.55),
                ("head", 0.35),
            ):
                sk = "Head" if bn == "head" else bn
                before = source_rest[sk].to_quaternion()
                after = cur[sk][0].to_quaternion()
                dw = Quaternion().slerp(after @ before.inverted(), damp)
                set_bone_world_quat(rig, bn, dw @ rig.data.bones[bn].matrix_local.to_quaternion())
            rotate_bone_world(rig, "spine_01", (1, 0, 0), math.radians(-4.0))

            arm_out_deg = cfg.get("sit_arm_out_deg", 7.5)
            for side, sign in (("l", 1), ("r", -1)):
                neutral_thigh_q = (
                    Quaternion((0, 1, 0), sign * math.radians(5.2))
                    @ rig.data.bones["thigh_" + side].matrix_local.to_quaternion()
                )
                neutral_calf_q = (
                    Quaternion((0, 1, 0), sign * math.radians(4.8))
                    @ rig.data.bones["calf_" + side].matrix_local.to_quaternion()
                )
                for bn, base_q in (
                    ("thigh_" + side, neutral_thigh_q),
                    ("calf_" + side, neutral_calf_q),
                    ("foot_" + side, rig.data.bones["foot_" + side].matrix_local.to_quaternion()),
                    ("ball_" + side, rig.data.bones["ball_" + side].matrix_local.to_quaternion()),
                ):
                    before = source_rest[bn].to_quaternion()
                    after = cur[bn][0].to_quaternion()
                    set_bone_world_quat(rig, bn, (after @ before.inverted()) @ base_q)
                rotate_bone_world(rig, "thigh_" + side, (0, 0, 1), -sign * math.radians(sit_thigh_spread))

                rotate_bone_world(rig, "clavicle_" + side, (0, 1, 0), sign * math.radians(7.5))
                ua_bn = "upperarm_" + side
                u_before = source_rest[ua_bn].to_quaternion()
                u_after = cur[ua_bn][0].to_quaternion()
                r_tpose = Quaternion((0, 1, 0), -sign * a_to_t_angle)
                ua_q = (u_after @ u_before.inverted()) @ r_tpose @ rig.data.bones[ua_bn].matrix_local.to_quaternion()
                set_bone_world_quat(rig, ua_bn, ua_q)
                rotate_bone_world(rig, ua_bn, (0, 1, 0), sign * math.radians(arm_out_deg))
                rotate_bone_world(rig, ua_bn, (1, 0, 0), math.radians(8.0))

                ual_u_dir = cur[ua_bn][1]
                ual_l_dir = cur["lowerarm_" + side][1]
                ual_bend = math.acos(max(-1.0, min(1.0, ual_u_dir.dot(ual_l_dir))))
                set_elbow_bend(
                    rig,
                    side,
                    max(math.radians(52.0), min(math.radians(72.0), ual_bend * 0.90)),
                    rest_elbow,
                )
                rig.pose.bones["hand_" + side].rotation_quaternion = Quaternion((0, 0, 1), -sign * math.radians(5.0))

            curl_fingers(rig, 0.30)
            bpy.context.view_layer.update()
            # Keep seated feet near ground while Godot's LimbPose lifts hips exactly onto the 0.46m seat
            lowest_ball_z = min((rig.matrix_world @ rig.pose.bones["ball_" + s].head).z for s in ("l", "r"))
            dz_world = max(-0.045, min(0.035, sole_ball_gap - lowest_ball_z))
            root.location += root.bone.matrix_local.to_3x3().inverted() @ Vector((0, 0, dz_world / rig.scale.z))

        write_animation(rig, name, range(1, len(frames) + 1), frame_pose)


FACE_AND_BODY_TARGETS = {
    "regular": [
        ("eyebrows/eyebrows-trans-up.target.gz", 0.42),
        ("expression/units/caucasian/eyebrows-left-inner-up.target.gz", 0.65),
        ("expression/units/caucasian/eyebrows-right-inner-up.target.gz", 0.65),
        ("expression/units/caucasian/eyebrows-left-extern-up.target.gz", 0.16),
        ("expression/units/caucasian/eyebrows-right-extern-up.target.gz", 0.16),
        ("expression/units/caucasian/eye-left-closure.target.gz", 0.11),
        ("expression/units/caucasian/eye-right-closure.target.gz", 0.11),
        ("eyes/l-eye-height2-decr.target.gz", 0.10),
        ("eyes/r-eye-height2-decr.target.gz", 0.10),
        ("eyes/l-eye-scale-incr.target.gz", 0.12),
        ("eyes/r-eye-scale-incr.target.gz", 0.12),
        ("eyes/l-eye-bag-incr.target.gz", 0.14),
        ("eyes/r-eye-bag-incr.target.gz", 0.14),
        ("nose/nose-scale-depth-incr.target.gz", 0.24),
        ("nose/nose-scale-vert-incr.target.gz", 0.14),
        ("nose/nose-hump-incr.target.gz", 0.14),
        ("nose/nose-nostrils-width-incr.target.gz", 0.18),
        ("nose/nose-point-down.target.gz", 0.12),
        ("head/head-oval.target.gz", 0.22),
        ("chin/chin-width-incr.target.gz", 0.14),
        ("mouth/mouth-angles-up.target.gz", 0.28),
        ("expression/units/caucasian/mouth-corner-puller.target.gz", 0.18),
        ("mouth/mouth-lowerlip-volume-incr.target.gz", 0.12),
    ],
    "young_woman": [
        ("eyebrows/eyebrows-trans-up.target.gz", 0.28),
        ("expression/units/asian/eyebrows-left-inner-up.target.gz", 0.50),
        ("expression/units/asian/eyebrows-right-inner-up.target.gz", 0.50),
        ("expression/units/asian/eyebrows-left-extern-up.target.gz", 0.22),
        ("expression/units/asian/eyebrows-right-extern-up.target.gz", 0.22),
        ("eyes/l-eye-epicanthus-out.target.gz", 0.32),
        ("eyes/r-eye-epicanthus-out.target.gz", 0.32),
        ("eyes/l-eye-eyefold-down.target.gz", 0.18),
        ("eyes/r-eye-eyefold-down.target.gz", 0.18),
        ("eyes/l-eye-corner2-up.target.gz", 0.12),
        ("eyes/r-eye-corner2-up.target.gz", 0.12),
        ("expression/units/asian/eye-left-closure.target.gz", 0.14),
        ("expression/units/asian/eye-right-closure.target.gz", 0.14),
        ("eyes/l-eye-height2-decr.target.gz", 0.12),
        ("eyes/r-eye-height2-decr.target.gz", 0.12),
        ("head/head-round.target.gz", 0.22),
        ("head/head-oval.target.gz", 0.18),
        ("chin/chin-width-decr.target.gz", 0.20),
        ("chin/chin-bones-decr.target.gz", 0.18),
        ("chin/chin-height-decr.target.gz", 0.10),
        ("cheek/l-cheek-volume-incr.target.gz", 0.18),
        ("cheek/r-cheek-volume-incr.target.gz", 0.18),
        ("cheek/l-cheek-bones-incr.target.gz", 0.14),
        ("cheek/r-cheek-bones-incr.target.gz", 0.14),
        ("nose/nose-scale-depth-decr.target.gz", 0.16),
        ("nose/nose-scale-horiz-decr.target.gz", 0.10),
        ("mouth/mouth-angles-up.target.gz", 0.32),
        ("expression/units/asian/mouth-corner-puller.target.gz", 0.18),
        ("mouth/mouth-scale-horiz-decr.target.gz", 0.08),
    ],
    "older_man": [
        ("eyebrows/eyebrows-trans-up.target.gz", 0.48),
        ("expression/units/asian/eyebrows-left-inner-up.target.gz", 0.72),
        ("expression/units/asian/eyebrows-right-inner-up.target.gz", 0.72),
        ("expression/units/asian/eyebrows-left-extern-up.target.gz", 0.18),
        ("expression/units/asian/eyebrows-right-extern-up.target.gz", 0.18),
        ("eyes/l-eye-epicanthus-out.target.gz", 0.26),
        ("eyes/r-eye-epicanthus-out.target.gz", 0.26),
        ("eyes/l-eye-eyefold-down.target.gz", 0.16),
        ("eyes/r-eye-eyefold-down.target.gz", 0.16),
        ("eyes/l-eye-bag-incr.target.gz", 0.30),
        ("eyes/r-eye-bag-incr.target.gz", 0.30),
        ("expression/units/asian/eye-left-closure.target.gz", 0.06),
        ("expression/units/asian/eye-right-closure.target.gz", 0.06),
        ("eyes/l-eye-scale-incr.target.gz", 0.10),
        ("eyes/r-eye-scale-incr.target.gz", 0.10),
        ("nose/nose-scale-depth-decr.target.gz", 0.12),
        ("nose/nose-nostrils-width-incr.target.gz", 0.14),
        ("cheek/l-cheek-bones-incr.target.gz", 0.22),
        ("cheek/r-cheek-bones-incr.target.gz", 0.22),
        ("head/head-age-incr.target.gz", 0.32),
        ("mouth/mouth-laugh-lines-out.target.gz", 0.24),
        ("mouth/mouth-angles-up.target.gz", 0.30),
        ("expression/units/asian/mouth-corner-puller.target.gz", 0.18),
    ],
    "slim_young_man": [
        # Slender youthful build (tall, lean torso & narrow waist, no caricature)
        ("torso/torso-scale-horiz-decr.target.gz", 0.22),
        ("torso/measure-waist-circ-decr.target.gz", 0.28),
        ("torso/measure-shoulder-dist-decr.target.gz", 0.10),
        ("hip/hip-scale-horiz-decr.target.gz", 0.18),
        ("head/head-fat-decr.target.gz", 0.22),
        ("head/head-oval.target.gz", 0.24),
        # Friendly Malay/Malaysian early-20s face
        ("eyebrows/eyebrows-trans-up.target.gz", 0.36),
        ("expression/units/asian/eyebrows-left-inner-up.target.gz", 0.56),
        ("expression/units/asian/eyebrows-right-inner-up.target.gz", 0.56),
        ("expression/units/asian/eyebrows-left-extern-up.target.gz", 0.18),
        ("expression/units/asian/eyebrows-right-extern-up.target.gz", 0.18),
        ("eyes/l-eye-epicanthus-out.target.gz", 0.14),
        ("eyes/r-eye-epicanthus-out.target.gz", 0.14),
        ("eyes/l-eye-scale-incr.target.gz", 0.12),
        ("eyes/r-eye-scale-incr.target.gz", 0.12),
        ("expression/units/asian/eye-left-closure.target.gz", 0.08),
        ("expression/units/asian/eye-right-closure.target.gz", 0.08),
        ("nose/nose-nostrils-width-incr.target.gz", 0.14),
        ("nose/nose-scale-depth-decr.target.gz", 0.06),
        ("chin/chin-width-decr.target.gz", 0.14),
        ("mouth/mouth-angles-up.target.gz", 0.30),
        ("expression/units/asian/mouth-corner-puller.target.gz", 0.16),
    ],
    "heavy_uncle": [
        # Realistic heavier middle-aged build (broad shoulders/chest + natural soft belly, no caricature)
        ("torso/torso-scale-horiz-incr.target.gz", 0.30),
        ("torso/torso-scale-depth-incr.target.gz", 0.28),
        ("torso/measure-waist-circ-incr.target.gz", 0.46),
        ("torso/measure-hips-circ-incr.target.gz", 0.24),
        ("stomach/stomach-tone-decr.target.gz", 0.48),
        ("stomach/stomach-pregnant-incr.target.gz", 0.06),
        ("hip/hip-scale-horiz-incr.target.gz", 0.22),
        ("head/head-fat-incr.target.gz", 0.34),
        ("head/head-round.target.gz", 0.22),
        # Warm genial Malaysian uncle face
        ("eyebrows/eyebrows-trans-up.target.gz", 0.44),
        ("expression/units/caucasian/eyebrows-left-inner-up.target.gz", 0.64),
        ("expression/units/caucasian/eyebrows-right-inner-up.target.gz", 0.64),
        ("expression/units/caucasian/eyebrows-left-extern-up.target.gz", 0.16),
        ("expression/units/caucasian/eyebrows-right-extern-up.target.gz", 0.16),
        ("eyes/l-eye-bag-incr.target.gz", 0.22),
        ("eyes/r-eye-bag-incr.target.gz", 0.22),
        ("eyes/l-eye-scale-incr.target.gz", 0.10),
        ("eyes/r-eye-scale-incr.target.gz", 0.10),
        ("expression/units/caucasian/eye-left-closure.target.gz", 0.09),
        ("expression/units/caucasian/eye-right-closure.target.gz", 0.09),
        ("nose/nose-nostrils-width-incr.target.gz", 0.22),
        ("nose/nose-scale-horiz-incr.target.gz", 0.14),
        ("cheek/l-cheek-volume-incr.target.gz", 0.26),
        ("cheek/r-cheek-volume-incr.target.gz", 0.26),
        ("mouth/mouth-laugh-lines-out.target.gz", 0.24),
        ("mouth/mouth-angles-up.target.gz", 0.32),
        ("expression/units/caucasian/mouth-corner-puller.target.gz", 0.20),
    ],
    "short_older_woman": [
        # Petite softly rounded Malaysian auntie build
        ("torso/measure-waist-circ-incr.target.gz", 0.22),
        ("torso/measure-hips-circ-incr.target.gz", 0.20),
        ("stomach/stomach-tone-decr.target.gz", 0.30),
        ("head/head-round.target.gz", 0.26),
        ("head/head-age-incr.target.gz", 0.24),
        ("head/head-fat-incr.target.gz", 0.16),
        # Warm kind auntie face
        ("eyebrows/eyebrows-trans-up.target.gz", 0.34),
        ("expression/units/asian/eyebrows-left-inner-up.target.gz", 0.58),
        ("expression/units/asian/eyebrows-right-inner-up.target.gz", 0.58),
        ("expression/units/asian/eyebrows-left-extern-up.target.gz", 0.20),
        ("expression/units/asian/eyebrows-right-extern-up.target.gz", 0.20),
        ("eyes/l-eye-epicanthus-out.target.gz", 0.28),
        ("eyes/r-eye-epicanthus-out.target.gz", 0.28),
        ("eyes/l-eye-eyefold-down.target.gz", 0.16),
        ("eyes/r-eye-eyefold-down.target.gz", 0.16),
        ("eyes/l-eye-bag-incr.target.gz", 0.22),
        ("eyes/r-eye-bag-incr.target.gz", 0.22),
        ("expression/units/asian/eye-left-closure.target.gz", 0.08),
        ("expression/units/asian/eye-right-closure.target.gz", 0.08),
        ("cheek/l-cheek-volume-incr.target.gz", 0.24),
        ("cheek/r-cheek-volume-incr.target.gz", 0.24),
        ("nose/nose-scale-depth-decr.target.gz", 0.14),
        ("nose/nose-nostrils-width-incr.target.gz", 0.10),
        ("mouth/mouth-laugh-lines-out.target.gz", 0.22),
        ("mouth/mouth-angles-up.target.gz", 0.36),
        ("expression/units/asian/mouth-corner-puller.target.gz", 0.22),
    ],
    "office_worker": [
        # Average neat fit Malaysian 30s office worker
        ("torso/torso-scale-horiz-incr.target.gz", 0.06),
        ("head/head-rectangular.target.gz", 0.18),
        ("head/head-oval.target.gz", 0.14),
        ("eyebrows/eyebrows-trans-up.target.gz", 0.38),
        ("expression/units/asian/eyebrows-left-inner-up.target.gz", 0.60),
        ("expression/units/asian/eyebrows-right-inner-up.target.gz", 0.60),
        ("expression/units/asian/eyebrows-left-extern-up.target.gz", 0.18),
        ("expression/units/asian/eyebrows-right-extern-up.target.gz", 0.18),
        ("eyes/l-eye-epicanthus-out.target.gz", 0.16),
        ("eyes/r-eye-epicanthus-out.target.gz", 0.16),
        ("eyes/l-eye-scale-incr.target.gz", 0.10),
        ("eyes/r-eye-scale-incr.target.gz", 0.10),
        ("expression/units/asian/eye-left-closure.target.gz", 0.08),
        ("expression/units/asian/eye-right-closure.target.gz", 0.08),
        ("nose/nose-scale-depth-incr.target.gz", 0.08),
        ("nose/nose-nostrils-width-incr.target.gz", 0.12),
        ("chin/chin-width-incr.target.gz", 0.10),
        ("mouth/mouth-angles-up.target.gz", 0.26),
        ("expression/units/asian/mouth-corner-puller.target.gz", 0.16),
    ],
}


SPECS = [
    {
        "name": "regular",
        "gender": 1.0,
        "age": 0.66,
        "weight": 0.64,
        "height": 0.35,
        "muscle": 0.48,
        "target_h": 1.69,
        "race": (0.25, 0.55, 0.20),
        "skin": "middleage_asian_male",
        "skin_mode": "skin_indian",
        "hair": "elvs_maxwell_hair",
        "hair_mode": "regular_hair",
        "hair_style": "regular",
        "brow": "eyebrow004",
        "brow_mode": "brow_dark",
        "brow_lift": (0.0034, 0.0006),
        "outfit": "polo_pants",
        "top_mode": "polo_teal",
        "bottom_mode": "wool_khaki",
        "shoes": "sandals",
        "moustache": True,
        "lashes": False,
        "hang_deg": 32.5,
        "in_seat": 0.525,
        "sit_y_shift": 0.0,
        "sit_thigh_spread": 4.2,
        "sit_arm_out_deg": 6.8,
    },
    {
        "name": "young_woman",
        "gender": 0.0,
        "age": 0.46,
        "weight": 0.42,
        "height": 0.46,
        "muscle": 0.35,
        "target_h": 1.62,
        "race": (0.94, 0.06, 0.0),
        "skin": "bobby_03_young_female_hairless",
        "skin_mode": "skin_chinese_young",
        "hair": "elvs_short_daisy_hair",
        "hair_mode": "black_hair",
        "hair_style": "young_woman",
        "brow": "eyebrow005",
        "brow_mode": "brow_soft",
        "brow_lift": (0.0018, 0.0002),
        "outfit": "female_casual",
        "top_mode": "female_outfit",
        "shoes": "shoes05",
        "moustache": False,
        "lashes": True,
        "hang_deg": 31.0,
        "in_seat": 0.505,
        "sit_y_shift": -0.010,
        "sit_thigh_spread": 3.2,
        "sit_arm_out_deg": 8.2,
    },
    {
        "name": "older_man",
        "gender": 1.0,
        "age": 0.88,
        "weight": 0.50,
        "height": 0.32,
        "muscle": 0.38,
        "target_h": 1.67,
        "race": (0.95, 0.05, 0.0),
        "skin": "onlytheghosts_old_eurasian_male",
        "skin_mode": "skin_chinese_old",
        "hair": "elvs_grump_hair",
        "hair_mode": "grey_hair",
        "hair_style": "older_man",
        "brow": "eyebrow004",
        "brow_mode": "brow_grey",
        "brow_lift": (0.0040, 0.0008),
        "outfit": "older_casual",
        "top_mode": "older_outfit",
        "shoes": "shoes04",
        "moustache": False,
        "lashes": False,
        "hang_deg": 33.5,
        "in_seat": 0.505,
        "sit_y_shift": 0.0,
        "sit_thigh_spread": 4.2,
        "sit_arm_out_deg": 8.2,
    },
    {
        "name": "slim_young_man",
        "gender": 1.0,
        "age": 0.44,
        "weight": 0.28,
        "height": 0.72,
        "muscle": 0.38,
        "target_h": 1.79,
        "race": (0.62, 0.28, 0.10),
        "skin": "toigo_light_skin_male_bronze",
        "skin_mode": "skin_malay_young",
        "hair": "short01",
        "hair_mode": "black_hair",
        "hair_style": "none",
        "brow": "eyebrow003",
        "brow_mode": "brow_dark",
        "brow_lift": (0.0030, 0.0005),
        "outfit": "tee_jeans",
        "top_mode": "tee_jeans_outfit",
        "shoes": "shoes06",
        "moustache": False,
        "lashes": False,
        "hang_deg": 34.5,
        "in_seat": 0.520,
        "sit_y_shift": 0.012,
        "sit_thigh_spread": 4.5,
        "sit_arm_out_deg": 8.5,
    },
    {
        "name": "heavy_uncle",
        "gender": 1.0,
        "age": 0.72,
        "weight": 0.86,
        "height": 0.44,
        "muscle": 0.44,
        "target_h": 1.72,
        "race": (0.45, 0.40, 0.15),
        "skin": "middleage_asian_male",
        "skin_mode": "skin_malay_uncle",
        "hair": "short04",
        "hair_mode": "salt_pepper_dark",
        "hair_style": "none",
        "brow": "eyebrow004",
        "brow_mode": "brow_dark",
        "brow_lift": (0.0036, 0.0006),
        "outfit": "polo_pants",
        "top_mode": "polo_ochre",
        "bottom_mode": "wool_charcoal",
        "shoes": "shoes01",
        "moustache": False,
        "lashes": False,
        "hang_deg": 27.5,
        "thigh_splay": 5.6,
        "in_seat": 0.550,
        "sit_y_shift": -0.024,
        "sit_thigh_spread": 6.8,
        "sit_arm_out_deg": 4.5,
    },
    {
        "name": "short_older_woman",
        "gender": 0.0,
        "age": 0.82,
        "weight": 0.60,
        "height": 0.24,
        "muscle": 0.30,
        "target_h": 1.56,
        "race": (0.90, 0.10, 0.0),
        "skin": "callharvey3d_midtoned_female",
        "skin_mode": "skin_auntie",
        "hair": "elvs_50s_updo",
        "hair_mode": "auntie_greying_hair",
        "hair_style": "auntie_updo",
        "brow": "eyebrow002",
        "brow_mode": "brow_auntie",
        "brow_lift": (0.0024, 0.0004),
        "outfit": "auntie_casual",
        "top_mode": "auntie_outfit",
        "shoes": "shoes05_dark",
        "moustache": False,
        "lashes": True,
        "hang_deg": 30.0,
        "in_seat": 0.505,
        "sit_y_shift": -0.028,
        "sit_thigh_spread": 3.5,
        "sit_arm_out_deg": 7.0,
    },
    {
        "name": "office_worker",
        "gender": 1.0,
        "age": 0.54,
        "weight": 0.52,
        "height": 0.54,
        "muscle": 0.46,
        "target_h": 1.74,
        "race": (0.66, 0.26, 0.08),
        "skin": "toigo_light_skin_male_bronze",
        "skin_mode": "skin_office_malay",
        "hair": "short02",
        "hair_mode": "dark_chestnut_hair",
        "hair_style": "none",
        "brow": "eyebrow004",
        "brow_mode": "brow_dark",
        "brow_lift": (0.0034, 0.0005),
        "outfit": "office_casual",
        "top_mode": "office_outfit",
        "shoes": "shoes04",
        "moustache": False,
        "lashes": False,
        "hang_deg": 32.5,
        "in_seat": 0.515,
        "sit_y_shift": 0.005,
        "sit_thigh_spread": 4.2,
        "sit_arm_out_deg": 8.0,
    },
]


def measure_character(rig, base, trim):
    """Measure exact heights, apron depth, seated seat contact, backrest/knee clearance, and walk foot grounding."""
    # 1. Rest pose
    rest_human(rig)
    bpy.context.view_layer.update()
    rv = evaluated_world_verts(base)
    tv = evaluated_world_verts(trim)
    all_v = np.vstack([rv, tv])
    rest_height = float(all_v[:, 2].max() - all_v[:, 2].min())
    # Apron depth: frontmost torso vertex (Blender -Y is Godot +Z) in y_godot in [0.80, 1.28]
    torso = rv[(rv[:, 2] > 0.80) & (rv[:, 2] < 1.28) & (np.abs(rv[:, 0]) < 0.16)]
    apron_depth = float(-torso[:, 1].min()) if len(torso) else 0.165
    eye_z = float((rig.matrix_world @ rig.pose.bones["head"].head).z + 0.085 * rig.scale.z)

    # 2. Seated pose (frame 5 of Sit)
    sit_action = bpy.data.actions["Sit"]
    rig.animation_data.action = sit_action
    bpy.context.scene.frame_set(5)
    bpy.context.view_layer.update()
    sv = evaluated_world_verts(base)
    # Seat pan region: |x| < 0.22, Blender y in [-0.15, +0.18] (Godot z in [-0.18, +0.15]), z in [0.28, 0.65]
    seat_pts = sv[(np.abs(sv[:, 0]) < 0.22) & (sv[:, 1] > -0.15) & (sv[:, 1] < 0.18) & (sv[:, 2] > 0.28) & (sv[:, 2] < 0.65)]
    seat_low_z = float(np.percentile(seat_pts[:, 2], 4)) if len(seat_pts) else 0.45
    # Recommended seat lift in Godot so seat_low_z sits cleanly on the 0.460 m chair top
    rec_seat_lift = round(max(0.0, 0.460 - seat_low_z), 4)
    # Backrest clearance: max Blender Y (Godot -Z) in torso z in [0.55, 0.90]
    back_pts = sv[(sv[:, 2] > 0.55) & (sv[:, 2] < 0.90) & (np.abs(sv[:, 0]) < 0.20)]
    back_max_y = float(back_pts[:, 1].max()) if len(back_pts) else 0.15
    # Knee forward/height: min Blender Y (Godot +Z) in z in [0.35, 0.68]
    knee_pts = sv[(sv[:, 2] > 0.35) & (sv[:, 2] < 0.68) & (np.abs(sv[:, 0]) < 0.26)]
    knee_fwd_z_godot = float(-knee_pts[:, 1].min()) if len(knee_pts) else 0.30
    knee_top_y_godot = float(knee_pts[:, 2].max()) if len(knee_pts) else 0.55
    sit_foot_low_z = float(sv[:, 2].min())

    # 3. Walk pose min foot Z across frames
    walk_action = bpy.data.actions["Walk"]
    rig.animation_data.action = walk_action
    walk_lows = []
    f0, f1 = int(walk_action.frame_range[0]), int(walk_action.frame_range[1])
    for fr in range(f0, f1 + 1, max(1, (f1 - f0) // 10)):
        bpy.context.scene.frame_set(fr)
        bpy.context.view_layer.update()
        wv = evaluated_world_verts(base)
        walk_lows.append(float(wv[:, 2].min()))

    rig.animation_data.action = None
    rest_human(rig)
    bpy.context.view_layer.update()

    return {
        "rest_height": round(rest_height, 3),
        "eye_height": round(eye_z, 3),
        "apron_depth": round(apron_depth + 0.022, 3),
        "badge_height": round(rest_height + 0.10, 3),
        "seat_low_z_raw": round(seat_low_z, 4),
        "seat_lift": rec_seat_lift,
        "seated_back_z_godot": round(-back_max_y, 3),  # must be > -0.220
        "seated_knee_z_godot": round(knee_fwd_z_godot, 3),  # clear of 0.225 chair edge
        "seated_knee_top_y": round(knee_top_y_godot + rec_seat_lift, 3),  # must be < 0.692 table underside
        "sit_foot_low_z": round(sit_foot_low_z, 4),
        "walk_foot_min_z": round(min(walk_lows), 4),
        "walk_foot_max_z": round(max(walk_lows), 4),
    }


def make_sample(cfg):
    name = cfg["name"]
    macro = TargetService.get_default_macro_info_dict()
    macro.update(
        gender=cfg["gender"],
        age=cfg["age"],
        weight=cfg["weight"],
        height=cfg["height"],
        race=dict(zip(("asian", "caucasian", "african"), cfg["race"])),
        proportions=0.52,
        muscle=cfg["muscle"],
    )
    body = HumanService.create_human(macro_detail_dict=macro)
    apply_targets(body, FACE_AND_BODY_TARGETS[name])

    head_top_z = max(v.co.z for v in body.data.vertices)

    rig = HumanService.add_builtin_rig(body, "game_engine")
    rig.name = name
    body.name = "Skin"

    skin_path = ASSETS / "skins" / cfg["skin"]
    skin_file = next((x for x in skin_path.glob("*.png") if "diffuse" in x.name.lower()), None)
    if skin_file is None:
        skin_file = next(x for x in skin_path.glob("*.png"))
    opaque = [("skin", body, skin_file, cfg["skin_mode"])]
    alpha = []

    eye_tex_path = ASSETS / "eyes" / "materials" / "mindfront_brown_eye_02" / "brown_eye_02.png"
    eyes, eye_tex = asset(body, "eyes", "low-poly", eye_tex_path)
    opaque.append(("eye", eyes, eye_tex, "eye"))

    hair_mesh, hair_tex = asset(body, "hair", cfg["hair"])
    if cfg["hair_style"] == "regular":
        flatten_regular_hair(hair_mesh, head_top_z)
    elif cfg["hair_style"] == "young_woman":
        frame_young_woman_hair(hair_mesh, head_top_z)
    elif cfg["hair_style"] == "older_man":
        recede_older_hair(hair_mesh, head_top_z)
    elif cfg["hair_style"] == "auntie_bob":
        frame_auntie_bob(hair_mesh, head_top_z)
    elif cfg["hair_style"] == "auntie_updo":
        shape_auntie_updo(hair_mesh, head_top_z)
    elif cfg["hair_style"] == "messy_tidy":
        tidy_messy_hair(hair_mesh, head_top_z)
    pin_hair_to_head(hair_mesh, rig)
    alpha.append(("hair", hair_mesh, hair_tex, cfg["hair_mode"]))

    brow_mesh, brow_tex = asset(body, "eyebrows", cfg["brow"])
    soften_eyebrow_shape(brow_mesh, inner_lift=cfg["brow_lift"][0], outer_drop=cfg["brow_lift"][1])
    alpha.append(("brow", brow_mesh, brow_tex, cfg["brow_mode"]))

    deletes = set()

    def clothes(slot, slug, mode="", cover=True):
        obj, tex = asset(body, "clothes", slug)
        opaque.append((slot, obj, tex, mode))
        if cover:
            deletes.add("Delete." + slug)
        return obj

    arm_cut = lambda v: -1.0
    outfit_kind = cfg["outfit"]
    top_obj = None

    if outfit_kind == "polo_pants":
        top_obj = clothes("top", "namuhekam_male_polo_shirt", cfg["top_mode"])
        trousers = clothes("bottom", "toigo_wool_pants", cfg["bottom_mode"])
        fit_polo_and_trousers(top_obj, trousers, is_heavy=(name == "heavy_uncle"))
    elif outfit_kind in ("older_casual", "office_casual"):
        top_obj = clothes("top", "male_casualsuit03", cfg["top_mode"])
        mid, arm_dir, sh_x = shorten_sleeves_dynamic(top_obj, rig)
        arm_cut = (
            lambda v: (Vector((abs(v.x), v.y, v.z)) - mid).dot(arm_dir)
            if abs(v.x) > sh_x and v.z > 0.90
            else -1.0
        )
    elif outfit_kind in ("female_casual", "auntie_casual"):
        top_obj = clothes("top", "female_casualsuit01", cfg["top_mode"])
    elif outfit_kind == "tee_jeans":
        top_obj = clothes("top", "male_casualsuit06", cfg["top_mode"])

    shoe_kind = cfg["shoes"]
    if shoe_kind == "sandals":
        sandals = clothes("shoes", "elvs_male_flip_flop_sandals1", "sandals", cover=False)
        activate(sandals)
        decimation = sandals.modifiers.new("Reduce sandal geometry", "DECIMATE")
        decimation.ratio = 0.11
        decimation.use_collapse_triangulate = True
        bpy.ops.object.modifier_move_to_index(modifier=decimation.name, index=0)
        bpy.ops.object.modifier_apply(modifier=decimation.name)
    elif shoe_kind == "shoes05_dark":
        shoes = clothes("shoes", "shoes05", "shoes_dark_flat")
        cut_mesh(shoes, lambda f: f.calc_center_median().z > 0.111)
    else:
        shoes = clothes("shoes", shoe_kind, "")
        z_cut = 0.116 if shoe_kind in ("shoes01", "shoes04") else 0.111
        cut_mesh(shoes, lambda f: f.calc_center_median().z > z_cut)

    if cfg.get("moustache"):
        moustache, moustache_tex = asset(body, "clothes", "rehmanpolanski_moustache_viking")
        shape_moustache(moustache)
        alpha.append(("detail", moustache, moustache_tex, "moustache"))
    elif cfg.get("lashes"):
        lashes, lashes_tex = asset(body, "eyelashes", "eyelashes01")
        alpha.append(("detail", lashes, lashes_tex, "lash_dark"))

    hide_body(body, deletes, cfg, arm_cut)

    # Fit strict 25,000 - 30,000 triangle budget cleanly!
    def total_tris():
        tot = 0
        for _, o, _, _ in opaque + alpha:
            o.data.calc_loop_triangles()
            tot += len(o.data.loop_triangles)
        return tot

    t_now = total_tris()
    if t_now < 25400 and top_obj is not None:
        # Gently subdivide clothing or trousers to add smooth cloth silhouette folds and stay in 25-30k band
        activate(top_obj)
        sub = top_obj.modifiers.new("Smooth cloth budget", "SUBSURF")
        sub.levels = 1
        sub.render_levels = 1
        bpy.ops.object.modifier_move_to_index(modifier=sub.name, index=0)
        bpy.ops.object.modifier_apply(modifier=sub.name)
        t_now = total_tris()

    if t_now > 29200:
        # Prefer decimating clothes slightly if > 29.2k, or body while preserving face detail!
        excess = t_now - 28000
        # Never decimate head/face harshly; decimate top_obj first if it was subdivided, else body
        target_obj = top_obj if (top_obj is not None and len(top_obj.data.loop_triangles) > 8500) else body
        target_obj.data.calc_loop_triangles()
        otris = len(target_obj.data.loop_triangles)
        ratio = max(0.45, (otris - excess) / max(1, otris))
        activate(target_obj)
        dec = target_obj.modifiers.new("Fit tri budget", "DECIMATE")
        dec.ratio = ratio
        dec.use_collapse_triangulate = True
        bpy.ops.object.modifier_move_to_index(modifier=dec.name, index=0)
        bpy.ops.object.modifier_apply(modifier=dec.name)

    base = atlas(rig, opaque, False, name)
    trim = atlas(rig, alpha, True, name)
    for obj in (base, trim):
        for mod in list(obj.modifiers):
            if mod.type != "ARMATURE":
                obj.modifiers.remove(mod)
    normalize_weights(rig, base)
    normalize_weights(rig, trim)

    rig.data.pose_position = "POSE"
    bpy.context.scene.render.fps = 30

    bpy.context.view_layer.update()
    raw_low = min((o.matrix_world @ v.co).z for o in (base, trim) for v in o.data.vertices)
    raw_high = max((o.matrix_world @ v.co).z for o in (base, trim) for v in o.data.vertices)
    s = cfg["target_h"] / max(0.5, raw_high - raw_low)
    rig.scale = (s, s, s)
    bpy.context.view_layer.update()

    # Align rest feet cleanly to z=0 BEFORE baking animations so world measurements are exact!
    low_after_scale = min((o.matrix_world @ v.co).z for o in (base, trim) for v in o.data.vertices)
    rig.location.z -= low_after_scale
    bpy.context.view_layer.update()

    add_motion(rig, base, cfg)

    bpy.context.scene.frame_set(1)
    rest_human(rig)
    bpy.context.view_layer.update()

    metrics = measure_character(rig, base, trim)
    for obj in (base, trim):
        obj.data.calc_loop_triangles()
    tri_list = [len(o.data.loop_triangles) for o in (base, trim)]
    metrics["tris_opaque"] = tri_list[0]
    metrics["tris_cutout"] = tri_list[1]
    metrics["tris_total"] = sum(tri_list)

    print(
        "SAMPLE",
        name,
        f"tris={tri_list} total={metrics['tris_total']}",
        f"height={metrics['rest_height']}m",
        f"seat_lift={metrics['seat_lift']} back_z={metrics['seated_back_z_godot']} knee_z={metrics['seated_knee_z_godot']} knee_y={metrics['seated_knee_top_y']}",
        f"walk_foot=[{metrics['walk_foot_min_z']}, {metrics['walk_foot_max_z']}]",
        f"apron_depth={metrics['apron_depth']}",
        flush=True,
    )

    activate(rig)
    base.select_set(True)
    trim.select_set(True)
    for track in rig.animation_data.nla_tracks:
        track.mute = False
    bpy.ops.export_scene.gltf(
        filepath=str(OUT / (name + ".glb")),
        export_format="GLB",
        use_selection=True,
        export_apply=False,
        export_animations=True,
        export_animation_mode="NLA_TRACKS",
        export_force_sampling=True,
        export_frame_range=False,
        export_morph=False,
        export_yup=True,
    )
    return metrics


MOTION = read_motion_source()
only = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []

all_metrics = {}
if METRICS_OUT.exists():
    try:
        all_metrics = json.loads(METRICS_OUT.read_text(encoding="utf-8"))
    except Exception:
        all_metrics = {}

for spec in SPECS:
    if only and spec["name"] not in only:
        continue
    reset_scene()
    all_metrics[spec["name"]] = make_sample(spec)

METRICS_OUT.parent.mkdir(parents=True, exist_ok=True)
METRICS_OUT.write_text(json.dumps(all_metrics, indent=2), encoding="utf-8")
print("WROTE METRICS:", METRICS_OUT, flush=True)
