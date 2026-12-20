# Subway Runners

An original 3D endless runner built as an independent game project, with cooperative multiplayer planned.

## Project status

**Current version:** 0.4.0 — Main Menu, Character Customization & Progression  
**Engine:** Godot 4.3  
**Language:** GDScript  
**Planned platforms:** Windows, Android, iOS

This project is independent and does not contain Subway Surfers source code, characters, artwork, audio, or other proprietary assets.

## Current features

### Gameplay
- Three-lane runner movement with keyboard and touch swipe controls
- Procedural low-poly runner and animated movement poses
- Endless railway and generated city scenery
- Multiple train obstacle variants and randomized obstacle patterns
- Coin trails and collectible power-ups
- Magnet, one-hit shield and temporary speed boost
- Progressive difficulty and persistent distance record

### Menus and progression
- Main menu with an animated 3D character preview
- Four selectable runner looks with unlockable outfits
- Coin wallet and in-game cosmetic shop
- Persistent profile, unlocked outfits and personal best
- End-of-run results screen with distance and rewards
- Music, sound-effects and graphics-quality settings
- Original procedural background music and generated UI/gameplay sound effects
- Cooperative mode preview for planned 2–4 player sessions

## Run locally

Open this repository folder in Godot 4.3 and run the project. Main scene: \`res://scenes/main.tscn\`.

The game creates its profile and settings file in the platform's Godot user-data directory.

## Controls

**Keyboard**
- **A / Left Arrow:** move left
- **D / Right Arrow:** move right
- **Space / Up Arrow:** jump
- **S / Down Arrow:** slide
- **R:** legacy restart action (the current results screen provides replay)

**Touch**
- Swipe left/right to change lanes
- Swipe up to jump
- Swipe down to slide

## Roadmap

- [x] 0.1.0 — Core Architecture & 3D Runner Foundation
- [x] 0.2.0 — Advanced 3D Character & Environment
- [x] 0.3.0 — Advanced Gameplay & World Generation
- [x] 0.4.0 — Main Menu, Character Customization & Progression
- [ ] 0.5.0 — Multiplayer Networking Foundation
- [ ] 0.6.0 — Cooperative Sessions & Friend Lobbies

## Validation

A GitHub Actions workflow runs Godot headless project import and main-scene startup checks on pushes and pull requests. The current source changes still require a successful workflow run and in-game testing before this version can be called a verified release.

## License

Code is licensed under MIT. Any third-party assets added later will be documented separately with their respective licenses.
