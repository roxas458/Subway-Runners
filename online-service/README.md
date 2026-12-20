# Subway Runners Match Directory

A lightweight, dependency-free HTTP directory for short-lived dedicated game rooms.

## Endpoints

- GET /health — service health and active room count.
- POST /v1/rooms — create a room. Requires Authorization: Bearer SERVER_KEY; JSON body: {"host":"game.example.net","port":27015,"maxPlayers":4}.
- GET /v1/rooms/CODE — resolve a six-character room code to its public host and UDP port.
- POST /v1/rooms/CODE/heartbeat — renew a room lease. JSON body: {"token":"ROOM_TOKEN"}.
- DELETE /v1/rooms/CODE — close a room using its room token.

Room records expire automatically unless their dedicated server renews the lease every 15 seconds. The directory stores no player accounts or chat data. Room state is in-memory and is cleared when the service restarts.

## Deploy on Render

1. Create a new Web Service from this repository.
2. Set the root directory to online-service.
3. Render can use the included render.yaml for the Node start command and generated SERVER_KEY.
4. Copy the deployed HTTPS service URL.
5. Configure the game client's application/config/online_directory_url project setting with that URL.
6. Configure each dedicated game server with ONLINE_DIRECTORY_URL, PUBLIC_HOST, and the same SERVER_KEY.
7. Expose the dedicated server's UDP port (default 27015) through the hosting provider/firewall.

The directory is only a rendezvous service. It does not proxy UDP gameplay packets. The dedicated server must have a reachable public address and UDP port. The free Render web service can host this HTTP directory; it is not the UDP game server.

## Local development

    npm run check
    SERVER_KEY=local-secret PORT=10000 npm start

This service is an initial single-process registry, not a horizontally scaled or persistent production matchmaking cluster.
