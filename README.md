# Subway Runners

An original 3D endless runner built as an independent game project, with cooperative multiplayer planned.

## Project status

**Current version:** 0.13.0 — Living World Foundation & Advanced Environment Architecture (development)
**Engine:** Godot 4.3  
**Language:** GDScript  
**Planned platforms:** Windows, Android, iOS

This project is independent and does not contain Subway Surfers source code, characters, artwork, audio, or other proprietary assets.

## Current features

### Gameplay
- Three-lane runner movement with keyboard and touch swipe controls
- Original modular 3D runner model assembled from separate head, torso, arm, hand, leg and footwear meshes
- Skeleton3D character rig with independently attached body parts and smoothly blended bone-driven poses
- AnimationPlayer state clips for idle, run, jump, slide and fall, layered with skeletal pose animation
- Four selectable character identities with distinct layered outfit silhouettes, headwear, backpack, harness and color accents
- Animated idle character showcase in the main menu and outfit-specific preview updates
- Matching outfit reconstruction for network-replicated remote runners
- More defined character faces, layered hoodie details, wrist cuffs, trouser accents and sneaker soles
- Footstep dust particles
- Endless railway, detailed city facades, roof equipment and generated station-side scenery
- Animated decorative road traffic beside the tracks
- Six procedural station architectures: central, underground, terminal, suburban, interchange and freight depot
- Platform slabs, columns, benches, route signage, overhead structures and warm platform lighting
- Animated non-colliding metro trains passing alongside station platforms
- Train carriage windows with visible passenger seating and interior handrails
- Filmic lighting, soft atmospheric fog, glow and directional shadows
- Performance, balanced and quality presets that scale MSAA, glow and shadow rendering
- Multiple train obstacle variants selected through a dedicated train catalog
- Seeded modular railway segments with per-segment metadata and deterministic local random streams
- Obstacle catalog with jump-over barriers, crates, slide-under signal gates and train obstacles
- Distance-based difficulty profiles controlling obstacle density, train frequency, coin trails and power-up placement
- Seeded station, express-train and track-maintenance world events
- Four procedural segment layouts: standard, staggered, express corridor and maintenance weave
- Four seeded city districts with distinct height profiles, palettes and station selection
- Seeded railway junction and signal disruption events
- Deterministic day/night cycle with sunrise, daytime, sunset and night lighting
- Seeded dynamic weather states: clear, rain, fog and snow
- Lightweight CPU precipitation particles with scalable mobile quality presets
- Train acceleration and braking profiles based on local track position
- A guaranteed open lane in generated obstacle patterns
- Segment recycling that retains the existing bounded world window
- Reusable object pools for obstacles, trains, coins and power-ups
- Deterministic moving train variants with distinct speed profiles
- Smooth safe-lane continuity between adjacent generated segments
- MultiMesh-batched streetlight geometry to reduce scene-node and draw-call overhead
- Runtime pool statistics for created, active and reusable gameplay objects
- Coin trails and collectible power-ups
- Magnet, one-hit shield and temporary speed boost
- Progressive difficulty and persistent distance record

### Character asset upgrade (0.10.0)
- Four distinct original character identities: Street Runner, Neon Rider, Sunset Sprinter and Forest Dash
- Separate hair silhouettes, headwear and outfit geometry for each identity
- Per-character skeleton proportions for torso, head, arms and legs
- Procedural seamless noise-based fabric textures with independent material tuning
- Twenty character-specific AnimationPlayer clips across idle, run, jump, slide and fall states
- Style-dependent running cadence and pose offsets
- Shared character appearance configuration for menu preview, local runner and network-replicated co-op runners
- Original assets generated at runtime; no third-party character meshes or proprietary game assets

### Menus and progression
- Redesigned main navigation with dedicated Start Run, Runners, Shop, Settings and Co-op sections
- Runner collection page with equipped/locked states, wallet and personal-best summary
- Dedicated player profile with persistent run count, lifetime coins, best distance and outfit statistics
- Achievement page with milestones for first run, distance records, lifetime coin collection and outfit completion
- Card-based cosmetic shop with outfit color previews, ownership status and coin prices
- Animated modal/tab transitions with subtle scale and fade motion
- Procedural UI click audio feedback respecting the sound-effects setting
- Expanded responsive navigation for Start Run, Runners, Shop, Profile, Awards, Settings and Co-op
- Responsive menu and modal layouts for narrow windows and smaller displays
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
- Shared magnet, shield and boost pickup claims; only the winning collector receives the effect
- Per-player distance and coin result replication with a co-op results panel
- Dedicated-server authoritative lane movement, jump and slide simulation
- Server-side CharacterBody3D physics against the same seeded obstacle and train track
- Server-validated coin and power-up collection with authoritative score ownership
- Server-owned crash detection and final run results
- Position, velocity, lane, animation and power-up state snapshots with client reconciliation
- Six-character online room-code lookup through a hosted HTTP directory
- Per-player reconnect tokens with a 30-second session-resume window
- Automatic room-directory registration retry and periodic room lease renewal

## Architecture

The project now includes dedicated `RunnerInput`, `RunnerMovement`, `CollisionSystem`, `CoinSystem`, `PowerUpSystem` and `PowerUpCatalog` gameplay modules, plus a `GameSession` module that owns run startup and teardown, player/world/HUD creation, score progression and per-frame gameplay updates. `main.gd` remains the composition root and delegates run lifecycle to the session. The project is migrating to a modular architecture with a core event bus, weak-reference service registry, and separate gameplay, world, presentation, profile, audio and online responsibilities. See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for module boundaries, dependency rules and the staged migration plan. Existing resource paths are preserved during the migration.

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
- [x] 0.7.0 — Advanced Multiplayer & Online Infrastructure (authoritative simulation and Render directory deployed; four-client and simulated-latency CI passed)
- [ ] 0.7.1 — Public Dedicated Server Deployment & Real Device Validation (public UDP host and physical-device tests pending)
- [x] 0.8.0 — Complete Visual Overhaul & Character Reconstruction (procedural 3D city menu, improved runner model, detailed train/building geometry and redesigned HUD)
- [x] 0.9.0 — Advanced Character Animation & World Visuals (procedural Skeleton3D runner with blended poses and outfit variants, three station layouts, visible train interiors, animated passing trains and scalable rendering presets; manual gameplay validation pending)
- [x] 0.9.1 — Full Character Models & Animation System (modular original runner meshes, Skeleton3D rig, AnimationPlayer state clips, four layered outfits and remote-runner outfit synchronization; further visual refinement continues in 0.10.0)
- [x] 0.10.0 — Character Asset Upgrade (four distinct procedural character silhouettes, individual hair and outfit geometry, per-character body proportions, noise-based fabric materials, 20 style-specific animation clips and remote co-op appearance parity; manual Godot validation pending)
- [x] 0.11.0 — Advanced Gameplay Validation & Multiplayer Physics (server-authoritative movement input, jump/slide snapshots, obstacle collision handling and physics regression smoke test; runtime validation pending)
- [ ] 0.12.0 — Advanced World Generation & Gameplay Systems (seeded modular segments, obstacle/train/event catalogs, dynamic difficulty and deterministic generation regression test; Godot CI validation pending)
- [ ] 0.12.1 — Advanced Procedural Content & World Optimization (gameplay object pooling, three moving train variants, safe-route continuity, batched streetlights and four-client streaming regression tests; Godot CI validation pending)
- [ ] 0.13.0 — Living World Foundation & Advanced Environment Architecture (six station profiles, four districts, seekable train and weather timelines, bounded four-player streaming windows and authoritative clock replication; Godot 4.3 CI validation required)

## Dedicated server

The dedicated server uses the same multiplayer node path as the game client and can be launched without the graphical menu:

    godot --headless --path . res://scenes/dedicated_server.tscn -- --port=27015

The server accepts up to four game clients. It creates a deterministic copy of the track, simulates each runner with a server-side CharacterBody3D, checks collisions against generated hazards and trains, validates pickup distance, and owns coin totals, power-up timers, crash state and final results. Clients submit lane/jump/slide inputs rather than authoritative transforms. The server sends correction snapshots to each player and interpolated state to the other clients. Disconnected clients can resume their in-memory session for up to 30 seconds using a server-issued resume token.

A Docker deployment is included. Build with `docker compose build`, copy `.env.example` to `.env`, set the deployment values, then start with `docker compose up -d`. The container runs Godot headlessly as a non-root user and publishes UDP port 27015 by default. `docker compose logs -f` shows the room code and server status.

For a public server, the hosting machine must provide a reachable public IPv4/IPv6 address and permit inbound UDP on the configured port. Expose that UDP port and set these environment variables:

- ONLINE_DIRECTORY_URL — deployed HTTPS URL of the room directory.
- PUBLIC_HOST — public DNS name or IP address clients can reach.
- SERVER_KEY — secret key configured on the room directory service.

## Online room codes

The dependency-free matchmaking directory is in online-service/. It creates six-character codes, resolves them to a dedicated server's public host and UDP port, and expires stale rooms unless the server renews its lease.

The match directory is already deployed as a Render Web Service at https://subway-runners-match-directory.onrender.com. The game project is configured to use this endpoint. Dedicated servers register themselves when ONLINE_DIRECTORY_URL, PUBLIC_HOST, and SERVER_KEY are present. Players can enter the six-character code in the CO-OP join field.

The directory is a rendezvous service only; it does not relay UDP game traffic. Render Web Services expose public HTTP traffic, not a public UDP game port, so the dedicated ENet server must run on a separate host that supports inbound UDP. Configure that host with ONLINE_DIRECTORY_URL, PUBLIC_HOST, SERVER_KEY and an open UDP port. The SERVER_KEY is stored as a secret environment variable in Render; copy it securely into the dedicated server host's environment without committing it to the repository.

The directory uses an in-memory room registry. Render's free web service can sleep when idle, and room records expire unless the dedicated server renews its lease. This is an initial online deployment, not a horizontally scaled production matchmaking cluster.

## Validation

Godot validation runs on pushes to main and can also be started manually. The separate Windows playable release workflow is manually dispatchable and runs when its own workflow file changes (not on ordinary gameplay-source pushes). It exports an x64 EXE and PCK together after running a playable-run smoke test and uploads a ZIP to GitHub Actions Artifacts. Public-internet and hardware/GPU profiling are still separate manual checks.

## License

Code is licensed under MIT. Any third-party assets added later will be documented separately with their respective licenses.


### World generation 0.12.0 (development)
- `scripts/world_segment.gd` owns per-segment identity, seed, event and difficulty metadata.
- `DifficultyCurve`, `ObstacleCatalog`, `TrainCatalog`, `TrackLayoutCatalog` and `WorldEventCatalog` separate generation policy from scene construction.
- Each segment uses a deterministic seed derived from the shared world seed and segment index, so clients can generate matching content even when they stream segments at different times.
- Obstacle layouts preserve at least one unobstructed lane per obstacle row; coin trails use that lane.
- Run `godot --headless --path . --script res://tests/world_generation_smoke.gd` to check catalog coverage, difficulty progression and repeatable segment signatures.


### Procedural content and optimization 0.12.1 (development)
- `scripts/gameplay/world_object_pool.gd` provides keyed pools with created/active/available counters and segment-release support.
- Coins, power-ups, obstacle variants and passing trains are returned to their pool when collected or when their segment is recycled.
- Moving train variants use deterministic color and speed profiles selected from the segment-local random stream.
- Streetlights use three `MultiMeshInstance3D` batches rather than six individual mesh instances per segment.
- Safe lanes are selected from the previous segment's lane and its adjacent lanes to avoid abrupt, unfair route changes.
- The world-generation smoke test creates four independent world generators with one shared seed, advances their streaming windows and compares generated segment signatures.


### Living world architecture 0.13.0 (development)
- `scripts/gameplay/district_catalog.gd` selects four contiguous district profiles in six-chunk blocks; station selection and scenery use a separate RNG stream.
- `scripts/gameplay/station_catalog.gd` exposes six station profiles. Repeated platform and station structural meshes are batched; windows now face the railway and selected windows and streetlights respond to daylight.
- `scripts/gameplay/world_schedule.gd` is a pure, seekable clock model. The same seed and elapsed time produce the same weather, train position, direction and station dwell. Decorative traffic has no gameplay colliders.
- `scripts/world_simulation.gd` renders sky, fog, lighting and bounded rain/snow particles. Fog and lighting transition across weather slots; precipitation follows the player.
- The ENet authority sends seed and elapsed time on start/resume and clock samples twice per second. Clients interpolate locally between samples; latency can still produce small differences in presentation. This changes the multiplayer protocol; server and clients should be updated together.
- Per-player streaming windows are independent and reconstructible in arbitrary order. A client uses at most ten live chunks; a four-player dedicated server uses the union of up to forty chunks and omits decorative scenery. Safe lanes are a deterministic index-based sequence, so the 0.13.0 world layout differs from older versions for the same seed.
- Regression tests cover four independently streamed worlds, an invisible server world, far-apart players, return-to-old-chunk reconstruction, pooled pickups, seekable trains/weather, real ENet clock samples and resumed sessions, plus an actual offline run and restart.
- CPU/GPU timings, visual quality on target hardware and long-duration public multiplayer soak tests are not implied by these smoke tests.
