# V3 prop library

Godot metres. The root is on the supporting surface, centred across the width. Positive Z faces the viewer. Static GLBs in `props/` instantiate directly. The factories below attach the artwork or moving parts.

| Asset / factory | Physical size or mounting datum |
| --- | --- |
| chair_red / chair_green | 0.46 × 0.52 m footprint. Seat 0.45 m, back 0.87 m. |
| dining_table | 1.22 × 0.75 m. Top at 0.75 m. |
| drinks_bar / curry_case | 1.82 × 0.65 m / 1.50 × 0.68 m. Work surface 0.88 m, case top 1.41 m. |
| condiments | 0.254 × 0.154 m. Height 0.183 m. |
| Fixtures.ceiling_fan() | 1.31 m sweep. Mount at root Y + 0.38 m. Set rpm on the returned node. |
| Fixtures.wall_tv() / menu_board() | 1.00 × 0.58 m / 1.39 × 0.55 m face. Root at lower middle. |
| Fixtures.shop_sign() / side_sign() | 4.00 × 0.655 m lightbox. Front at root Z. |
| Fixtures.awning() | 3.48 m wide. Roller at Y + 0.58 m, deployed reach 1.95 m along +Z. set_deployed(false) retracts. Second argument true snaps immediately. |
| upper_facade / neighbour_shop | 4 m wide each. Upper unit 2.80 m high including cap. Place above a 3.28 m ground unit to make a two-storey neighbour. |
| streetlight / drain_grille / zebra_crossing | 5.27 m pole. Grille 0.76 × 0.306 m, top 0.049 m. Crossing 5.91 × 2.65 m, thickness 0.006 m. |
| step_through | Original commuter scooter, 1.70 m long, 1.06 m to mirrors. |
| Traffic.vehicle(Traffic.Kind.… ) | Sedan 4.24 m, hatchback 3.65 m, SUV 4.48 m, motorcycle 1.78 m. Factory centres and grounds each model. |

`person_rig.gd` faces +Z with its origin at the feet. Set `body` to Body.MAN or Body.WOMAN before `build(art, shirt_tint)`. Nominal heights are 1.74 and 1.68 m. `pose(seated, walk_dt)` selects the seated pose, walk cycle or idle. Scene placement, guest collision and player station identity remain with the caller. Each person has an independent shirt material. Chairs accept the root at the seat centre, Y = floor.

Rebuild the original meshes with Blender in background mode using `tools/art/build_props.py`. Repaint the signs with `python tools/art/paint_boards.py` on Windows. Blender and Pillow are build-time tools. Run `qa/art_gallery.gd` through Godot with a rendering window, fixed FPS 60 and a 1600×900 viewport. Set MAMAK_SHOTS to an output folder. The nine review frames live in `shots/gallery/`.
