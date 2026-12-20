# Afterdark Gaming Hub Rust candidate (3.0.0)

A Windows Rust + Tauri candidate built alongside the PowerShell release. This is not a live update until Windows build, migration smoke test, and feature review pass. Existing update.json is unchanged. No user library, backup, theme pack, account export, or personal cover art is committed.

Native Rust owns library I/O, atomic backup/write, game launching, Playnite bridge, drive scans, Windows media session and update downloads. The system WebView2 displays a local bundled view. Only near-viewport game covers are requested, with a two-request limit and bounded cache.

Existing library.json, themes.json, theme.txt, theme-icons, mc-patches, visual-settings.json, motion-speed.txt, auto-update.txt, sidebar.txt and backup files are preserved. The new animation toggle defaults off in separate rust-motion.txt to avoid changing the legacy setting.

Updates reuse the legacy verified script feed as a one-time bridge. Subsequent native updates use a versioned binary and SHA-256-pinned rust-update.json with a startup readiness handshake.

## Migration release gate
Windows CI creates the native EXE, SHA-256 manifest, and generated legacy adapter as artifacts. It starts against a synthetic library, requires readiness from the bundled UI, and checks that the library is unmodified. Release activation is distinct: upload the verified binary to its versioned GitHub release, then publish both manifests and the bridge script atomically. Do not replace existing update.json until manual Windows verification confirms launch, theme, Playnite, media and recovery features. Prior PowerShell installations remain usable.
