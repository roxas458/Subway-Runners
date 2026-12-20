# Subway Runners

An original 3D endless runner built as an independent game project, with cooperative multiplayer planned.

## Project status

**Current version:** 0.6.0 — Cooperative Gameplay & Network Synchronization  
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
- ENet host/client room creation for up to four players
- Join a room using a direct IP address or an `IP:port` invite code
- Ready-up lobby with player roster, selected outfit labels and readiness states
- Host-gated shared run start after all connected players are ready
- Deterministic procedural world generation from a host-provided seed
- Matching obstacle, train and collectible placement across clients
- Shared coin claims: the first accepted claim removes that coin for everyone and rewards its collector
- Remote-runner position and rotation replication with frame-rate-independent interpolation
- Player crash notifications reflected in remote lobby/run visuals
- Host-broadcast run start and end events
- Peer disconnect cleanup and lobby roster refresh

## Run locally

Open this repository folder in Godot 4.3 and run the project. Main scene: \`res://scenes/main.tscn\`.

The game creates its profile and settings file in the platform's Godot user-data directory.

## Controls

**Keyboard**
- **A / Left Arrow:** move left
- **D / Right Arrow:** move right
- **Space / Up Arrow:** jump
- **S / Down Arrow:** slide
- **R:** restart after a run ends

**Touch**
- Swipe left/right to change lanes
- Swipe up to jump
- Swipe down to slide

## Roadmap

- [x] 0.1.0 — Core Architecture & 3D Runner Foundation
- [x] 0.2.0 — Advanced 3D Character & Environment
- [x] 0.3.0 — Advanced Gameplay & World Generation
- [x] 0.4.0 — Main Menu, Character Customization & Progression
- [x] 0.5.0 — Multiplayer Networking Foundation
- [x] 0.6.0 — Cooperative Gameplay & Network Synchronization (initial implementation; device testing pending)
- [ ] 0.7.0 — Dedicated Match Service, Reconnection & Full Session Validation

## Validation

GitHub Actions has passed Godot 4.3 headless project import and main-scene startup checks for the current source revision. Device-specific visual and touch testing is still outstanding.

## License

Code is licensed under MIT. Any third-party assets added later will be documented separately with their respective licenses.
