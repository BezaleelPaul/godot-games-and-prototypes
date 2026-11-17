# Building the macOS package

The export preset is committed as `export_presets.cfg` (`macOS`, universal). Export from Linux/macOS with Godot 4.7.2, then ad-hoc sign the bundle with [`rcodesign`](https://github.com/indygreg/apple-platform-rs). The preset deliberately has Godot code signing disabled; Godot's built-in signer on Linux produced an incomplete universal signature during testing, so the bundle is signed as a separate, verifiable step.

## Requirements

- Godot **4.7.2** export templates
  - Download `Godot_v4.7.2-stable_export_templates.tpz`
  - Extract `templates/macos.zip` + `templates/version.txt` to:
    `~/.local/share/godot/export_templates/4.7.2.stable/`
- `rcodesign` for signing on Linux/CI
- The project must import once (`godot --headless --path . --import`)

## Build

```bash
cd abyssal_frontier
mkdir -p build/macos
godot --headless --path . --import
godot --headless --path . --export-release "macOS" build/macos/AbyssalFrontier.zip
```

This produces `build/macos/AbyssalFrontier.zip` containing `Abyssal Frontier.app`.

## Ad-hoc sign

```bash
rm -rf build/macos/stage
unzip -q build/macos/AbyssalFrontier.zip -d build/macos/stage
rcodesign sign "build/macos/stage/Abyssal Frontier.app"
```

The app is a Universal 2 binary; `rcodesign` signs both slices and writes `Contents/_CodeSignature/CodeResources`.

Verify the signature metadata (the `rcodesign verify` command is known to be buggy for ad-hoc signatures; inspect the reported `ADHOC` flag and code directory instead):

```bash
rcodesign print-signature-info \
  "build/macos/stage/Abyssal Frontier.app/Contents/MacOS/Abyssal Frontier"
```

## Package

Copy the tester guide and licenses **outside** the app bundle so the signature stays valid:

```
stage/
├── Abyssal Frontier.app
├── README-MACOS.txt        # copy of MACOS_TESTING.md
├── LICENSE
└── THIRD_PARTY_LICENSES/
    ├── OFL-Orbitron.txt
    └── OFL-Rajdhani.txt
```

Then:

```bash
cd build/macos/stage
zip -qry ../AbyssalFrontier-macOS-v1.1.0.zip "Abyssal Frontier.app" README-MACOS.txt LICENSE THIRD_PARTY_LICENSES
cd ..
shasum -a 256 AbyssalFrontier-macOS-v1.1.0.zip
```

## Notarization (future)

Ad-hoc signing is sufficient for local testing, but downloaded builds still trigger Gatekeeper. Public distribution requires:

1. An Apple Developer ID Application certificate.
2. `codesign` with a hardened runtime + `rcodesign sign --p12-file ...` (or export from macOS with Xcode codesign).
3. `xcrun notarytool submit` / `rcodesign notary-submit`.
4. `xcrun stapler staple` (or `rcodesign staple`) the ticket.

Until then, testers must use the right-click Open / `xattr` flow in `MACOS_TESTING.md`.

## Preset details

- Bundle ID: `com.bezaleelpaul.abyssalfrontier`
- Version: short `1.1`, build `1.1.0`
- Universal (arm64 + x86_64)
- Minimum: macOS 11.00 (arm64), 10.13 (x86_64)
- High-resolution display support
- Icon: `assets/icon.icns`
- No sandbox, no network, no privacy-sensitive permissions
