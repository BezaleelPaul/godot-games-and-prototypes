# Trench maps

Hand-designed cave layouts. `build_maps.py` holds the authored lane data, writes
`abyssal_frontier/assets/maps/sector_XX.json`, renders a plan view to
`docs/art/maps/`, and refuses to emit a layout that cannot be played.

## Schema

```json
{
  "id": "sector_01",
  "name": "THE SUNLIT SHELF",
  "seed": 90210,
  "nodes": [{"p": [0, 0, 0], "r": 9.0}],
  "segments": [{"a": 0, "b": 1, "ra": 9.0, "rb": 9.5,
                "lane": "main", "junction": false}],
  "markers": {"start": 0, "exit": 34, "shard": 30},
  "rooms": [{"kind": "shard", "node": 30}, {"kind": "gate", "node": 34}],
  "enemies": [[1.2, -1.8, -26.0]]
}
```

- Forward is **-Z**, depth is **-Y**, radii are in metres.
- `rooms.kind` maps to `CaveAssembler.ROOMS`.
- `junction` segments are exempt from the pinch check, since lanes are meant to
  meet there.

## Adding a sector

1. Add an entry to `MAPS` in `build_maps.py` with lanes, radii, markers, rooms
   and enemy nodes.
2. Run `python3 tools/maps/build_maps.py`.
3. Read the plan render; fix anything that looks like a dead snake.
4. `./tools/verify.sh` — `MapTests` loads the JSON the same way the game does.

## Design rules of thumb

- 13 m between waypoints keeps the shell facets even.
- A loop splits a long descent and gives the player a route choice.
- Put a side chamber off the loop; that is where the shard lives.
- End with a wide gate hall (r ≥ 9.5) so the ring reads against the walls.
- Keep authored lanes roughly 25 m apart where they run parallel, or the two
  corridors merge into one wide room.
