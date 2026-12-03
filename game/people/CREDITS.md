# Kedai Mamak character samples

Created with Blender 5.2.2 and [MakeHuman Community MPFB 2.0.18](https://github.com/makehumancommunity/mpfb2/releases/tag/v2.0.18). The add-on code is GPL-3.0-or-later. Its [core data and generated models are CC0 1.0](https://github.com/makehumancommunity/mpfb2/blob/v2.0.18/LICENSE.md). The Elvaerwyn hair and sandal assets retain their separate CC BY attribution licences.

| Used in | Source assets and creator | Licence |
| --- | --- | --- |
| All samples | MakeHuman Community base mesh, body/face/expression targets and game-engine rig. [MPFB](https://github.com/makehumancommunity/mpfb2/tree/v2.0.18) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| All samples | MakeHuman Community low-poly eyes (`low-poly`), Eyebrow 004 (Regular, Older man) and Eyebrow 005 (Young woman). [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | CC0 1.0 |
| All samples | Brown Eye 02 texture by Mindfront (`mindfront_brown_eye_02`). [System Eye Materials 01](https://static.makehumancommunity.org/assets/assetpacks/system_eye_materials01.html) | CC0 1.0 |
| Regular | MakeHuman Community Middle Age Asian Male skin (retoned to warm South Indian brown). [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | CC0 1.0 |
| Regular | Maxwell Hair by Elvaerwyn (`elvs_maxwell_hair`). [Hair 02 pack](https://static.makehumancommunity.org/assets/assetpacks/hair02.html) | [CC BY 2.5 Sweden](https://creativecommons.org/licenses/by/2.5/se/) |
| Regular | Male Polo Shirt by namuhekam. [Shirts 01](https://static.makehumancommunity.org/assets/assetpacks/shirts01.html) | CC0 1.0 |
| Regular | Wool Pants by Margaret Toigo. [Pants 01](https://static.makehumancommunity.org/assets/assetpacks/pants01.html) | CC0 1.0 |
| Regular | Viking Moustache by RehmanPolanski (reshaped and thickened). [Bodyparts 05](https://static.makehumancommunity.org/assets/assetpacks/bodyparts05.html) | CC0 1.0 |
| Regular | Male Flip Flop Sandals by Elvaerwyn. [Original asset](https://www.makehumancommunity.org/node/1453) and [Shoes 02 pack](https://static.makehumancommunity.org/assets/assetpacks/shoes02.html) | [CC BY 2.5 Sweden](https://creativecommons.org/licenses/by/2.5/se/) |
| Young woman | Young Female Hairless skin by bobby_03 (`bobby_03_young_female_hairless`). [Skins 01 pack](https://static.makehumancommunity.org/assets/assetpacks/skins01.html) | CC0 1.0 |
| Young woman | Short Daisy Hair by Elvaerwyn (`elvs_short_daisy_hair`). [Hair 02 pack](https://static.makehumancommunity.org/assets/assetpacks/hair02.html) | [CC BY 2.5 Sweden](https://creativecommons.org/licenses/by/2.5/se/) |
| Young woman | MakeHuman Community Eyelashes 01, Female Casualsuit 01 and Shoes 05. [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | CC0 1.0 |
| Older man | Old Eurasian Male skin by onlytheghosts (`onlytheghosts_old_eurasian_male`). [Skins 02 pack](https://static.makehumancommunity.org/assets/assetpacks/skins02.html) | CC0 1.0 |
| Older man | Grump Hair by Elvaerwyn (`elvs_grump_hair`). [Hair 02 pack](https://static.makehumancommunity.org/assets/assetpacks/hair02.html) | [CC BY 2.5 Sweden](https://creativecommons.org/licenses/by/2.5/se/) |
| Older man | MakeHuman Community Male Casualsuit 03 and Shoes 04. [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) | CC0 1.0 |
| Animation | Quaternius, Universal Animation Library Standard. Idle Loop, Walk Loop, Sitting Idle Loop and Interact. [Creator's download](https://quaternius.itch.io/universal-animation-library) | CC0 1.0 |
| Preview reference | Quaternius, Man. [Poly Pizza](https://poly.pizza/m/HMnuH5geEG) | CC0 1.0 |

The Elvaerwyn hair and sandal assets were fitted, retinted, reskinned and packed into each sample's texture atlases (with the sandals also reduced in polygon count). The artist credit and licence link apply to the adapted assets in `regular.glb`, `young_woman.glb` and `older_man.glb`. The MakeHuman asset-pack [licence guide](https://static.makehumancommunity.org/assets/assetpacks/faq.html#what-does-cc0-and-cc-by-mean) links to this version of CC BY.

The outfits were recoloured and fitted in Blender. The regular's detached polo hem band was removed and trouser waist trimmed to eliminate waist clipping; the older man's sleeves were shortened relative to his arm rig and his hairline receded; the young woman's hair strands were framed around her face and weighted to the head/neck. Quaternius motion was retargeted to the MPFB game-engine skeleton in Blender with anatomically aligned clavicles, arms and upright stride, then baked into each GLB. Each model contains a 2048 × 2048 opaque colour atlas and a 2048 × 1024 alpha-cutout atlas.

The game uses shirt tint masks rasterized from the upper garments' UVs. It adjusts the seated leg poses to fit the plastic chairs and the delivery worker's arm pose to hold the carton.

| Model | Triangles | Rest height |
| --- | ---: | ---: |
| `regular.glb` | 28,000 | 1.69 m |
| `young_woman.glb` | 28,567 | 1.63 m |
| `older_man.glb` | 28,000 | 1.68 m |

The chair, table, condiments, tile finish, menu board and lighting used in the preview are existing Kedai Mamak assets. See the project's [art credits](../art/CREDITS.md).
