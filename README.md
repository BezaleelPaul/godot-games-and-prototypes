# Godot Games & Prototypes

[![Godot tests](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/BezaleelPaul/godot-games-and-prototypes/actions/workflows/godot-tests.yml)

Game projects, prototypes and UI frameworks built in the Godot engine.

## Projects

- **Abyssal Frontier** — a deep-sea survival game, now in **3D**. Pilot the NEREID
  in third person through nine trench sectors: analytic tunnel collision that cannot
  wedge, hand-authored layouts, biome props and hazards, angler creatures, a
  nine-sector run with gates, and a fully procedural Blender asset pipeline
  (models, cave kit, PBR rock textures). Boots straight into the dive.
  - [3D build notes](docs/3D_SLICE.md) · [architecture](docs/ARCHITECTURE.md) · [art bible](docs/STORY_AND_ART_BIBLE.md)
  - Run: `godot --path abyssal_frontier` (the 3D game is the default scene)
  - The original **2D prototype is archived**: it lives on `main`, and on this
    branch you can still open its menu with `godot --path abyssal_frontier -- --2d`.
- **Godot 4 Main Menu** — a reusable main menu with resolution switching and `settings.cfg`.
- **Starter Template** — minimal mobile-ready Godot project.

## Screenshots

| The trench | Shard chamber |
|---|---|
| ![Sector 01](docs/art/3d/sector01_start.png) | ![Shard](docs/art/3d/sector01_shard.png) |

Key art, character portraits and the title frame are rendered offline in Blender
and graded with the pipeline in [`tools/art/`](tools/art/) — see
[docs/STORY_AND_ART_BIBLE.md](docs/STORY_AND_ART_BIBLE.md).

## Testing

Requires Godot 4.7+. Import assets on a fresh checkout first, then run either
suite; both exit non-zero on failure.

```bash
godot --headless --path abyssal_frontier --import
godot --headless --path abyssal_frontier res://tests/GameTests.tscn   # 223 gameplay checks
godot --headless --path abyssal_frontier res://tests/FlowTest.tscn   # menu → dive → sector flow
```

CI runs both suites on every push and pull request.

## License

MIT — see [LICENSE](./LICENSE).
