# Subway Runners

An original 3D endless runner built as an independent game project, with cooperative multiplayer planned.

## Project status

**Current version:** 0.7.1 — Public Dedicated Server Deployment & Real Device Validation (deployment preparation)  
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
- [ ] 0.7.1 — Public Dedicated Server Deployment & Real Device Validation (Docker deployment package and CI container smoke test; public UDP host and physical-device tests pending)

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

GitHub Actions checks Godot 4.3 project import, main-scene startup, dedicated-server startup, the matchmaking service API, and builds/starts the dedicated-server Docker container. It also launches four headless clients against one authoritative server, verifies session resume after a disconnect, and repeats the test with emulated 150 ms one-way latency, 30 ms jitter, and 1% packet loss. These are automated loopback tests, not real phones or public-internet tests. Public UDP connectivity and device-specific visual/touch behavior still require physical-device validation.

## License

Code is licensed under MIT. Any third-party assets added later will be documented separately with their respective licenses.
