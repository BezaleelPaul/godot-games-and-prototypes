# Abyssal Frontier — macOS Test Build

**Build:** v1.1.0 · Universal (Apple Silicon + Intel) · macOS 11+ / 10.13+
**Package:** `AbyssalFrontier-macOS-v1.1.0.zip`

Thanks for testing! This is a complete deep-sea survival action game developed in Godot 4.7. The build is **ad-hoc signed but not notarized** (we do not have an Apple Developer ID yet), so macOS Gatekeeper will ask for confirmation the first time.

## 1. Install

1. Unzip `AbyssalFrontier-macOS-v1.1.0.zip`.
2. Drag **Abyssal Frontier.app** into **Applications** (or run it from the unzipped folder).
3. **Do not just double-click the first time.** Instead:
   - **Right-click the app → Open → Open**, or
   - If macOS says the app is damaged or cannot be verified, open Terminal and run:

```bash
xattr -dr com.apple.quarantine "/Applications/Abyssal Frontier.app"
open "/Applications/Abyssal Frontier.app"
```

   (Use the unzipped path instead if you did not move it to Applications.)

The app is **universal**, so it runs natively on both Apple Silicon and Intel Macs. No Rosetta required.

## 2. Controls

| Action | Keyboard / Mouse | Gamepad |
| --- | --- | --- |
| Pilot NEREID | WASD / arrow keys | Left stick |
| Aim | Mouse | Right stick |
| Fire torpedo | Space / left click | Right shoulder |
| Boost | Shift | A |
| Sonar ping | Q | X |
| Floodlights | F | B |
| Interact / dock | E | Y |
| Pause | Esc | Start |

## 3. What to test

Please spend about 10–15 minutes:

1. Start **New Dive**, play through the first sector.
2. Collect the 3 glowing resonance shards, dock at the green dive gate, buy an upgrade, and dive to Sector 2.
3. Try firing, boosting, sonar, floodlights, taking damage, and picking up salvage.
4. Pause and open **System Config**. Turn on **Show FPS**. Try **Graphics Quality: LOW / MEDIUM / HIGH**.
5. Try fullscreen and windowed mode.
6. If you have a controller, test it.

## 4. Performance report

Please note:

- Mac model and chip (Apple menu → About This Mac)
- macOS version
- Display resolution
- FPS in windowed and fullscreen, at HIGH and LOW quality
- Whether the game feels smooth, and any stutter/hitching
- Audio issues
- Controller issues
- Any crashes (macOS stores reports in Console → Crash Reports)

The FPS counter is at the top of the HUD once enabled. The game targets 60 FPS on integrated hardware; please also make sure the Mac is not in Low Power Mode (System Settings → Battery) while testing.

## 5. Saves

Saves are local, no account or network needed:

```
~/Library/Application Support/Godot/app_userdata/Abyssal Frontier/
```

## 6. Known limitations

- This is an **unsigned/not-notarized test build**; Gatekeeper instructions above are expected.
- The game is 2D pixel art by design — no 3D assets are required.
- The current build is English-only.
- If the game is blocked with “app is damaged”, the `xattr` command above fixes it; the download itself is intact (check the SHA-256 in the zip folder).

## 7. Crash / bug reports

Please send:

- The exact on-screen error or a screenshot
- The FPS shown in-game
- Mac model + macOS version
- Any file from `~/Library/Logs/DiagnosticReports/` beginning with `Abyssal Frontier` if the app crashed
