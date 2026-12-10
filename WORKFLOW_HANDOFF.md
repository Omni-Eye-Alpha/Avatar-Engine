# Avatar Engine — development workflow and ChatGPT handoff

**Handoff revision:** Studio Starter 1 · December 10, 2026  
**Audience:** a new creator and the ChatGPT conversation assisting them.  
**Companion archive:** `Avatar_Engine_Studio_Character_Free.zip` (extracts to `Avatar_Engine_Studio/`).

This is a curated engineering handoff from the recovered Avatar Engine / Vtuber Discussion history, the subsequent build conversations, creator feedback and inspection of the actual Laurel distribution source. It is not a verbatim transcript and does not claim access to every historical message or source asset. Treat the companion ZIP as the current source of truth for executable behavior. Prior test reports are historical unless reproduced. The creator's private OcNo avatars are intentionally absent from this starter.

## 1. Read this first if you are the new ChatGPT

You are assisting the creator of a local, native VTuber desktop application. The user should upload this document and the starter ZIP together. Inspect the ZIP, not just this summary. Ask about their own character, reference artwork, source 3D model and operating system as needed. Never assume their character is OcNo or that they use Linux if they say otherwise. Do not claim that the application is a universal avatar importer, that a raw GLB is already rigged, or that ChatGPT can test the recipient's local GPU from a remote container.

Operating agreement inherited from the original project:

- Preserve the last creator-approved working build. Work on a separate extracted copy and deliver changes as one complete, versioned ZIP, with a download link and exact installation commands. Never require blind asset transplants between revisions. Keep the previous build until the replacement is tested.
- Propose new features, accessories, sound effects, toggles and visual changes; obtain explicit approval before implementation. A brainstorming question is not authorization. Only change the approved scope. The new creator controls their own model and feature approvals.
- Be truthful about evidence: separate static source assertions, numerical geometry/asset checks, native headless tests, native graphical tests, live tracking/OBS tests and user-reported acceptance. No fabricated builds, tests, independent agents or background work. When blocked, identify the blocker and provide the best verified partial result.
- For terminal help, proceed one step at a time, use quoted paths, locate the actual ZIP with `find` rather than guessing, and never copy shell prompts/output into commands. Prefer a new ZIP over asking the user to patch source by hand.
- Prioritize authentic textures, correct silhouette and expressive performance over unnecessary new effects. Preserve the Aureate UI, gold laurel icon, scripture footer, one-renderer design and transparent OBS output unless the creator authorizes a redesign.
- The historical 50-role council is a simulated review framework, not actual staff, agents or expenditure. It consisted of 35 development/leadership perspectives, five oversight perspectives (Executive Chair, Skeptic, Champion, Equalizer, Outsider), and ten cinematic-rendering perspectives (lighting, AAA character art, look development, shaders, surfacing, cinematography, color science, real-time ray tracing, optimization and visual audit). It may be used as a checklist, not as a claim of independent review.

## 2. Project objective and approved architecture

Avatar Engine is a native Godot 4.4+ desktop application, initially developed for Bazzite/Linux. It presents a local 3D character stage with live VTube Studio tracking, cinematic lighting, manual framing, optional effects and transparent capture for OBS. There is no browser-first avatar editor and no separate avatar renderer in OBS. The native scene creates one SubViewport; the preview and optional output window reuse its texture. OBS consumes rendered RGBA frames through the local feed at `http://127.0.0.1:8765/`.

Design: gold/ivory Aureate interface with separate capture, stage, lighting/output and effect controls. Preserve Noir, Neon Soft, Neon Vivid, Cinema Studio, dramatic spotlight, light direction/intensity, zoom and pan, output alignment, and the John 3:16 ESV application-only footer. The gold laurel wreath is the application and shortcut icon. Do not put the UI, logo, footer or stage background into the transparent character feed unless requested.

The performance target is 30 application FPS; the inherited code has demand-driven OBS readback, a bounded latest-frame mailbox and a network thread. These are architecture facts, not a verified performance guarantee. Only render when needed where possible. Avoid duplicate renderers, second tracking connections, blocking network work and heavy unapproved physics. OBS is optional; VTube Studio is required only for live tracking. Godot is separately installed in the Linux distribution.

## 3. Recovered development history and lessons

| Phase | Prior work and decisions | Evidence / limitation |
|---|---|---|
| Early model work (through 026) | Reference-driven original character sculpt, materials, facial engraving, collar and expression deformation. Earlier 019 work reported 48 morphs and numerical deformation checks. | Historical reports; not a current release test. Preserve original sources, not just final mesh. |
| 049–053R3 | 049 facial milestone accepted as passable; vowels to revisit. 050 torso/collar follow-through; 051 framing. 053R3 was an approved rig baseline. Creator chose head-driven upper-body twist, lean, shoulder/collar and idle, not full arm/hand tracking; arms/fingers at rest. | Creator approval and historical context. Old private model not supplied. |
| 057–068 | 057 Aureate UI approved. 063 visual lighting approved. 066 failed to show the character; cause not established. Direction changed to native desktop Godot; 067/068 pursued one renderer, direct verified GLB, lighter cinematic lighting. | Do not portray earlier wrappers as completed native architecture. |
| 1.x native development | VTube Studio connection, mouth gain and smoothing, expression refinements, installer, transparent OBS Browser Source. 1.7 audit called for configurable host/port, discovery/reconnection and less overhead; 1.17 threaded RGBA output direction. | Inspect current source and retest; no universal public release claim. |
| 2.0 / 2.1 | Continued visual/rig refinements. Creator rejected unapproved accessories; explicit scope approval became mandatory. | Historical design process. |
| 2.2A2–A4R10 | High-fidelity source textures and rig refinements; authorized Occultus collection effects. Some builds relied on prior large assets, causing missing `rig_delta.bin`/sunglasses dependency issues. | Do not reintroduce cross-build dependencies. |
| A5 / A5R1 | Two characters, one renderer and tracker, independent Chibi rig and expression artwork. Third slot reserved. R1's expression material interfered with original PBR. | Original personalized build only. |
| A5R2 | Kept native GLTF StandardMaterial3D and original PBR, moved facial ink into a transparent next pass. | Six offline checks reported, native rendering then unverified. |
| A5R3–R5 | Added Chibi-specific wearable fit; R4 glasses scale increased 65%; R5 position moved lower/closer following screenshot feedback. | Character-specific geometry fit, not reusable coordinates for new models. |
| A5R6 | Generic enlarged eye atlas was misaligned above existing sockets, producing a double-eye appearance. Rejected by creator. | A visible failure despite passing offline atlas checks. Do not repeat. |
| A5R7 | Rebuilt from R5 using socket-aligned expression art and common coverage mask; actual model offline projection used for review. | Creator reported it worked beautifully; not a universal rig or independently benchmarked. |
| A5R8 | John 3:16 ESV footer centered below app controls, outside the OBS viewport. | Preserved R7 assets. |
| Final / All-in-One / Laurel | Consolidated exact character models and accessories, no prior-build dependence, Linux setup and gold laurel icon. Godot still external. The personalized archive is the creator's private master. | Clean extraction/launcher checks reported; recipient native testing and rights review pending. |
| Studio Starter 1 (this ZIP) | Starts with no character; removes both private character GLBs and private Chibi face atlas; reuses the existing compatible-rig CLI registry and retains the native app. Separate app name/shortcut/registry/data/log. | Archive, shell and simulated launcher tests only unless stated in VALIDATION.txt. Custom avatar setup and Windows port are future work. |

Historical OcNo design was a smooth white actual face (not a removable mask), pure-black void eyes, engraved lines, tactical garments and laurel. Chibi used bold illustrative expressions rather than realistic human deformation. These were the original creator's requirements, not mandatory aesthetics for a new creator.

## 4. What is actually in the starter ZIP

| Path | Purpose |
|---|---|
| `project/project.godot`, `project/main.tscn` | Native Godot project entry; GL Compatibility default, 4.4 feature version. |
| `project/studio.gd` | Window/UI, one viewport, lighting, framing, GLB loading, skeletal/morph binding, effects, capture, historical switching code and native tests. |
| `project/tracking.gd` | VTube Studio WebSocket, discovery/auth/reconnect, calibration, face/head/voice solver, smoothing. |
| `project/vts_discovery.gd` | Bounded local discovery (default/alternate ports), explicit remote endpoint; not an internet service. |
| `project/smile_gate.gd` | Smile/face behavior helpers. |
| `project/obs_feed.gd` | Local HTTP server bound to loopback, raw RGBA packet transport and OBS Browser Source HTML. |
| `project/cinematic_materials.gd` | Historical material finish logic; high-fidelity path preserves imported native PBR. |
| `project/occultus_effects.gd`, `project/effects/` | Seven existing effects, shaders, accessory GLB and sound resources. Wearables are disabled for custom rigs pending approved fitting. |
| `project/chibi/expressions.gd`, `face.gdshader` | Independent illustrative state logic and shader reference. Private expression atlas is absent. No custom Chibi rig is supplied. |
| `project/ui/` | Aureate theme artwork and gold laurel icon. |
| `character_library.py` | Existing disk-only registry for compatible self-contained GLBs; validation and SHA-256 checks. |
| `install.sh`, `launch_preview.sh`, `launch.sh` | Linux setup, entry point and runtime selection/checksum verification. |
| `project/tests/` | Inherited test scripts. Some require original private assets or a native graphical backend and are not expected to run unchanged on the blank starter. |
| `payload.sha256` | Integrity manifest of bundled files, regenerated when source changes. |
| `README.txt`, `DISTRIBUTION_NOTES.txt`, `VALIDATION.txt` | Install, scope, permissions, actual validation. |

This archive has no full-size or Chibi OcNo GLB, no private Chibi atlas, no model registry with personal paths and no auth tokens. `Sunglasses.glb` is a prop, not a character. Some historical names and fit values remain in the code. The starter exposes instructions rather than the old three-slot character buttons; it does not provide a graphical importer or arbitrary rig auto-mapping yet.

## 5. Install and start with an empty stage (Linux)

Extract the archive into a permanent folder. Open a terminal in `Avatar_Engine_Studio/` and run:

```bash
bash install.sh
bash launch.sh --check
```

The installer creates **Avatar Engine Studio**, distinct from the personalized Avatar Engine shortcut. Open it from the application menu or run `bash launch_preview.sh`. Normal launches intentionally ignore inherited model environment variables and do not automatically load a character. Godot 4.4+ (4.x) must be installed or provided via `GODOT_BIN`; setup offers Flathub installation when missing. Python 3.11+ is needed only for registry commands. Do not install other tools unnecessarily.

Application data: `${XDG_DATA_HOME:-$HOME/.local/share}/avatar-engine-studio/` holds the separate CLI registry and launcher log; Godot's `user://` is separated via the Studio project name. No personal creator config is bundled. Original app and Studio both use OBS port 8765, so run one at a time. Keep the extracted directory intact and rerun setup if it moves.

## 6. Bring a new character to life — recommended gated workflow

### Gate A — creative references and source model

Collect owned/licensed turnaround artwork, front/side/back head views, body proportions, material palette, desired expressions and the source 3D model (prefer a self-contained GLB). Identify whether the creator wants realistic blend-shape animation, stylized illustrated expressions, or another approved method. Confirm the desired tracking device/software and platform. Preserve the original unmodified GLB and textures separately. Do not attempt to turn a reference PNG into a production-ready textured 3D rig merely by renaming a file.

Inspect GLB JSON, node hierarchy, meshes/primitives, geometry bounds, UV sets, textures/images, material assignments, skin joints/inverse-bind matrices and any morph targets. Check self-contained buffers/images, finite geometry, indices, normals and texture channels. Record source hashes. Make a frontal/side preview of the actual model, not a concept-art substitute. Use Blender or a suitable 3D editing workflow if a rig is absent; do not promise automatic rigging without the needed tools.

### Gate B — rig contract currently supported by the app

The current registry `character_library.py::inspect` and Godot `studio.gd::_collect/_load_character` still expect the historical rig profile. Names are normalized by lowercasing/removing separators (Python uses alphanumeric normalization; Godot removes spaces, `_`, `-`). Use compatible names or implement a reviewed per-character mapping. The current required skeleton includes `Head` and `OcNo_Torso050` (normalized `head` and `ocnotorso050`). The existing facial morph target names include at least:

- `jawOpen`, `mouthSmileLeft`, `mouthSmileRight`
- `browOuterUpLeft`, `browOuterUpRight`, `browInnerUp`
- `eyeBlinkLeft`, `eyeBlinkRight`

The registry expects a valid GLB v2 header, embedded resources, a skinned node with compatible bones and a mesh `extras.targetNames` array matching primitive morph targets. Passing registry checks is necessary, not proof of visually correct weighting. The native loader also checks collected meshes, head/torso and required facial bindings. Other supported historical keys include brow down, squint, cheek, frown, pucker/funnel, mouth shifts and corrective shapes. Read `_solve`, `_refine_oral` and `_collect` for exact usage before expanding mappings. Optional collar/clavicle names and idle morphs are character-specific. Do not silently rename or add fake zero-valued facial targets just to pass validation.

Rig head and torso, define rest pose and normalized weights, test inverse-bind consistency, and preserve original UVs and PBR textures. Keep arms/hands at rest initially unless approved. For each morph, check neutral and extreme shapes, lip seal, eyes, teeth/cavity, collar intersection, triangle inversion, unintended changes outside target regions and left/right conventions. Fit framing to the new character (not inherited OcNo scale). Do not overwrite original texture channels or introduce baked color artifacts.

### Gate C — register and load a compatible GLB

From the extracted app folder, replace the example path with a real already-rigged model:

```bash
bash launch_preview.sh --register-character friend_v1 "$HOME/Models/friend_v1.glb"
bash launch_preview.sh --list-characters
bash launch_preview.sh --character friend_v1
```

The registry stores an external absolute path and checksum, not a copy of the model. Keep the model in a permanent directory; changing it invalidates that ID. Register a new ID for revisions. A model not meeting the profile needs rigging/mapping first, not a bypass of integrity checks. Close the current instance before launching another. Normal menu launch remains empty. No GUI import, slot switching for arbitrary models or auto-rigging is implemented in this starter; propose those separately if the new creator wants them.

### Gate D — independent stylized expressions (optional future work)

The original Chibi workflow demonstrated discrete artwork states rather than human jaw deformation. Reference eye states: neutral, happy, surprised, angry, confused, blink; mouth states: neutral, talking, laugh, shock, anger, smile. If the new creator requests a similar technique, create their own art and map it to their actual mesh; the historical `expressions.gd` and `face.gdshader` show how a face-locked UV2 atlas and separate pass can work. The original used six columns by two rows (3072 × 704), RGB channels encoding dark ink, teeth and cover mask. Treat this as a reference implementation, not universal UV placement. Measure the face projection and original sockets, build a common coverage mask, and check alignment across pose/turn angles. Preserve native PBR (albedo, metallic/roughness, normal) underneath; never replace the full model with the expression shader. Avoid the R6 double-eye regression. Test transitions, tracking freshness, blink and speech thresholds, not only image appearance. Review native screenshots against the creator's references before accepting.

### Gate E — tracking and performance

Open VTube Studio separately and enable its public API. Default address `127.0.0.1`, port `8001`; adjust if the recipient uses another configuration. Connect in Avatar Engine, authorize the plugin in VTube Studio, then recenter with a neutral face. Existing solver uses tracked input and optional explicit detail parameters; ordinary VTube Studio input does not magically provide every anatomical blend shape. Historical mouth gain default 143%, vowel strength 12.5%; the current file controls values. Tune only after testing neutral, blinking, smiles, speech/vowels, head turn/tilt and return to rest. Check disconnect/reconnect and stale input. Do not share tokens or disable authentication. Validate idle and tracking while running a representative game, including CPU/GPU load and FPS. Do not assert zero overhead.

### Gate F — visual fidelity and effects

Check lighting presets, material detail, face alignment, dark sockets/teeth, collar/shoulder follow-through, frame control and readability at normal streaming scale. Existing effects are golden aviators, party hat, confetti burst, reality distortion, marble void, white aura energy and smoke disappearance. Wearables remain disabled for custom rigs until the user approves a new fit. Fit by measured geometry and the actual head bone rest transform; verify clearance, not only scaling, and preserve fit profiles separately. Review audio permissions and user approval before adding/removing sounds. New creator may choose their own effects later. Use one renderer and one tracker.

### Gate G — OBS

In OBS Studio, add a Browser Source pointing to `http://127.0.0.1:8765/` on the same computer. Set square dimensions consistent with app resolution (512/768/1024 supported by inherited code). The app must be running with a successfully loaded character. Test transparent background, no UI/footer/logo in the feed, resizing, tracking continuity, effect transitions and reconnect after app restart. Optional native output window also uses the same shared viewport. Do not expose the localhost server to the internet or open firewall ports broadly. A blank stage is expected to have no character output. The app is desktop-native; Browser Source is only the OBS transport.

## 7. Debugging and validation checklist for ChatGPT

When a problem occurs, collect exact terminal output, application version, OS, GPU/driver, Godot version, whether the user is running the intended build, a screenshot, and the smallest relevant file/asset. For Linux ZIP location errors, start with:

```bash
find "$HOME/Documents" "$HOME/Downloads" -iname '*Avatar*Engine*.zip' 2>/dev/null
```

Use actual paths with spaces quoted. Avoid deletion commands during setup. For an existing extracted starter, `bash launch.sh --check` verifies the bundled manifest; the launcher log is `~/.local/share/avatar-engine-studio/studio.log` unless XDG overrides it. Check that the recipient's custom GLB passes registry and native binding before changing shaders or tracker. If only one character is faulty, isolate its rig/material/fit rather than modifying the shared renderer or other models. Retain rollback ZIPs until the user accepts a replacement.

Suggested testing stages: source diff and syntax, archive CRC and SHA-256, clean extraction with no prior builds, empty startup, registry valid/invalid inputs and checksum rejection, compatible model native import, graphics render and neutral/animated screenshots, tracking/reconnect, OBS alpha and latency, effect toggles, memory usage and representative gameplay. Historical tests are not proof of these gates. Native empty-start test (when Godot installed):

```bash
env -u OCNO_MODEL -u OCNO_LIBRARY_MODEL OCNO_HIFI=1 godot --headless --path project -- --empty-test
```

Replace `godot` with the correct Godot binary. Expected `EMPTY_STARTUP_PASS`. This tests no character import and core scene creation, not pixels. Inspect `project/tests/` and the `--self-test`, `--material-test`, `--obs-test`, `--graphics-test`, `--slot-test` paths in studio.gd before using; some depend on private models, atlas or historical assumptions and need adaptation. Native graphics requires a graphical backend. Never mark a failing or unavailable native test as passed based on a source assertion. See companion `VALIDATION.txt` for this delivery's actual test results.

## 8. Packaging discipline

For each approved change, copy the last working source into a new folder, apply only scoped changes, review diffs, preserve protected assets by hashes, remove generated caches/logs and personal data, update README and test report, regenerate `payload.sha256` with relative paths, then create and verify a single ZIP. Keep runtime dependencies explicit. The creator should not need dozens of earlier ZIPs to use the latest package. The private personalized Laurel master remains separate; never replace it with the blank starter. Maintain source and original character assets in a private archive for future development even if old generated ZIPs are discarded.

## 9. Future GitHub-to-Windows migration (planned, not performed)

The owner wants the next development pathway to be GitHub and a native Windows build. Do not create/push a repository or publish assets without explicit approval and a repository destination. Start with a private repository and the character-free source, not the personalized archive. Before sharing even privately, verify rights to assets. For public release, audit the supplied sunglasses GLB, MP3s, scripture quotation and all UI/effect assets, preserve required notices, choose an appropriate code license with the owner, remove any unlicensed assets or substitute approved licensed assets. Never commit user character models, source private artwork, tokens, logs, credentials or machine-specific paths. Retain the personal edition outside GitHub.

Proposed repository structure: `project/` (Godot source), `scripts/` (platform build/install tools), `tests/`, `docs/`, `LICENSE` and `THIRD_PARTY_NOTICES.md` once approved, `.gitignore`, and `.github/workflows/` once CI is implemented. Add ignores for `.godot/`, editor caches, build/dist outputs, logs, `characters/` or private model directories, credentials, local registries and temporary files. Large approved binary assets may need Git LFS or release artifacts instead of source control; do not push the 100+ MB private character GLBs. Pin the selected Godot 4.x version and matching export templates; do not claim Windows compatibility from Linux checks.

Windows engineering gates:

1. Create an approved branch from the verified blank starter; preserve the Linux branch and tag. First run Godot headless/project validation on Linux and Windows; resolve platform-specific paths or syntax without altering approved behavior.
2. Replace Bash/Flatpak/flock/sha256sum/Linux desktop shortcut assumptions with a native export and Windows-safe startup/install flow. Prefer Godot's exported Windows x86-64 executable and PCK (or embedded PCK after testing). Replace Linux XDG/Python registry assumptions with a portable implementation or explicitly provisioned dependency. A Windows character selection/registration workflow needs design and approval. Ensure the exported executable sets or eliminates dependence on `OCNO_HIFI` and model-path environment variables. Use `user://` for local state and robust Windows paths, including spaces and non-ASCII names.
3. Configure and commit an approved `export_presets.cfg` for Windows and Linux. Ensure raw resources used by `FileAccess`/`Image.load` (GLBs, MP3s, PNGs) are included in the export or provided as approved external files. Test dynamically loaded resources in the packaged PCK, not only the editor. Include the gold laurel icon in Windows executable metadata/ICO and shortcut if appropriate. No private avatar assets in export.
4. Set up GitHub Actions with a pinned compatible Godot runtime/export templates, source and headless tests, Windows export, checksum verification and upload of a versioned ZIP artifact. Validate on a real clean Windows machine with no Godot editor installed. Native Windows export should include the runtime executable, unlike the current Linux source distribution. Use code signing if appropriate; document any Windows SmartScreen warning rather than bypassing security.
5. Test actual Windows graphics drivers, window/OBS alpha, API authorization/discovery/reconnection, permissions, model import and shader/material behavior, effects, audio and performance. Verify the local HTTP feed and no extra renderer. Keep a Linux regression test. Do not call a successful CI export a passed native visual/streaming test.
6. After acceptance and rights review, tag a release and publish the versioned artifact through GitHub Releases with checksums, install/launch instructions and known limitations. Start with one blank Windows package; a combined cross-platform archive can be considered after testing.

Reference documentation to consult when implementing (verify current versions then): https://docs.godotengine.org/ (exporting projects, Windows export, file paths and resource access), https://docs.github.com/actions (CI artifacts), https://docs.github.com/repositories/working-with-files/managing-large-files (large files/LFS). This roadmap is a proposal, not executed migration work.

## 10. First message to give the new ChatGPT

> I am building my own character for Avatar Engine Studio. Please read the attached workflow handoff and inspect the attached character-free ZIP before proposing changes. Use the existing native Godot/one-renderer architecture and the documented rig contract. My app should start without a character until I choose my own. Help me prepare my character's source model, textures and rig step by step. Do not copy the original OcNo character, add features without approval, or claim runtime verification you cannot perform. When I approve a change, provide a complete versioned ZIP, its exact installation steps, and the tests you actually ran. Keep a verified rollback. The future Windows/GitHub plan is separate until we approve it.

The handoff is a portable context file for a fresh ChatGPT conversation, not an automatic transfer of private memories, account settings or prior chats. The new assistant will need the actual ZIP and the recipient's own character assets and feedback to do the work correctly.

## Windows source-port candidate (December 2026)
This candidate preserves the character-free baseline and adds a Godot Windows Desktop x86-64 export preset, raw asset byte fallback for packaged PCK files, default high-fidelity mode on Windows, Windows registry path and optional PowerShell character launcher. The pinned Godot 4.4.1 build script prepares original asset byte mirrors, imports, exports, applies the laurel icon, checks the packaged empty startup and selected payload files, then packages EXE + PCK with notices. The GitHub workflow is manually dispatched and must be committed with the complete source. No native build was executed in the assistant container (Godot absent and network download failed); no Windows compatibility claim is validated yet. Test on a real Windows machine before release. Preserve the Linux baseline and private personal edition. Existing custom-character rig requirements and accessory restrictions remain unchanged.
