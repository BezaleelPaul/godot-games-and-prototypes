# Godot Games & Prototypes

[![Godot tests](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml)

Game projects, prototypes and UI frameworks built in the Godot engine.

## Projects

- **Abyssal Frontier** — a complete deep-sea survival action game with a custom pixel-art texture pack and fully synthesized soundtrack. Descend 5,000 m through five procedurally generated trench sectors, salvage resources, upgrade the NEREID submersible, fight abyssal predators and a three-phase Leviathan, and ignite the beacon. Includes menus, settings, saves, controller support, graphics quality options, an FPS counter and a headless test suite. The terrain is baked into chunked textures for low-end GPUs — see [PERFORMANCE.md](abyssal_frontier/PERFORMANCE.md).
  - [Project README](abyssal_frontier/README.md)
  - Run: open `abyssal_frontier/project.godot` or `./abyssal_frontier/run_game.sh`
  - macOS Universal test build: [tester guide](abyssal_frontier/MACOS_TESTING.md) · [build/signing notes](abyssal_frontier/MACOS_BUILD.md)
- **Godot 4 Main Menu** — a reusable main menu with resolution switching and `settings.cfg`.
- **Starter Template** — minimal mobile-ready Godot project.

## Screenshots

![Abyssal Frontier](abyssal_frontier/screenshots/gameplay.jpg)

## Testing

Requires Godot 4.7+. Import assets on a fresh checkout first, then run either
suite; both exit non-zero on failure.

```bash
godot --headless --path abyssal_frontier --import
godot --headless --path abyssal_frontier res://tests/GameTests.tscn   # 66 gameplay checks
godot --headless --path abyssal_frontier res://tests/FlowTest.tscn   # menu → dive → sector flow
```

CI runs both suites on every push and pull request.

## License

MIT — see [LICENSE](./LICENSE).
