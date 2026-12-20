const test = require("node:test");
const assert = require("node:assert/strict");
const { spawn } = require("node:child_process");
const { randomInt } = require("node:crypto");
const path = require("node:path");

test("room directory creates, resolves, renews and closes room codes", async () => {
  const port = randomInt(18000, 48000);
  const key = "test-directory-secret";
  const child = spawn(process.execPath, [path.join(__dirname, "server.js")], {
    env: { ...process.env, PORT: String(port), SERVER_KEY: key },
    stdio: "ignore",
  });
  const base = "http://127.0.0.1:" + port;
  const headers = { "content-type": "application/json", authorization: "Bearer " + key };

  async function waitForHealth() {
    for (let attempt = 0; attempt < 50; attempt += 1) {
      try {
        const response = await fetch(base + "/health");
        if (response.ok) return;
      } catch {}
      await new Promise((resolve) => setTimeout(resolve, 100));
    }
    throw new Error("Directory did not become ready");
  }

  try {
    await waitForHealth();
    const unauthorized = await fetch(base + "/v1/rooms", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ host: "127.0.0.1", port: 27015 }),
    });
    assert.equal(unauthorized.status, 401);

    const createdResponse = await fetch(base + "/v1/rooms", {
      method: "POST",
      headers,
      body: JSON.stringify({ host: "game.example.net", port: 27015, maxPlayers: 4 }),
    });
    assert.equal(createdResponse.status, 201);
    const created = await createdResponse.json();
    assert.match(created.code, /^[A-HJ-NP-Z2-9]{6}$/);
    assert.equal(created.host, "game.example.net");
    assert.equal(created.port, 27015);

    const resolvedResponse = await fetch(base + "/v1/rooms/" + created.code);
    assert.equal(resolvedResponse.status, 200);
    const resolved = await resolvedResponse.json();
    assert.equal(resolved.host, created.host);
    assert.equal(resolved.port, created.port);

    const heartbeat = await fetch(base + "/v1/rooms/" + created.code + "/heartbeat", {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ token: created.token }),
    });
    assert.equal(heartbeat.status, 200);

    const closed = await fetch(base + "/v1/rooms/" + created.code, {
      method: "DELETE",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ token: created.token }),
    });
    assert.equal(closed.status, 200);
    const missing = await fetch(base + "/v1/rooms/" + created.code);
    assert.equal(missing.status, 404);
  } finally {
    child.kill();
  }
});
