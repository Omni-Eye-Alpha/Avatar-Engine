# Avatar Engine Studio

Private development repository for a native Godot-based VTuber application targeting Linux and Windows. The character-free Studio Starter 1 distribution is the intended source baseline; the original personal OcNo and Chibi character models must never be committed here.

## Status

Repository initialized; source import pending. No Windows executable or successful Windows build exists yet. The Linux starter has passed archive and simulated launcher checks, but native empty-stage, custom-character, tracking and OBS testing remain pending.

## Development milestones

1. Import the character-free source from Avatar_Engine_Studio_Character_Free.zip after asset permission review. Preserve the exact baseline and WORKFLOW_HANDOFF.md; exclude personal models, credentials, registries, logs, Godot import cache and build output.
2. Audit Linux-specific launchers, Python registry, local paths, Godot exported-resource loading and runtime behavior on Windows. Preserve the native single-renderer architecture, Aureate interface, laurel branding, and loopback OBS output. No unapproved features.
3. Configure a reproducible Godot 4.4-compatible Windows x86-64 export with matching export templates and a Windows-native launch/character registration path. Bundle runtime and required notices; VTube Studio and OBS remain optional external integrations (VTube Studio required for live tracking).
4. Add GitHub Actions for import validation and Windows/Linux packaging. Verify build output and inspect CI logs. A successful build is not proof of live tracking or rendering correctness.
5. Test on a real Windows machine: empty startup, custom compatible GLB, framing and lighting, tracking/auth/reconnect, transparent OBS feed, effects, shutdown and repeat launch. Preserve the Linux baseline.
6. Review code and asset licenses, including accessory GLB, audio and ESV attribution, before sharing or publishing. Do not assume private storage grants redistribution rights. Obtain creator approval before public release.

## Release policy

Use versioned complete distribution ZIPs and keep the last approved build. Report test evidence and blockers explicitly. This repository does not include the personal OcNo edition. Do not make the repository public until the creator authorizes publication and licensing review is complete.
