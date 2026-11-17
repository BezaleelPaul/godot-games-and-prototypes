# Performance Notes

Abyssal Frontier targets 60 FPS on integrated graphics and low-end laptops. The original prototype renderer rebuilt the entire cave from thousands of CanvasItem draw commands every frame. The finished build bakes the terrain and replaces per-frame procedural drawing with sprite atlases.

## What was optimised

| Area | Before | After |
| --- | --- | --- |
| Cave | ~10,000+ per-frame draw commands (floor bands, rock runs, cracks, flora, glows) | **~30 baked chunk sprites** generated once per level from a 16×16 pixel-art tile atlas |
| Terrain memory | many nodes and commands | one RGBA image per sector, split into light-friendly chunks (≈8 MB for the largest map) |
| Player/enemies | procedural polygons rebuilt every frame | **sprite sheets** with nearest-neighbour pixel art; only small overlays (health bars, telegraphs) are still drawn |
| Physics | a CharacterBody2D per predator, hundreds of per-row wall shapes | manual grid movement for predators/player; **~97 merged static wall rectangles**; only the boss uses CharacterBody2D |
| 2D lights | several PointLight2D passes over large surfaces | **zero runtime 2D lights**; additive glow sprites and baked light rims instead |
| Marine snow | 128 circle draws every frame | **one scrolling baked snow texture** (two draw calls early, now one) |
| Minimap | scan/draw thousands of cells every 0.08 s | cached explored-map `ImageTexture`, redrawn only when cells are discovered |
| Screen vignette | ~50 full-screen rectangles per frame | one baked vignette texture + a few damage/low-O2 quads |
| HUD bars/cooldowns | redraw at 60 FPS | throttled to 20 FPS, cooldowns only redraw when the value changes |
| HUD menu labels | always-on FPS text | FPS counter is optional in **System Config** |

## Measured results

Measurements were taken with the **debug build** and the GL Compatibility renderer on this machine (Intel HD 620, 4 CPU cores). The test session was heavily loaded by a Flutter/Dart toolchain (load average ~10), so absolute GPU numbers are conservative.

| Scenario | Result |
| --- | --- |
| Headless gameplay (sector 3, 13 predators) | **~91 FPS** |
| Headless stress (23 predators + sonar + effects) | **~68 FPS** |
| Offscreen GPU, 1280×720, 13 predators | **~46 FPS** |
| Fullscreen native Wayland, 13 predators | **42–57 FPS** (performance power profile, heavy background load) |
| Same, with the laptop in power-saver mode (0.9 GHz) | ~19–32 FPS |
| Old prototype GPU benchmark | ~32 FPS |

On an idle desktop the same scene has enough headroom for 60 FPS with VSync. The FPS counter in **System Config → Show FPS** lets you verify on your own machine.

## Low-end tips

1. **Set the OS power profile to Balanced or Performance.** On this test laptop the CPU was pinned at **0.9 GHz in Power Saver**; switching to Performance (3.5 GHz) roughly doubled the frame rate. On Linux: `powerprofilesctl set performance`, then switch back to Power Saver when you unplug.
2. **System Config → Graphics Quality → LOW** disables snow and reduces particle bursts.
3. Close background game engines, emulators, or IDE indexers while playing.
4. Use a smaller window (the game is resizable) or run fullscreen at the monitor's native resolution.
5. If you are on a very old GPU, lower the window to 1280×720 or 1024×768.

## Reproduce the benchmark

```bash
# CPU-side, no display
godot --headless --path abyssal_frontier res://tests/Benchmark.tscn -- --sector=2

# GPU-side, fullscreen (run on a real display)
godot --path abyssal_frontier --fullscreen res://tests/Benchmark.tscn -- --sector=2

# Live FPS from the game itself (debug build)
godot --path abyssal_frontier -- --autostart --fpslog
```

`--hide=hud`, `--hide=snow`, `--hide=cave` and `--hide=entities` are debug-only switches for isolating costs.

The texture pack can be regenerated with:

```bash
python3 tools/generate_textures.py
```
