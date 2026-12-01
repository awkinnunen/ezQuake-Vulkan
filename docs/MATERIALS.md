# Vulkan materials and water

Implemented by OpenAI Codex on 2026-09-24 at AWK's request. AWK explicitly
excluded splitting illumination from shadow allocation and adding secondary
camera views. This document describes the implemented scope; the earlier
[technical plan](MATERIALS-AND-REFLECTIONS-PLAN.md) also records the larger design.

## In the game

Open **Options > Graphics > Environment**. The **Materials** group contains
normal/bump strength, parallax or relief depth, relief steps and distance fade,
specular, gloss, roughness, metalness and static environment reflection controls.
**Water and reflections** contains refraction, waves, reflection and water tint.
Under **Graphics > Lighting**, **External map lights** selects `.rtlights`,
cookie strength and external coronas. Every control has help; dependent controls
are disabled until their parent is enabled. All values participate in the normal
graphics preset preview/load/save/cancel workflow. These settings apply live.
Only existing HDR/MSAA changes require Restart video.
Installing/replacing material archives requires restarting the engine (or video
for already discovered loose images). Missing environment resources disable
reflection contributions and show a disabled reason in the menu.

The development workspace also provides `Start-Materials.cmd`, which starts the
current Release build fullscreen and loads `Materials-preview`. The ordinary
Vulkan launchers now use the build in the public checkout too.

`Materials-preview` is an optional graphics preset. It leaves the keyboard,
audio and gameplay alone. It enables the new surface and water effects with
the existing baked-with-shadows mode. It does not select external realtime
replacement lighting automatically. Use **External .rtlights = 1** and **Map
lighting mode = 2** to try the downloaded lighting instead.

The material switch is independent of Competitive Visuals. Setting
`r_cv_materials 0`, `r_cv_waterrefract 0`, `r_cv_waterreflect 0` and
`r_cv_rtlights 0` disables the new paths. Ordinary missing materials retain the
original surface rendering. Setting the material switch off does not disable
the separate water or external-light features.

## Resources installed locally

- Hemebond **quake-textures v0.6** supplies optional bump, normal and gloss maps.
  The preparation tool builds 370 sidecars; 349 have nonconstant height. Only
  these channels are imported, never its diffuse replacements or glow overrides.
  [Author's repository](https://github.com/hemebond/quake-textures).
- Hemebond **quake-rtlights v1.0.2** supplies 48 map-light files, including DM6,
  and the supplied six-face light filters. These filters are not room reflections.
  [Author's repository](https://github.com/hemebond/quake-rtlights).
- Greg Zaal's **Dikhololo Night**, from Poly Haven, supplies a CC0 environment
  panorama. The tone-mapped JPG is reduced to 1024x512; this is a static specular
  environment, not HDR sky illumination.
  [Asset and license](https://polyhaven.com/a/dikhololo_night).

The installed files are `qw/ezv-materials-local.pk3` and
`qw/ezv-rtlights-local.pk3`. No original PAK, nQuake PK3, config.cfg or autoexec.cfg
is overwritten. Removing these two files removes the optional assets.
The script backs up only its own previous output when replacing it.

Reproduce with Python, Pillow and numpy:

```text
python tools/Prepare-Materials.py --game-dir PATH_TO_NQUAKE --cache PATH_TO_CACHE
```

The downloads are pinned by SHA-256. Both outputs embed source and conversion
notices; the cache also receives `installed-materials.json`. These local packs
are **not part of the public distribution**: redistribution terms for the
Hemebond content have not been established. The script and engine code have
their own GPL notices. Original asset authors retain their credit.

Hemebond maps target the original Quake textures. Their naming covers much of the
game, but compatibility with every nQuake replacement's painted detail has not
been established. E1M1 loads 66 material textures out of 81; DM6 loads 7 out of
12 in this development installation. The QRP normal pack was not required or
silently substituted with diffuse-generated pseudo-normal maps. These resources
are a working, verified input set, not a claim that they are the best possible
art for every surface.

## Material format

Sidecars use `materials/<map>/<texture>_nh.png` and `_props.png`, with fallback
to `materials/<texture>_nh.png` and `_props.png`. Map names omit `.bsp`.
Animated brush textures use each frame's texture name. Optional MDL skin sidecars
use `materials/models/<skin-identifier>_nh.png` and `_props.png`, for example
`backpack_0`. Translated player skins need matching identifiers/resources;
this work does not supply replacement player or weapon art. Viewmodel materials
retain legacy shading because weapon depth uses a separate compressed range.

| Image | Channels |
| --- | --- |
| `_nh` | RGB = tangent-space normal encoded 0..1; A = height (white high) |
| `_props` | R = specular mask; G = roughness; B = metalness; A = flags byte |
| flags | bit 0 material present; bit 1 valid height; bit 3 explicit static mirror |

All four channels are numerical data, including alpha. `TEX_DATA` prevents
the legacy Vulkan uploader from premultiplying RGB by alpha. Normal and property
images also bypass gamma adjustment. A flat fallback and a properties image
with zero flags preserve uncovered surfaces. Geometric normals remain separate
for SSAO, world edges and shadow bias.

The preparation script can also import authored PNG channels with
`--material-dir DIR`: `<texture>_normal`, `_height`, `_roughness`, `_metalness`,
`_specular` or `_orm`. ORM imports G roughness and B metallic; AO is not consumed
by this version. Normals use +Y tangent space; flip an authored -Y normal input
before importing. Normal alpha is never assumed to be height. `--overrides JSON`
accepts explicit specular/roughness/metalness constants in 0..1 and `mirror:true`:

```json
{"metal5_2":{"roughness":0.35,"metalness":0.7},
 "custom_mirror":{"roughness":0.06,"mirror":true}}
```

Use overrides only for deliberately authored materials. No automatic conversion
of brightness or filename into metalness is applied. Legacy `_gloss` grayscale
is a reflection mask; absent roughness uses an explicit 0.65 fallback. Gloss
response scales highlight width separately. Height-derived normals use wrapped
central differences; shader normal strength is independent of depth offset.

## Rendering and practical limits

- World and moving brushes use a derivative tangent frame, retaining UV scale
  and handedness. Supported alias surfaces use interpolated geometry and normals.
  Parallax offsets UVs; relief uses 8–48 steps and five binary refinements, with
  grazing-angle and distance fades. Neither changes geometry or collision.
- GGX direct highlights, Schlick Fresnel and metal/rough parameters use the
  **existing selected lights**. Normal mapping cannot recover the missing light
  directions from Quake's ordinary baked lightmaps. Purely baked areas therefore
  show most material detail through environment reflections or added live lights.
  This is hybrid legacy/PBR shading, not a relighting of the whole game.
- Competitive Visuals lighting styles act on diffuse irradiance before it is
  multiplied by the surface texture. They do not quantize the finished albedo
  or reflected highlights. MAT-STYLE-001 corrected the earlier material path
  which flattened painted detail when Soft Cel/Gradient lighting was enabled.
- Static reflections and mirror-marked materials sample the supplied panorama.
  Roughness uses its mip chain as an inexpensive blur. It is not a GGX-prefiltered
  scene probe, and it does not show the current room or moving players. Planar
  mirrors, reflected water cameras and captured room probes were excluded with
  secondary camera views.
- Water captures the resolved opaque scene **after models/effects and before
  transparent water**, then resumes with both colour and depth preserved.
  Refraction samples this copy; procedural wave normals drive distortion and
  Fresnel reflection. Tint blends existing water colour into the captured scene.
  Refraction works with SDR/HDR and without/with MSAA. The HUD is excluded.
  It has no offscreen information or depth-derived absorption. Distorted samples
  can stretch silhouettes; screen boundaries clamp. Water visibility still
  follows the map's ordinary visibility data. Multiview disables refraction;
  static reflections remain available. Lava/slime retain their old treatment.
- Material descriptors and water copies are owned per in-flight frame. They are
  updated only after that frame's fence and before their first draw. Water's
  resumed pass loads depth; the ordinary terminal pass can still discard depth
  and multisample colour. Emission overlays use a separate four-set layout and
  the same displaced material UVs as their base surface, retaining glow alignment.

## External lights

`r_cv_rtlights` is 0 for BSP, 1 for external with BSP fallback, or 2 for external
only. External files replace the BSP candidate list; explicit `.vklights` remain
additive. A malformed-only external file falls back to BSP in mode 1.

The parser accepts XYZ/radius/RGB/style and optional cubemap, corona, Euler angles,
corona size, ambient/diffuse/specular scales and mode flags. `!` disables shadow
casting; zero radius is a disabled light. Finite values, integer styles/flags,
paths, file size and counts are checked. Invalid lines and overflow are reported.
Normal/realtime flags follow map-lighting mode 1/2. Files above 2 MiB are rejected.
Loose map-light files take precedence over packaged files, matching image
overrides. Cookie registries use the same order and have an 8 KiB limit.

The imported cookie atlas supports 32 named filters, with 128px faces, rotated
using the light's Euler angles. Its face conversion follows DarkPlaces'
rt/lf/ft/bk/up/dn convention. Missing cookies use white and are counted in the
console. Coronas use the existing corona texture/blending and a line-of-sight
test; their style, colour, size and intensity come from the file.

**The existing 256 candidate / 8 selected light limits remain.** Shadow and
illumination budgets have not been separated. External realtime lighting can
therefore change as selected lights change, and large maps report overflow.
Use baked lighting for stable coverage. This is format support within the
existing renderer, not DarkPlaces/FTE lighting parity or clustered lighting.

## Verification

The reproducible checks are `Test-RTLights.c`, `Test-Materials.ps1`,
`Test-MaterialLights.ps1`, `Test-MaterialMenus.ps1`, `check-material-images.py` and
`make-test-materials.py`, alongside the existing Vulkan runtime/multiview tests.
`Test-MaterialLighting.ps1` also checks that neutral material effects preserve
the existing texture/lighting response on E1M1, DM4 and DM6, with styling off/on
and SDR/HDR. Its 12 image comparisons allow only 8-bit rounding differences.
Synthetic reflectance masks intentionally make each material control observable;
they are confined to isolated test profiles and are not installed in the game.
Final commands/results are recorded in `provenance/materials-validation.json`.
Windows AMD integrated graphics is the local test platform. NVIDIA, Linux Vulkan
and macOS/MoltenVK runtime acceptance still require their respective hardware.

The 36-case Debug matrix, 20-control Release menu tests, cookie/corona image
tests, missing-asset comparisons and 0/2/4/0 multiview regression passed. The
final emission-UV alignment update builds in Debug/Release and all 25 SPIR-V
modules validate. Its final 36-case Release matrix now also passes, including
23 image comparisons, HDR/SDR and MSAA video restarts and normal exit, without
Vulkan validation errors (`materials-ime-recovered-release`). The final
0/2/4/0 multiview rerun also passes (`materials-ime-recovered-multiview`). Earlier attempts
stalled in Windows text-input services during SDL window destruction
(WIN-IME-001). Restarting the verified current-session ctfmon process with AWK's
approval recovered this host session. Failed logs and the native stack remain
in the validation record; no permanent OS fix or engine workaround is claimed.

After MAT-STYLE-001, the 24-case neutral-material regression and the full
36-case Release material suite both pass (`material-lighting-fixed` and
`materials-style-fixed`). The new binary and image hashes are recorded in
`provenance/materials-validation.json`; earlier runs retain their original scope.
