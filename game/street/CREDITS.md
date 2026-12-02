# Streetscape Exterior Assets & Credits

All external assets stored under `game/street/` are **CC0 1.0 Universal (Public Domain)** from Poly Haven, combined with original Blender `.glb` models, shaders, and procedural signage textures created for this project. Street people, vehicles, dining furniture, streetlights, and drain grilles are instantiated from `game/art/` (see `game/art/CREDITS.md` for their credits). No real brands or logos are used.

## External CC0 Assets (Poly Haven)

| Name | Type | Author(s) | Site & URL | Licence |
| --- | --- | --- | --- | --- |
| Qwantani Dusk 2 (Pure Sky) (`qwantani_dusk_2_puresky_1k.hdr`) | HDRI Sky | Greg Zaal, Jarod Guest | Poly Haven — https://polyhaven.com/a/qwantani_dusk_2_puresky | CC0 1.0 |
| Qwantani Night (Pure Sky) (`qwantani_night_puresky_1k.hdr`) | HDRI Sky | Greg Zaal, Jarod Guest | Poly Haven — https://polyhaven.com/a/qwantani_night_puresky | CC0 1.0 |
| Asphalt 02 (`asphalt_02_*`) | 1K PBR Texture (diff, nor_gl, rough) | Rob Tuytel | Poly Haven — https://polyhaven.com/a/asphalt_02 | CC0 1.0 |
| Painted Plaster Wall (`painted_plaster_wall_*`) | 1K PBR Texture (diff, nor_gl, rough) | Amal Kumar | Poly Haven — https://polyhaven.com/a/painted_plaster_wall | CC0 1.0 |
| Concrete Wall 006 (`concrete_wall_006_*`) | 1K PBR Texture (diff, nor_gl, rough) | Dario Barresi, Charlotte Baglioni | Poly Haven — https://polyhaven.com/a/concrete_wall_006 | CC0 1.0 |
| Concrete Pavers 02 (`concrete_pavers_02_*`) | 1K PBR Texture (diff, nor_gl, rough) | Amal Kumar | Poly Haven — https://polyhaven.com/a/concrete_pavers_02 | CC0 1.0 |
| Corrugated Iron (`corrugated_iron_*`) | 1K PBR Texture (diff, nor_gl, rough) | Jenelle van Heerden, Dimitrios Savva | Poly Haven — https://polyhaven.com/a/corrugated_iron | CC0 1.0 |
| Floor Tiles 06 (`floor_tiles_06_*`) | 1K PBR Texture (diff, nor_gl, rough) | Rob Tuytel | Poly Haven — https://polyhaven.com/a/floor_tiles_06 | CC0 1.0 |
| Plastered Wall 02 (`plastered_wall_02_*`) | 1K PBR Texture (diff, nor_gl, rough) | Charlotte Baglioni | Poly Haven — https://polyhaven.com/a/plastered_wall_02 | CC0 1.0 |
| Bark Brown 02 (`bark_brown_02_*`) | 1K PBR Texture (diff, nor_gl, rough) | Rob Tuytel | Poly Haven — https://polyhaven.com/a/bark_brown_02 | CC0 1.0 |
| Plastic Crate 01 (`plastic_crate_01_1k.gltf`) | 1K 3D Model (glTF + textures) | PierreB3D | Poly Haven — https://polyhaven.com/a/plastic_crate_01 | CC0 1.0 |

## Original Project Shaders, Models & Procedural Assets

| Asset / Folder | Type | Source | Licence |
| --- | --- | --- | --- |
| `game/street/street_scene.gd`, `street_materials.gd`, `street_architecture.gd`, `street_props.gd` | Parametric V3 exterior streetscape module & 3D neighbour shop interiors | Original GDScript | Project / CC0 |
| `game/street/mamak_sky.gdshader` | Afternoon → dusk → night HDRI sky blending shader | Original GLSL / Godot Shader | Project / CC0 |
| `game/street/weather_pbr.gdshader` | Triplanar PBR shader with macro wear, splash grime & rain streaking | Original GLSL / Godot Shader | Project / CC0 |
| `game/street/models/ac_condenser.glb` | Wall-mounted split-AC outdoor condenser unit | Modeled in Blender 5.2 (`bpy`) | Project / CC0 |
| `game/street/models/tropical_tree_a.glb`, `tropical_tree_b.glb` | Organic branching tropical rain trees | Modeled in Blender 5.2 (`bpy`) | Project / CC0 |
| `game/street/textures/*.png` | Generic Malaysian shop signage (`KEDAI MAMAK`, `BUKA 24 JAM`, `ROTI CANAI \| TEH TARIK`, `FARMASI`, `KEDAI RUNCIT`, `DOBI`, `BAKERI`, `KEDAI TELEFON`, `KEDAI BUKU`), awning stripes, tactile strip, louvre windows & foliage alpha leaf card | Generated procedurally (Python / NumPy / Pillow) | Project / CC0 |
