# Subway Runners — Modular Architecture

## Goals

Subway Runners is being organized as a set of independent gameplay and service modules. The current migration is incremental: existing script paths remain stable so scenes, resources and network code are not broken by a large file move.

## Runtime layers

| Layer | Responsibility | Current implementation |
|---|---|---|
| Core | Cross-module events and service lookup | `scripts/core/game_events.gd`, `scripts/core/module_registry.gd` |
| Bootstrap | Composition root, startup and dependency wiring | `scripts/main.gd` |
| Session | Run lifecycle, score, player/world/HUD ownership and frame updates | `scripts/session/game_session.gd` |
| Gameplay | Input, runner movement, coin claims, timed power-ups and collisions | `scripts/gameplay/runner_input.gd`, `scripts/gameplay/runner_movement.gd`, `scripts/gameplay/collision_system.gd`, `scripts/gameplay/coin_system.gd`, `scripts/gameplay/powerup_system.gd`, `scripts/gameplay/powerup_catalog.gd`, `scripts/player_controller.gd` |
| World | Seeded segments, difficulty, obstacle/train catalogs, events, stations, traffic and pickups | `scripts/track_generator.gd`, `scripts/world_segment.gd`, `scripts/gameplay/difficulty_curve.gd`, `scripts/gameplay/obstacle_catalog.gd`, `scripts/gameplay/train_catalog.gd`, `scripts/gameplay/world_event_catalog.gd`, `scripts/gameplay/track_layout_catalog.gd`, `scripts/gameplay/world_object_pool.gd`, `scripts/world_simulation.gd` |
| Presentation | Menus, character visuals and HUD presentation | `scripts/menu_ui.gd`, `scripts/runner_visual.gd`, `scripts/hud.gd` |
| Profile | Coins, unlocks, progression and preferences | `scripts/save_data.gd` |
| Audio | Music and one-shot sound effects | `scripts/music_player.gd`, `scripts/sound_manager.gd` |
| Online | Rooms, replication, authoritative simulation and directory communication | `scripts/network_manager.gd`, `scripts/dedicated_server.gd`, `online-service/` |

## Core contracts

### GameEvents

`GameEvents` is an autoload signal bus for facts that multiple modules may observe. It must not own gameplay state or call into concrete UI nodes. Add a signal when an event has multiple independent consumers; keep direct typed signals for tightly coupled local interactions.

### ModuleRegistry

`ModuleRegistry` is an autoload service locator for long-lived runtime services. Use stable StringName IDs such as `profile`, `audio`, `network`, `menu`, `player`, `world` and `hud`. It stores weak references so the registry does not keep freed scene nodes alive. A module must handle a missing service gracefully.

### Bootstrap rules

- `main.gd` is the composition root: it creates modules, injects dependencies, connects top-level signals and coordinates scene lifecycle.
- Feature modules should not preload or reach into `main.gd`.
- Prefer signals for notifications and explicit method calls for commands.
- Keep profile persistence behind the profile module.
- Keep network transport and authority rules inside the online module.
- World generation must remain deterministic from the shared run seed. Each segment derives an isolated random stream from the world seed and segment index so streaming timing cannot change the generated layout.
- Do not move or rename existing scripts until all resource paths and tests are updated in the same change.

## Migration plan

1. **Foundation (complete):** add global event bus, weak-reference service registry and document module boundaries.
2. **Session extraction (in progress):** move run creation, teardown, score progression, world/player/HUD ownership and frame updates into `GameSession`.
3. **Gameplay modules (in progress):** input, movement, collision policy, coin claims/magnet attraction, timed power-ups and power-up definitions are extracted; remaining work includes hazard catalogs, deeper physics validation and multiplayer simulation parity.
4. **World modules (0.12.0–0.12.1 foundation):** deterministic per-segment random streams, segment metadata, distance-based difficulty, obstacle/train/layout catalogs, seeded station/express/maintenance events, reusable gameplay object pools, moving train variants and MultiMesh streetlights are implemented. Four-generator seeded streaming regression coverage is included. Version 0.13.0 separates scenery and gameplay RNG streams, provides four district profiles and six station types, and derives safe lanes from seed plus segment index. The dedicated server streams a union of up to four ten-chunk windows without decorative scenery. Seekable weather, train and road traffic timelines use a replicated server/host clock, with a start/resume sample and periodic updates. Dynamic presentation is non-authoritative; gameplay collisions and pickups remain server-owned on dedicated servers. Runtime profiling on target devices remains pending.
5. **Presentation modules:** split menu pages, profile, shop, achievements, settings and HUD from UI construction.
6. **Online modules:** isolate room/lobby, transport, replication, server authority and reconnect/session directory. Dedicated-server mode now explicitly disables local movement prediction while a run is active; lane/jump/slide commands are submitted to the server and authoritative snapshots are applied to the local runner.
7. **Validation:** add focused headless tests for service lifecycle, event contracts, movement physics, deterministic world generation, four-client world-stream parity, object-pool lifecycle, seeded weather parity, station variants and module boundaries; perform manual Godot and multiplayer validation. Automated source checks do not replace runtime validation.

## Current status

The core foundation, `GameSession` extraction and gameplay module split (`RunnerInput`, `RunnerMovement`, `CollisionSystem`, `CoinSystem`, `PowerUpSystem`, `PowerUpCatalog`) are committed. `main.gd` remains the composition root and handles online/UI orchestration; the session owns local run lifecycle and gameplay nodes. The game has not yet been run in Godot after this change; treat this as an architecture migration in progress, not a completed full rewrite.

