# Subway Runners

An original 3D endless runner designed with cooperative multiplayer in mind.

## Project status

**Current version:** 0.3.0 — Advanced Gameplay & World Generation  
**Engine:** Godot 4.3+  
**Language:** GDScript  
**Planned platforms:** Windows, Android, iOS

This is an independent game project. It does not contain Subway Surfers source code, characters, artwork, audio, or other proprietary assets.

## Gameplay features

- Three-lane runner movement
- Procedural low-poly runner character and movement poses
- Keyboard controls and mobile swipe gestures
- Endless railway with changing track color palettes
- Procedural city blocks, streetlights and batched building windows
- Multiple train obstacle color variants
- Variable obstacle layouts and coin trails
- Collectible power-ups:
  - **Magnet:** attracts nearby coins for a limited time
  - **Shield:** absorbs one collision
  - **Speed Boost:** temporarily increases running speed
- Progressive difficulty and increasing running speed
- Persistent best-distance record
- Distance, coin, record and power-up HUD

## Run locally

Open this repository folder in Godot 4.3 or newer and run the project. Main scene: `res://scenes/main.tscn`.

## Controls

**Keyboard**
- **A / Left Arrow:** move left
- **D / Right Arrow:** move right
- **Space / Up Arrow:** jump
- **S / Down Arrow:** slide
- **R:** restart after game over

**Touch**
- Swipe left/right to change lanes
- Swipe up to jump
- Swipe down to slide

## Roadmap

- [x] 0.1.0 — Core Architecture & 3D Runner Foundation
- [x] 0.2.0 — Advanced 3D Character & Environment
- [x] 0.3.0 — Advanced Gameplay & World Generation
- [ ] 0.4.0 — Menus, Settings, Audio & Progression
- [ ] 0.5.0 — Multiplayer Networking Foundation
- [ ] 0.6.0 — Cooperative Sessions & Friend Lobbies

## Validation status

Source files have been committed to the repository. A Godot editor/runtime validation and playable export have not yet been run in this environment.

## License

Code is licensed under MIT. Any third-party assets added later will be documented separately with their respective licenses.
