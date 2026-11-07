# Abyssal Frontier

A first-person underwater sci-fi action prototype built with Godot 4.3+.

## Current vertical slice
- First-person exosuit controller with mouse-look
- Swim movement with drag and 3D movement
- Mag-boot ground mode and jump
- Energy-consuming jet boost
- Oxygen, health, and energy suit telemetry
- Raycast energy weapon with hit damage
- Hostile hunter drones that detect, pursue, and attack
- Procedurally assembled research-facility greybox
- Lightweight cyan/teal underwater atmosphere and HUD
- GL Compatibility renderer for broader hardware support

## Controls
| Input | Action |
|---|---|
| WASD | Move |
| Mouse | Look |
| Space / Ctrl | Swim up / down |
| Shift | Jet boost |
| Left mouse | Fire energy weapon |
| F | Switch to swim mode |
| G | Switch to mag-boots |
| Q | Deploy reconnaissance drone status |
| Esc | Release mouse; click to recapture |

## Run
Open this folder (abyssal_frontier) in Godot 4.3 or newer and press F5 to run the project.

## Scope
This is an initial playable systems slice, not a finished commercial game. The environment is a greybox and the drone uses simple steering AI. Next milestones: underwater volume transitions, animated suit/weapon models, drone companion behavior, navigation/pathfinding, audio, mission/save systems, accessibility settings, and Linux export presets.
