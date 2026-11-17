# Godot Games & Prototypes

[![Godot tests](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml)

Game projects, prototypes and UI frameworks built in the Godot engine.

## Projects

- **Abyssal Frontier** — a complete deep-sea survival action game. Descend 5,000 m through five procedurally generated trench sectors, salvage resources, upgrade the NEREID submersible, fight abyssal predators and a three-phase Leviathan, and ignite the beacon. Includes menus, settings, saves, controller support, synthesized audio and a headless test suite.
  - [Project README](abyssal_frontier/README.md)
  - Run: open `abyssal_frontier/project.godot` or `./abyssal_frontier/run_game.sh`
- **Godot 4 Main Menu** — a reusable main menu with resolution switching and `settings.cfg`.
- **Starter Template** — minimal mobile-ready Godot project.

## Screenshots

![Abyssal Frontier](abyssal_frontier/screenshots/gameplay.jpg)

## Testing

Requires Godot 4.7+. Import assets on a fresh checkout first, then run either
suite; both exit non-zero on failure.

```bash
godot --headless --path abyssal_frontier --import
godot --headless --path abyssal_frontier res://tests/GameTests.tscn   # 65 gameplay checks
godot --headless --path abyssal_frontier res://tests/FlowTest.tscn   # menu → dive → sector flow
```

CI runs both suites on every push and pull request.

## License

MIT — see [LICENSE](./LICENSE).
