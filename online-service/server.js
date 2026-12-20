const http = require("node:http");
const crypto = require("node:crypto");

const PORT = Number(process.env.PORT || 10000);
const SERVER_KEY = process.env.SERVER_KEY || "";
const ROOM_TTL_MS = 45_000;
const CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const rooms = new Map();

function makeCode() {
  let code;
  do {
    code = Array.from({ length: 6 }, () => CODE_ALPHABET[crypto.randomInt(CODE_ALPHABET.length)]).join("");
  } while (rooms.has(code));
  return code;
}

function send(res, status, payload) {
  const body = JSON.stringify(payload);
  res.writeHead(status, {
    "content-type": "application/json; charset=utf-8",
    "content-length": Buffer.byteLength(body),
    "cache-control": "no-store",
    "access-control-allow-origin": "*",
    "access-control-allow-methods": "GET,POST,DELETE,OPTIONS",
    "access-control-allow-headers": "content-type,authorization",
  });
  res.end(body);
}

function readBody(req) {
  return new Promise((resolve, reject) => {
    let raw = "";
    req.on("data", (chunk) => {
      raw += chunk;
      if (raw.length > 4096) {
        reject(new Error("Request body too large"));
        req.destroy();
      }
    });
    req.on("end", () => {
      try { resolve(JSON.parse(raw || "{}")); }
      catch { reject(new Error("Invalid JSON")); }
    });
    req.on("error", reject);
  });
}

function authorized(req) {
  return Boolean(SERVER_KEY) && req.headers.authorization === "Bearer " + SERVER_KEY;
}

const server = http.createServer(async (req, res) => {
  if (req.method === "OPTIONS") return send(res, 204, {});
  const url = new URL(req.url, "http://" + (req.headers.host || "localhost"));

  if (req.method === "GET" && url.pathname === "/health") {
    return send(res, 200, { status: "ok", activeRooms: rooms.size });
  }

  if (req.method === "POST" && url.pathname === "/v1/rooms") {
    if (!authorized(req)) return send(res, 401, { error: "unauthorized" });
    try {
      const body = await readBody(req);
      const host = String(body.host || "").trim();
      const port = Number(body.port);
      const maxPlayers = Math.min(4, Math.max(2, Number(body.maxPlayers || 4)));
      if (!host || host.length > 253 || !Number.isInteger(port) || port < 1024 || port > 65535) {
        return send(res, 400, { error: "invalid_host_or_port" });
      }
      const code = makeCode();
      const token = crypto.randomBytes(24).toString("hex");
      rooms.set(code, { host, port, maxPlayers, token, expiresAt: Date.now() + ROOM_TTL_MS });
      return send(res, 201, { code, token, host, port, expiresInSeconds: ROOM_TTL_MS / 1000 });
    } catch (error) {
      return send(res, 400, { error: error.message });
    }
  }

  const roomMatch = url.pathname.match(/^\/v1\/rooms\/([A-HJ-NP-Z2-9]{6})(?:\/(heartbeat))?$/);
  if (!roomMatch) return send(res, 404, { error: "not_found" });
  const code = roomMatch[1];
  const action = roomMatch[2];
  const room = rooms.get(code);
  if (!room || room.expiresAt <= Date.now()) {
    rooms.delete(code);
    return send(res, 404, { error: "room_not_found_or_expired" });
  }

  if (req.method === "GET" && !action) {
    return send(res, 200, {
      code: code,
      host: room.host,
      port: room.port,
      maxPlayers: room.maxPlayers,
      expiresInSeconds: Math.max(0, Math.floor((room.expiresAt - Date.now()) / 1000)),
    });
  }

  if (req.method === "POST" && action === "heartbeat") {
    let body;
    try { body = await readBody(req); }
    catch (error) { return send(res, 400, { error: error.message }); }
    if (body.token !== room.token) return send(res, 403, { error: "invalid_room_token" });
    room.expiresAt = Date.now() + ROOM_TTL_MS;
    return send(res, 200, { status: "refreshed", expiresInSeconds: ROOM_TTL_MS / 1000 });
  }

  if (req.method === "DELETE" && !action) {
    let body;
    try { body = await readBody(req); }
    catch (error) { return send(res, 400, { error: error.message }); }
    if (body.token !== room.token) return send(res, 403, { error: "invalid_room_token" });
    rooms.delete(code);
    return send(res, 200, { status: "closed" });
  }

  return send(res, 405, { error: "method_not_allowed" });
});

setInterval(() => {
  const now = Date.now();
  for (const [code, room] of rooms) {
    if (room.expiresAt <= now) rooms.delete(code);
  }
}, 10_000).unref();

server.listen(PORT, "0.0.0.0", () => {
  process.stdout.write("Subway Runners match directory listening on " + PORT + "\n");
});
