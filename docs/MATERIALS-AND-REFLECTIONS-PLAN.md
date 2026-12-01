# Materials, reflections and external lights

Status: original full technical plan, revised by the user on 2026-09-24. Written by OpenAI Codex on 2026-09-24
at AWK's request. Baseline: `1cb04809fe61905667565f5d7a741395db2bb564`.
AWK requested the feature scope; the architecture, sequencing and proposed tuning
below are Codex's design. Resource creators retain their authorship. No donor
engine code or resource pack has been added to the distributable by this plan.

## Approved implementation scope (2026-09-24)

AWK subsequently excluded illumination/shadow-budget separation and secondary
camera views. The implemented subset and its concrete limits are documented in
[Materials and water](MATERIALS.md). The sections below remain the original full
design, not a claim that excluded work was completed. In particular, clustered
lights, captured probes, planar water cameras and live planar mirrors are outside
this implementation. Existing bounded lights feed the materials; a downloaded
static panorama supplies environment and mirror-material reflection. Water uses
one copy of the existing opaque view. Optional source maps were downloaded and
converted into local sidecar packs without replacing nQuake diffuse resources.

## 1. Outcome and boundaries

Add bump/normal mapping, separate specular and gloss controls, parallax and relief
mapping, reflected/refracted water, planar mirrors, environment reflections,
metallic/roughness materials and DarkPlaces/FTE `.rtlights` loading to the existing
Vulkan raster renderer. None requires RTX. Preserve existing Quake gameplay,
networking, personal configurations and original PAK files.

Use a shared material and lighting implementation rather than independent effects
that each reload images or add another copy of the lighting. Retain the current
renderer as the fast fallback for surfaces without materials and when effects
are disabled. Existing Balanced settings remain intact during development; new
preview profiles make comparisons explicit. OpenGL visual parity and the paused
RTGL1 backend are outside this work.

glTF model loading is not required: BSP, moving brushes, MDL and MD3 can use these
materials. A future glTF loader can populate the same material representation.
Geometric displacement, general portal gameplay, SSR, temporal denoising and
automatic conversion of arbitrary color images into physically accurate materials
are separate future features, not requirements hidden inside this plan.

## 2. Resource acquisition and selection

"Best" means alignment with the selected color texture, useful detail, appropriate
Quake appearance, coverage, predictable performance and documented provenance.
Resolution alone is not a ranking. Final visual ranking requires in-engine tests;
the source selection below is a researched shortlist, not an image-quality verdict.

### Sources and concrete downloads

| Source | Acquisition | Intended role | Known limitation / next check |
|---|---|---|---|
| QRP map textures v1.00 + normal-map add-on v1.00 | Try the [original project](https://qrp.quakeone.com/downloads/); it timed out during research. Fallback: [preserved named packages](https://www.moddb.com/games/quake/addons/quake-revitalization-project-map-normal-map-and-item-textures), or [Baker55's normal-map mirror](https://www.moddb.com/mods/darkplaces-classic-set/downloads/qrp-normalmap-textures-add-on-v-1-00-pk3). | Primary candidate for the high-detail Quake material set, as matched color/normal pairs. Download `QRP_map_textures_v.1.00.pk3`, `QRP_normalmap_textures_add-on_v.1.00.pk3` and their readmes. | Not downloaded/inspected here. Verify creator notices, actual texture coverage, tangent convention and whether alpha contains useful height. Compare with nQuake's color textures before enabling overlays. |
| [hemebond/quake-textures v0.6](https://github.com/hemebond/quake-textures/releases/tag/v0.6) | [tex-hemebond-v0.6.pk3](https://github.com/hemebond/quake-textures/releases/download/v0.6/tex-hemebond-v0.6.pk3), 3,700,806 bytes. Source commit `4eb448c1511425e23911d66157ad805eb01780d0`. | Original-texture-compatible bump/gloss set; deterministic importer fixtures and fallback where alignment is verified. | Audited locally: 370 bump images (349 varying), 370 gloss images (109 varying), 10 normal images and 80 glow images. Counts are files, not unique surfaces. It also contains color replacements: never mount it wholesale over nQuake by default. No readme/license file was found inside this archive. |
| FCZ's QRP gloss add-on | Locate the creator's original release and a verifiable surviving archive after acquiring QRP. | Optional candidate for gloss aligned to QRP. | Historical references found; no verified artifact or rights record yet. Not a dependency or promised download. Use authored masks/constant parameters if unavailable. |
| [hemebond/quake-rtlights v1.0.2](https://github.com/hemebond/quake-rtlights/releases/tag/v1.0.2) | [rtlights_hemebond_v1.0.2.pk3](https://github.com/hemebond/quake-rtlights/releases/download/v1.0.2/rtlights_hemebond_v1.0.2.pk3), 6,159,470 bytes. | First `.rtlights` acceptance set: 48 light files, including DM1–DM6, plus light cubemaps. | Audited archive, not installed. Compare its DM6 positions with the installed map variant. The current source tree has additional mods; pin the release initially rather than assuming all current files are in it. |
| [Demonvein/Romi](https://github.com/Demonvein-Romi/rtlights4quake) | Source archive at commit `390b6a5fc58f073709ba5d20ac95ee60a5b2e777`; retain README and creator credits. | Alternative campaign atmosphere: 32 `.rtlights` files in the inspected tree, plus light cubemaps. Compare E1M1/E1M2 with hemebond; select per map. | Do not advertise this as the DM6 set; no DM1–DM6 filenames were present in the inspected tree. Do not combine both sets on the same map. |
| [Poly Haven](https://polyhaven.com/textures) / [ambientCG](https://ambientcg.com/) | Pin individual asset IDs, image variants, license text and hashes after visual selection. Use 1K–2K downloads first. | CC0 material test surfaces and selectively authored metal/stone/water replacements; useful reference for roughness and metalness. | Generic PBR surfaces do not automatically align to Quake motifs, buttons or trim. No mass substitution. Use consistent color, normal, height and roughness from one set. |
| Project-authored water/probes | Generate tileable wave normals, BRDF lookup data and map cubemaps through reproducible tools. | Stable water input and environment lighting that actually depicts the map. | Record generator settings and authorship. Map-derived captures remain local cache when based on commercial game data. |

The two audited PK3 files are stored only in the workspace's
`cache/material-plan-audit`, outside the public checkout and active game search
path. Hashes and counts are recorded in
[the research inventory](../provenance/material-plan-research.json).
The installed nQuake data inventory found no material-map or `.rtlights` files;
its `textures.pk3` contains 730 JPG and 12 PNG images, plus directory entries.

### Acquisition procedure (MAT-00)

1. Download into a staging cache, record the exact source URL, version/commit,
   byte size, SHA-256, original author, readme and distribution terms. Preserve
   originals. A public GitHub repository alone is not a resource redistribution
   grant; unresolved terms mean download-only/local testing, not installer bundling.
2. Produce an inventory of channels, dimensions, image ranges, constant maps,
   duplicate names, texture animation frames and case differences. Treat height
   as absent unless its channel semantics are verified. JPEG height is usable but
   may have compression steps; any filtering is an explicit conversion.
3. Match to the *winning* installed base texture, including map-local overrides.
   Report material-name coverage on DM6, DM3, E1M1 and E1M2, plus visual alignment
   of seams/buttons. A matching filename is insufficient evidence of alignment.
4. Create two isolated selections: `Original enhanced` using original-aligned
   maps, and `QRP enhanced` using QRP-aligned maps. Keep existing nQuake imagery
   where matched; offer explicit replacement of a whole material where not.
5. Import only approved channels into an optional material overlay with a
   manifest. Do not overwrite `textures.pk3`, original PAKs, autoexec.cfg, player
   binds, or current graphics defaults. Never execute scripts found in asset packs.
6. Validate appearance before declaring a selected pack "best". Publish the
   coverage report and unresolved gaps; an absent map uses a neutral fallback.

## 3. Existing renderer constraints

- `src/vk_world.c` and `vk_world_lightmapped.frag` currently bind color, lightmap,
  detail and caustic textures. No material normal/specular/height sampler exists.
- `vk_shadows.glsl` reconstructs a geometric normal and combines lighting into
  color. Material shading needs explicit light direction and separate diffuse,
  specular, emission and shadow visibility terms.
- `src/vk_shadows.c` has 256 map-light candidates and eight selected lights. The
  selection currently controls realtime illumination as well as shadows. Simply
  feeding a large `.rtlights` pack into those eight slots would lose lighting.
- Scene/shadow/dynamic buffers contain fixed four-view indexing. Reflection
  cameras must not be implemented by recursively calling `VK_RenderView` and
  reusing those slots. That risks the descriptor and multiview bugs already fixed.
- `vk_hdr.glsl` conditionally decodes color when floating-point HDR is active.
  New materials must compute lighting in linear space even with HDR disabled,
  with one encoding at the LDR boundary. Do not double-decode SRGB images.
- The DM6 baked-shadow fix must survive: do not reapply static world occlusion
  to a baked lightmap using a camera-selected subset of lights.

## 4. Material representation and loading (MAT-01)

Add a backend-neutral, bounded material loader (`r_materials.c/.h`, proposed)
and Vulkan material resources (`vk_materials.c/.h`, proposed). Extend existing
`r_texture.c`, `vk_texture.c`, world/model loading and shader build registration.
Use explicit ownership and a monotonically changing resource generation for
reloads. Do not put mutable GPU handles inside shared immutable pack metadata.

Each material carries:

- color/emission references and their color spaces;
- tangent-space normal, strength, Y convention and optional height channel;
- explicit height image/channel, height scale in world units and zero/bias level;
- workflow: legacy, specular/gloss, or metallic/roughness;
- specular reflectance/color, gloss semantics, roughness and metallic factors/maps;
- reflection/probe flags, liquid or mirror classification, opacity/alpha test;
- source pack, expected base texture identity, animation and UV rules.

Support a versioned, declarative manifest such as `materials/<pack>/manifest.json`.
The exact schema becomes a MAT-01 artifact; it is not a Quake command script.
Selectors include game/map/texture name and optional BSP/base-image hashes.
Quake names such as `*water`, `+0button`, map overrides and animated frames must
not be normalized away. Resolve the active material pack explicitly; use existing
game search precedence *within* that selection, not a merge of every installed pack.

Source suffix adapters cover `_norm`, `_normal`, `_bump`, `_height`, `_gloss`,
`_specular`, `_roughness` and `_metallic`, but the manifest wins. Preserve original
images and generate canonical data under a content-addressed cache. A reload
invalidates that generation only after GPU owners finish using it.

Canonical GPU channels: normal XY/XYZ, height, roughness, metallic, occlusion,
and optional RGB specular. ORM follows R=occlusion, G=roughness, B=metallic when
that packing is used. Missing AO=1, metalness=0, normal=(0,0,1), height=constant.
Unmapped legacy surfaces remain on their old shader, rather than gaining gloss
merely because the feature was enabled. Factors can represent constant maps
without allocating textures. Preserve fullbright masks as emission.

Color/emission use the appropriate color decode; normal, height, roughness,
metallic and numerical masks are linear data. Legacy specular-color inputs have
an explicit color-space rule. Importer metadata specifies channel and sign;
never infer height from arbitrary normal-map alpha or metalness from brightness.
Generate wrap-aware normal mips, renormalize after sampling and add roughness
filtering to suppress distant specular sparkle. Use PNG/TGA initially; add DDS/BC5
or BC7 only with format capability checks and a portable uncompressed fallback.

Use persistent bounded material descriptor sets as the first implementation.
Consolidate layouts instead of appending one descriptor set per effect, and
validate descriptor counts, uniform alignment and push-constant limits on Vulkan
and MoltenVK. Material tables belong in buffers; do not grow the already large
world push constants. World bindless remains an optional measured optimization,
not a prerequisite. Specialize a small number of workflow/depth variants to avoid
combinatorial pipeline growth.

## 5. Bump, normal, specular and gloss (MAT-02)

Construct a tangent frame for BSP faces from the plane normal and texture axes,
orthonormalizing and retaining handedness/UV scale. Handle mirrored/rotated UVs
and moving brush transforms. Alias/MD3 meshes need tangent generation and normal
interpolation consistent with their animated positions, including seam splits.

For a height-only material, derive a tangent normal from wrap-aware height
gradients at load/import time; retain the height for parallax. Express strength
in world units so a 2K texture does not become rougher than the same 256px texture.
Prefer an authored normal where available. Do not stack a derived normal on an
authored one unless that layering is explicitly requested.

Keep two normals: the geometric normal for visibility, bias, SSAO and competitive
world edges; the shading normal for diffuse/specular lighting. Fine material
detail must not turn competitive outlines or SSAO into noisy texture outlines.

Specular controls reflected intensity/color; gloss controls highlight width only
when the source format actually defines it that way. In legacy DP-style packages,
`_gloss` RGB can instead be the reflection mask and alpha the exponent control.
The adapter must implement the source convention, with an explicit exponent
fallback when alpha is absent. Never universally apply `roughness = 1 - gloss`.
That conversion is permitted only for a declared normalized smoothness map.

Use a shared linear-space material BRDF, retaining an RGB F0/specular-gloss workflow
alongside metallic-roughness. Preserve legacy reflectance masks instead of trying
to recover metalness from them. Validate scale/exponent conversion against a
simple reference sphere/plane and document approximation where models differ.

### Baked lighting versus new direct lighting

Ordinary Quake lightmaps contain irradiance without reliable per-pixel incoming
direction. They cannot produce correct normal-mapped bumps by multiplying another
normal into the baked color. Initially retain baked diffuse and add directional
material response from actual realtime lights, plus environment specular later.
Map-derived specular-only lights may enrich the baked mode without adding their
diffuse term a second time. Normal mapping is consequently less visible in purely
baked areas without such lights; explain this in the menu and debug overlay.

Realtime replacement uses the complete imported/direct light list and material
normals. Do not silently erase baked bounce and call the result equivalent.
Directional lightmaps or a later light-grid import can improve the baked case,
but are not required for the first material release.

## 6. External lights and scalable lighting (MAT-03)

Implement `maps/<map>.rtlights` with the DarkPlaces parser semantics as the format
reference. Keep existing BSP lights and additive `lights/<map>.vklights` support.
Modes: `BSP`, `External when available`, `External only`; one named external pack
per map. External files replace the BSP static-light list by default; additions
from `.vklights` are explicit to avoid doubled fixtures.

Support the short form (XYZ, radius, RGB, style) and optional quoted cubemap,
corona, Euler angles, corona size, ambient/diffuse/specular scales and flags.
Honor `!` as no-shadow and preserve normal/realtime-mode flags. Omitted-field
defaults follow the reference: corona=0, angles=0, corona size=0.25,
ambient=0, diffuse=1, specular=1, flags=realtime. Values above RGB 1 are valid.
Validate finite values, ranges, paths, style indices, file sizes and light counts;
bad input gets a filename/line diagnostic and a defined fallback, not a crash.
Do not silently truncate a valid package at the current 256-light boundary.

Cubemaps referenced by a light are **light projection/filter textures**, not
environment reflection probes. Implement their direction, rotation and intensity
mapping, as well as coronas through the existing corona renderer with depth
occlusion. Missing cookies fall back to white with a diagnostic. Unknown extension
fields are reported; unsupported behavior must not be described as full support.

Split `light_id` from `shadow_slot`. Keep an SSBO of visible lights and use a
clustered forward light list (initial target 16x16 pixel tiles, 24 depth slices,
to be profiled), with conservative assignment for transparent water too. Start
with a small brute-force reference path to test the cluster result. Handle cluster
overflow with a correct full-list/batched fallback; never drop lights invisibly.
Use a checked map limit, initially 4096, and make a rejected oversized pack explicit.

The existing eight-light budget becomes a dynamic shadow update budget, not the
entire illumination budget. Add a separate static-world shadow cache for map
lights, stable IDs, dirty tracking and per-light resolutions; combine static
occlusion with updated entity occlusion. Pressure first reduces resolution/cache
quality. A temporarily unshadowed light must be counted as degraded (possible
light leakage), never sold as equivalent to a fully shadowed result. If an ordinary
target map cannot retain necessary static occlusion within the chosen preset,
that preset fails acceptance or falls back visibly to baked lighting.

Ordinary surface light assignment may use conservative BSP/light bounds, but
must not be tied to camera-nearest ordering. Keep legacy client dlights excluded
from CPU lightmap accumulation exactly when their energy is handled by the new
GPU path. Shadow-only baked mode retains the SHADOW-003 entity-only rule.

Diagnostics: loaded/active lights, shadowed/unshadowed lights, cache misses,
cluster overflow, update cost and selected source. Test camera motion on DM6
specifically for brightness switching, light loss and wall leakage.

## 7. Secondary views and environment reflections (MAT-04)

Introduce an explicit `vk_view_context_t` for camera matrices, clip plane, target,
viewport, pass flags, visibility lists, light lists and frame-owned buffers.
Allocate camera resources from a bounded per-frame pool; remove assumptions that
all cameras map to the four spectator-view slots. A secondary view does not advance
simulation, particles, audio, lightstyles, demo playback or the main camera state.

Scene collection/draw entry points must accept a view context. Reuse geometry,
immutable textures and safe shadow cache entries; never mutate a descriptor set
already referenced by a recorded command buffer. Reflection captures suppress
HUD, first-person weapon and recursive captures. Render player world models when
available and appropriate. Share emission/exposure conventions with the main view.

Environment reflection starts with explicitly positioned map probes, not one
global cubemap that leaks every room into every other room. Generate probes from
static map geometry at map load or via a local cache builder. Store bounds and
use box-projected lookup plus blending between nearby valid probes. Prefilter
cubemaps for roughness; maintain linear radiance and a matching BRDF lookup table.
Cache key includes BSP, material pack, lights and renderer format/version.

Runtime updates are bounded (initially at most one face per frame) and optionally
include moving entities. Show complete previous probes while updating; swap a
complete filtered generation, not a mixture of old and new cube faces. Mark this
as an approximate delayed reflection, distinct from current-frame planar mirrors.
Do not use the `.rtlights` cookie cubemaps as room reflections.

## 8. Metallic and roughness shading (MAT-05)

Use GGX distribution, Smith visibility and Schlick Fresnel in linear space.
For metallic-roughness inputs, derive dielectric/metal F0 and diffuse weighting
from the workflow; roughness changes both direct highlights and environment
reflection filtering. Set a small roughness floor and validate energy behavior.
Use the same functions for world, moving brushes and supported model materials.

Accept explicit roughness/metal maps, packed ORM and scalar overrides. A generic
material may provide constants even without maps. Uncovered Quake surfaces keep
their legacy path; do not classify every bright texel as metal. Treat painted/rusted
metal as a material-authoring question rather than a filename heuristic.

Legacy Quake/QRP colors may contain painted lighting. Keeping those colors while
adding a modern response is a deliberate hybrid, not automatically physically
accurate albedo. The optional authored PBR selection can replace whole materials;
it must be visually reviewed independently of `Original enhanced`.

Linear floating-point HDR gives the best result, but material toggles must not
silently change the user's HDR setting. Implement linear lighting and correct
output encoding in the LDR path too; explain clipping of very bright values.
Apply exposure/tone mapping once after composition, and preserve emission/bloom
selection. SSAO should not indiscriminately darken direct specular highlights.

## 9. Parallax and relief mapping (MAT-06)

One mutually exclusive depth selector: `Off`, `Parallax`, `Relief`. Normal/bump
mapping remains independently adjustable. A material needs verified height data;
normal-only materials get normal mapping and a clear "height unavailable" status.

- Parallax: a cheap view-dependent height/UV offset with bounded displacement.
- Relief: bounded linear height-field intersection search, then binary refinement;
  initial tiers are 8–16 / 16–32 / 24–48 search steps and 3–5 refinements. These are
  starting quality budgets, not performance promises. Optional local height-field
  self-shadowing is a separate advanced toggle and budget within this stage.
- Fade depth effects by projected texel size, distance and grazing angle. Use
  stable gradients/LOD for displaced samples, and preserve wrapping or clamp rules.

Apply the same displaced UV to color, normal, specular, roughness and emission.
Keep BSP lightmap UVs, collision, geometric depth, silhouettes and shadow bias
unchanged initially. This is apparent surface depth: deep cavities at silhouettes
remain an approximation. Do not apply it to water, sky or sprites; alpha-tested
surfaces require an explicit material opt-in and corresponding edge tests.
Height reference, sign and world-unit scale must match between the two modes.

## 10. Refraction and water composition (MAT-07)

First separate opaque and liquid draw submission in `vk_world.c`. After opaque
world/models and the chosen geometric SSAO composition, retain resolved scene
color and linear depth for refraction. Sample a different image from the current
render target: no read/write attachment feedback. Preserve the resolved source
when resuming MSAA; the prior discard/store optimization must be conditional on
these new consumers. Use an auxiliary sampleable depth pass if the device cannot
provide the required depth resolve/sampling format.

Water combines two scrolling tangent wave normals, refracted background and
reflection with view-dependent Fresnel (water IOR approximately 1.333). Use depth
to bound screen-space offsets at foreground edges and estimate absorption/tint
through the water. Document missing off-screen/hidden layers: this is screen-space
refraction, not ray tracing. Fallback outside a valid sample is the undisplaced
background/tinted legacy water, never unrelated edge pixels.

Preserve Quake's original water color/texture influence as a separate strength.
Depth-aware shore fading and an optional bounded ripple map provide detail without
new map geometry. Underwater camera transitions must switch medium consistently.
Liquid type is explicit: lava stays emissive and opaque by default; slime and
teleporters do not silently inherit clear-water settings.

Initial refraction captures opaque content; transparency/particles behind a liquid
need explicit sorting/composition tests and cannot be promised by that first pass.
Use back-to-front liquid groups and a bounded layered path for common overlapping
water surfaces; otherwise retain a documented legacy fallback. HUD and viewmodel
are composited after liquids. Apply bloom and final tone mapping only once.

## 11. Planar reflections and mirrors (MAT-08)

Group visible coplanar liquid/mirror surfaces, rank by screen coverage and assign
bounded capture targets. Mirror the camera about the plane, flip winding, apply
a validated plane clip and compute visibility for the reflected camera. Support
sloped planes and moving-brush mirror transforms. Do not reuse the main view's
frustum/PVS blindly. Clip-distance support is optional; provide an oblique/fragment
clip fallback tested against the Vulkan projection conventions.

Water selects planar reflection when budgeted, otherwise a valid environment
probe. Mirrors are explicit manifest/map-surface assignments with roughness/tint;
do not convert every metal texture into a mirror. Rough mirrors filter the capture.
Recursive depth is one initially: a mirror seen in another mirror uses its probe
or defined fallback. Resize targets only at safe lifetime boundaries and use
hysteresis in capture assignment so surfaces do not flicker as selection changes.

On network games use only entity state the server actually sent and honor ruleset
restrictions. Missing actors outside the transmitted visibility set cannot be
reconstructed by a reflection shader. Water visibility across sealed PVS boundaries
also depends on map VIS/server policy. Do not patch user BSPs or enable a cheat
visibility override to make a reflection screenshot look complete.

Proposed starting budget: Balanced half-resolution capture, one current-frame
plane; Athmospheric half/full resolution and two planes; Ultra competitive no
secondary captures. Profile each camera including light/shadow work: a half-size
target still pays geometry and submission costs. Static probes do not substitute
for verifying current moving objects in a planar mirror.

## 12. Menus, presets, diagnostics and fallbacks (MAT-09)

Use the current native Graphics widgets and CFG preset mechanism, not a separate
material menu framework. Proposed controls (names finalized during implementation):

| Existing category | Controls |
|---|---|
| World and textures | Material pack, normal strength, height/depth mode, depth amount/distance/quality, relief self-shadow strength, water mode/tint/waves/refraction/absorption/ripples, explicit mirror enable |
| Lighting and shadows | Material workflow, specular strength, gloss/roughness adjustment, metalness map strength, external light source, light intensity, probe/planar reflection quality/distance/update budget, static/dynamic shadow budgets |
| Image quality | Existing HDR/exposure/MSAA; show dependencies without duplicate controls |
| Competitive clarity | Existing styling; optional suppression of material microdetail, with geometric outlines and team highlights unchanged |

Every visible control has contextual help, an actual shader/resource effect and
a disabled reason when unavailable. Dependent children are grouped/greyed out.
Show source coverage (normal/height/specular/PBR), cache/quality fallback and
requested versus active settings. Numeric factors update live; pack changes stage
resources then commit at a safe boundary. If a change requires video/map restart,
show that before applying it. A failed staged load leaves the previous pack active.

All controls are registered in the declarative graphics preset allowlist and
category scopes. Preview/cancel/save must restore scalar settings *and selected
resource generations* safely. Keep arbitrary includes/commands out of preview.
Do not modify autoexec.cfg or keyboard profiles.

New preview presets start as:

- Balanced candidate: matched normals, controlled specular, no relief, static
  probes and half-resolution water reflections if measured cost is acceptable.
- Ultra competitive candidate: no parallax/relief/captures, restrained or disabled
  specular, existing clarity controls; no hidden rendering cost for disabled work.
- Athmospheric candidate: matched materials, relief near the camera, richer water,
  planar mirrors and an explicitly selected external lighting pack.

These are proposals; preserve existing shipped/user preset values until measured
results justify a deliberate preset revision. Never automatically equate
"Athmospheric" with an unbounded light/capture budget.

## 13. Implementation sequence and acceptance gates

| ID | Deliverable | Gate before advancing | Relative size |
|---|---|---|---|
| MAT-00 | Acquire/pin/inventory candidate assets, matching and rights records | Repeatable manifest; no active-data changes; four-map coverage and alignment report | Small–medium |
| MAT-01 | Declarative material loader, channel conversion, lifetime/descriptor infrastructure | Missing/malformed inputs safe; animation and map overrides correct; feature-off baseline unchanged | Large |
| MAT-02 | Normal/bump plus specular/gloss, world/brush then model materials | Moving-light response visible, correct tangents/strength, no baked diffuse double count | Large |
| MAT-03 | Full `.rtlights` parsing, complete light lists, clusters and separate shadow caching | DM6/campaign fixtures; no dropped lights or motion-dependent dimming; flags/cookies/coronas verified | Large |
| MAT-04 | Secondary-view contexts and bounded environment probes | No cross-camera resource overwrite; probe seam/room/capture-cache tests | Large |
| MAT-05 | Metallic/roughness direct + environment shading | Correct roughness/metal ramps, energy/encoding checks, HDR and LDR verified | Medium–large |
| MAT-06 | Parallax and relief modes | Correct signed height, grazing/edge/mip behavior, bounded step cost | Medium |
| MAT-07 | Refraction, liquid composition, absorption and ripples | Foreground rejection, underwater crossing, overlapping liquid fallback, MSAA correctness | Large |
| MAT-08 | Planar water reflections and mirrors | Moving/sloped planes, winding/clip/PVS, main-view isolation and budget fallbacks | Large |
| MAT-09 | Complete menus, presets, regression/performance validation and optional packaging | Every control has effect/evidence; distribution provenance complete; supported-platform gates explicit | Medium–large |

Add controls and focused tests with each feature rather than postponing all UI to
MAT-09. MAT-06 can follow MAT-02 without waiting for probes/PBR; otherwise follow
the table's dependency order. These are engineering-size estimates, not calendar
or FPS commitments. The largest changes are light/shadow separation and secondary
views; bump-map loading alone is not the bulk of this project.

## 14. Verification and performance criteria

Use synthetic, redistributable material/lighting fixtures for unit/image tests;
keep copyrighted game captures and material archives outside the public source.
Record baseline CPU/GPU timings before changing the renderer. Extend existing
`tools/Test-Shadows.ps1`, `Test-Shadow2.ps1`, `Test-ShadowMultiview.ps1`,
`Test-ShadowMenu.ps1`, `Test-ShadowCombat.ps1`, `Test-MotionRuntime.ps1` and
`Test-PublicProfiles.ps1` rather than replacing their historical evidence.

Required cases:

- Loader: paths/case, frame animation, normal Y, height channel/sign, constant
  maps, linear/SRGB decode, malformed files, missing maps, staged reload failure.
- Material: flat versus perturbed normals under a moving light; rotated/mirrored
  UVs; MDL interpolation/MD3 seams; specular intensity versus width; roughness and
  metal ramps; disabled effects genuinely skip their GPU work.
- Depth: a controlled stepped height field; relief/parallax visibly differ;
  grazing views, wrapping boundaries and distant mips do not swim excessively.
- Lighting: `.rtlights` short/full syntax and flags; cookie rotation; styles;
  >8 lights; overflowing clusters; missing cookies; BSP/external source switching;
  comparison of brute-force and clustered light assignment.
- Regression maps: DM6 motion/radius case, DM3 water, E1M1 mixed materials/doors,
  E1M2 liquids; an authored fixture for mirrors, sloped water and multiple planes.
  Verify the actual map revision before attributing mismatched lighting to code.
- Render lifecycle: MSAA off/2x/4x, HDR on/off, AO/bloom combinations, screenshots,
  resize/alt-tab/vid_restart, map switch, demo seek and 0/2/4/0 multiview. Secondary
  captures must not change main-view competitive edges, player highlights or HUD.
- UI: keyboard/mouse controls, help, dependency greying, active/requested values,
  preview/Cancel/Apply/Save/restart and persistence across relaunch.

Performance protocol: Release without validation; same demo, config, resolution
and asset selection; warm caches; at least five measured runs; report medians,
frame-time distribution, CPU and per-pass GPU times, VRAM and cold-load cost.
Test 720p and 1080p on the development Radeon iGPU; later RTX 3060 raster testing
is a separate hardware result. Windows/Linux Vulkan and macOS MoltenVK require
their own visual/lifetime results; unavailable hardware remains an open gate.

Initial acceptance targets, to be checked against baseline noise: disabled
features within 3% of the old GPU/frame cost and no material-only VRAM allocations;
Balanced candidate within a 15% GPU-time increase over its matched baseline on
the development GPU. If exceeded, lower that candidate's depth/capture quality,
not the reported measurement. Athmospheric gets measured cost and hard memory/
update caps rather than a universal FPS promise. No validation errors, unresolved
resource lifetime failures or unexplained light loss qualify for release.

## 15. Source references and attribution work

- [FTE Vulkan wall shader](https://github.com/fte-team/fteqw/blob/master/engine/shaders/vulkan/defaultwall.glsl)
  and [water shader](https://github.com/fte-team/fteqw/blob/master/engine/shaders/vulkan/altwater.glsl):
  examples of existing material inputs and water composition, not a drop-in patch.
- [DarkPlaces light parser](https://github.com/DarkPlacesEngine/darkplaces/blob/master/r_shadow.c):
  reference for `.rtlights` layout/defaults; pin revision when implementing fixtures.
- [glTF 2.0 materials](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html#materials):
  channel conventions for interoperable material data; not a glTF-loader dependency.
- [Filament material/lighting reference](https://google.github.io/filament/main/filament.html):
  reference for BRDF and environment filtering. Implement against explicit tests;
  borrowing implementation code requires preserving its exact license/notices.

Future commits should identify user direction, Codex-written code, adapted donor
code and resource authors separately in the existing attribution/provenance files.
Pin exact donor commits before copying any code; no general statement that this
work is "ported from FTE" unless the recorded diff actually supports that claim.

Planning validation on 2026-09-24: current source read, two staged archives inspected
and hashed, candidate source URLs checked, documentation links/inventory checked.
No engine build, new effect test or performance result is claimed by this document.
