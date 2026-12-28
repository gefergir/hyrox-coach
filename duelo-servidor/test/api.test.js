import test, { mock } from "node:test";
import assert from "node:assert/strict";

const discos = new Map();
mock.module("@vercel/blob", { namedExports: {
  get: async (r) => (discos.has(r) ? { statusCode: 200, stream: new Response(discos.get(r)).body } : null),
  put: async (r, t) => { discos.set(r, t); },
} });
const { default: handler } = await import("../api/duelo.js");

const hoy = Math.floor(Date.now() / 864e5);
async function llamar(body, method = "POST") {
  const res = { codigo: 0, setHeader() {}, status(c) { this.codigo = c; return this; }, json(d) { this.d = d; return this; }, send(t) { this.d = JSON.parse(t); this.t = t; return this; } };
  await handler({ method, body }, res);
  return res;
}
const base = (j, k, extra = {}) => ({ g: "partida-de-prueba", j, k: k.repeat(20), hoy, dias: [[hoy, 5000 + j * 100, 3, 4000]], acts: [], ...extra });

test("partida entre dos relojes, puestos cerrados y peticiones malas", async () => {
  assert.equal((await llamar({}, "GET")).codigo, 405);
  assert.equal((await llamar({ j: 0 })).codigo, 400);
  assert.equal((await llamar(base(0, "a", { g: "../otro/sitio" }))).codigo, 400);
  assert.equal((await llamar(base(0, "a"))).d.e, "elige");
  assert.equal((await llamar(base(0, "a", { pers: [2, 0] }))).d.e, "espera");
  assert.equal((await llamar(base(1, "a"))).codigo, 409);
  assert.equal((await llamar(base(0, "b"))).codigo, 403);
  assert.equal((await llamar(base(1, "b"))).d.ocupado, 2);
  assert.equal((await llamar(base(1, "b", { pers: [2, 0] }))).d.e, "elige");
  const r = await llamar(base(1, "b", { pers: [6, 0], propio: ["km", 1] }));
  assert.equal(r.d.e, "ok");
  assert.equal(r.d.propio.n, 1);
  assert.ok(!r.t.includes("null"));
  assert.equal((await llamar(base(0, "a", { g: "otra-partida-1" }))).d.e, "elige");
});
