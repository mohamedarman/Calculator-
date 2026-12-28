# Imported 3D Assets, Textures & Licenses

All imported external assets used in **Open World Auto Simulator (Marudham)** are licensed under **CC0 1.0 Universal (Public Domain)** — free for commercial and non-commercial game use, modification, and redistribution in public repositories with no attribution required (we credit every creator here for full transparency).

## 1. 3D Models (Optimized & Decimated for Mobile Android via Blender 4.0.2)

Source repository: **Mint Free 3D Models (`mintdotgg/free-3d-models`)**
- Creator / Publisher: Mint (`mint.gg` / `mintdotgg`)
- License: **CC0 1.0 Universal** (`https://github.com/mintdotgg/free-3d-models/blob/main/LICENSE`)
- Attribution required: None (voluntarily credited)

| Project File | Original Slug | Purpose | Optimizations |
|---|---|---|---|
| `models/hero_human.glb` | `man-in-casual-clothes` | Playable human mesh (charcoal tee recolor, blue jeans, white shoes) | Decimated to mobile tris, ≤1K textures, rigged onto CC0 17-bone skeleton |
| `models/sedan_black.glb` | `black-sedan-car` | Hero drivable black sedan | Decimated, ≤1K textures, real-world 4.55 m scale |
| `models/sedan_navy.glb` | `navy-blue-sedan-car` | Traffic sedan variant | Decimated, ≤512 textures, 4.48 m scale |
| `models/sedan_burgundy.glb` | `burgundy-sedan-car` | Traffic sedan variant | Decimated, ≤512 textures, 4.48 m scale |
| `models/sport_bike.glb` | `red-sport-bike-motorcycle` | Drivable & traffic sport motorcycle | Decimated, ≤1K textures, 2.08 m scale |
| `models/auto_rickshaw.glb` | `indian-auto-rickshaw` | Drivable Indian auto-rickshaw | Decimated, ≤512 textures, 2.68 m scale |
| `models/tn_bus.glb` | `indian-state-transport-bus` | Drivable Indian state transport bus | Decimated, ≤1K textures, 8.80 m scale |
| `models/temple_complex.glb` | `south-indian-hindu-temple` | South Indian gopuram & compound wall | Decimated, ≤1K textures, 46 m scale |
| `models/bus_stand.glb` | `indian-bus-stand` | Hero bus stand shelter | Decimated, ≤512 textures, 26 m scale |
| `models/indian_house.glb` | `indian-house` | 2-story Indian house | Decimated, ≤512 textures, 9.6 m tall |
| `models/indian_village_house.glb` | `indian-village-house` | Traditional tiled-roof house | Decimated, ≤512 textures, 9.4 m wide |
| `models/indian_shop_row.glb` | `indian-market-shop-row` | Market shop row with awnings | Decimated, ≤512 textures, 15 m wide |
| `models/indian_kirana.glb` | `indian-kirana-grocery-shop` | Corner grocery shop | Decimated, ≤512 textures, 5.2 m wide |
| `models/coconut_palm.glb` | `coconut-palm-tree` | Coconut palm trees | Decimated, ≤512 textures, 11.5 m tall |
| `models/banyan_tree.glb` | `banyan-tree` | Shade banyan trees | Decimated, ≤512 textures, 11 m tall |
| `models/street_lamp.glb` | `double-arm-street-lamp` | Road streetlights | Decimated, ≤512 textures, 7.2 m tall |
| `models/traffic_light.glb` | `three-lamp-traffic-light` | Junction traffic signal | Decimated, ≤512 textures, 4.8 m tall |

## 2. Character Skeleton & Locomotion Animations

Source repository: **Mint Free Animated 3D Characters (`mintdotgg/free-animated-3d-characters`)**
- Creator / Publisher: Mint (`mint.gg` / `mintdotgg`)
- License: **CC0 1.0 Universal** (`https://github.com/mintdotgg/free-animated-3d-characters/blob/main/LICENSE`)
- Attribution required: None (voluntarily credited)
- Extracted motions on 17-bone humanoid rig: `idle` (`idle-a`), `walk` (`walk`), `run` (`jog`), `jump` (`jump-2`).
- Project-authored procedural skeletal animations added in Blender: `swim_idle`, `swim`, `sit_car`, `sit_bike`.

## 3. PBR Textures & HDRI Sky

Source: **Poly Haven (`polyhaven.com`)**
- License: **CC0 1.0 Universal** (`https://polyhaven.com/license`)
- Attribution required: None (voluntarily credited)

| Project File | Poly Haven Asset | Type |
|---|---|---|
| `textures/pbr/belfast_sunset_puresky_1k.hdr` | `belfast_sunset_puresky` | 1K Golden-hour sky HDRI |
| `textures/pbr/asphalt_02_{diff,nor,rough}_1k.jpg` | `asphalt_02` | 1K Weathered asphalt PBR set |
| `textures/pbr/concrete_pavers_02_{diff,nor}_1k.jpg` | `concrete_pavers_02` | 1K Sidewalk pavers PBR set |
| `textures/pbr/aerial_grass_rock_diff_1k.jpg` | `aerial_grass_rock` | 1K Terrain / ground albedo |

## 4. Map Layout Inspiration

- **OpenStreetMap contributors** (`ODbL 1.0`) — road network layout inspiration (`resources/osm/kattumannarkoil_osm.json`). In-game credit displayed at bottom of HUD.
- **Town & Business Names** — all fictional (`Marudham`, `Ponni Silks`, `Kaveri`, `Cholan`, `Delta Diner`, `Marudham Lodge`).

## 5. Playable Cartoon Boy Character (`cartoon_boy_builder.gd`)

- **Source:** User-supplied procedural Three.js HTML geometry script and turnaround reference image (translated directly to Godot 4 `SphereMesh` / `CylinderMesh` / `CapsuleMesh` primitives with `AnimationPlayer` clips in `scripts/player/human_animator.gd`).
- **License / IP Notice:** This is **not** an officially licensed Futabasha / Shin-Ei Animation asset. Verify character likeness rights before commercial publication or public app-store distribution.
