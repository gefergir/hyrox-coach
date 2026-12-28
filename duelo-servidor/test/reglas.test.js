import test from "node:test";
import assert from "node:assert/strict";
import * as R from "../lib/reglas.js";
import { unir } from "../lib/entrada.js";
import { vista } from "../lib/vista.js";

const L = R.lunes(20820); // un lunes
const nuevo = (inicio = L, sync = L + 60) => ({ pers: [0, 0], inicio, sync, dias: {}, acts: {}, premios: {}, retos: {}, ritmos: {} });
let s = 1000000;
const act = (j, dn, cat, min, km = 0, start = (s += 5000)) => { j.acts[start] = [dn, cat, min * 60, km * 1000]; return start; };
const par = () => [nuevo(), { ...nuevo(), pers: [1, 0] }];

test("los días cierran cuando los dos han sincronizado después", () => {
  const js = par();
  js[0].dias[L] = [9000, 5, 6000]; js[1].dias[L] = [8000, 5, 6000];
  js[1].sync = L;
  assert.equal(R.partida(js, L + 1).cerrado, L - 1);
  js[1].sync = L + 1;
  const p = R.partida(js, L + 1);
  assert.equal(p.cerrado, L);
  assert.deepEqual(p.medallas[0], [0, 0, 1]);
  assert.equal(p.alt[0], 20); // el lunes pide entreno: nadie gana el reto
});

test("si uno deja de sincronizar, el día se cierra tras una semana", () => {
  const js = par(); js[1].sync = L;
  assert.equal(R.partida(js, L + 9).cerrado, L + 1);
});

test("el reto del día vale con cualquier entreno de 45 min", () => {
  for (const cat of [0, 1, 2]) {
    const js = par();
    js[0].dias[L] = [9000, 0, 0]; js[1].dias[L] = [5000, 0, 0];
    act(js[1], L, cat, 50);
    assert.equal(R.retoDia(js, L).g, 1);
  }
});

test("bola de nieve: baja al otro y nunca por debajo de cero", () => {
  const js = par(), m = L + 1;
  js[0].dias[m] = [9000, 0, 0]; js[1].dias[m] = [5000, 0, 0];
  js[0].premios[m] = "baja";
  const p = R.partida(js, m + 1);
  assert.deepEqual(p.alt, [20, 0]);
});

test("en run gana quien más mejora, no el más rápido", () => {
  const js = par();
  for (let k = 1; k <= 4; k++) { act(js[0], L - 7 * k, 1, 53, 10); act(js[1], L - 7 * k, 1, 60, 10); }
  act(js[0], L, 1, 52, 10); act(js[1], L, 1, 58, 10);
  const [, k, r] = R.categorias(js, L, L + 6);
  assert.equal(r.g, 1);
  assert.equal(k.g, -1);
});

test("la mejora tiene tope", () => {
  const j = nuevo();
  act(j, L - 7, 1, 60, 10); act(j, L, 1, 100, 20);
  assert.equal(R.mejoraKm(j, L, L + 6), 0.2);
  assert.equal(R.mejoraRitmo(j, L, L + 6), 0.04);
});

test("a media semana la mejora de km se compara con la parte proporcional", () => {
  const j = nuevo();
  for (let k = 1; k <= 4; k++) act(j, L - 7 * k, 1, 60, 14);
  act(j, L, 1, 25, 4.4);
  assert.ok(Math.abs(R.mejoraKm(j, L, L + 1) - 0.1) < 1e-9);
});

test("gym: sesiones de 90 min como mucho y empate con menos de 10 min", () => {
  const js = par();
  act(js[0], L, 0, 200); act(js[1], L, 0, 85);
  assert.equal(R.categorias(js, L, L + 6)[3].g, -1);
  assert.equal(R.categorias(js, L, L + 6)[3].v[0], 5400);
});

test("cordada: mismo entreno a la vez sube a los dos", () => {
  const js = par();
  const a = act(js[0], L, 2, 60); act(js[1], L, 2, 60, 0, a + 300);
  assert.deepEqual(R.partida(js, L + 1).alt, [40, 40]);
  const ks = par();
  const b = act(ks[0], L, 2, 60); act(ks[1], L, 2, 60, 0, b + 4000);
  assert.deepEqual(R.partida(ks, L + 1).alt, [0, 0]);
});

test("clava el ritmo: solo cuentan carreras posteriores al anuncio", () => {
  const js = par(), w = L + 7;
  act(js[0], w, 1, 30, 6, 5000000); act(js[0], w + 1, 1, 33, 6, 5100000);
  js[0].ritmos[w] = [330, 5050000];
  const r = R.retoSemana(js, w, L);
  assert.equal(r.t, "Clava el ritmo");
  assert.deepEqual(r.v, [0, null]);
  assert.equal(r.g, 0);
});

test("reto propio: se cumple y suma según la dificultad", () => {
  const js = par();
  for (let k = 1; k <= 4; k++) act(js[0], L - 7 * k, 0, 60);
  js[0].retos[L] = ["gym", 2];
  act(js[0], L, 0, 70); act(js[1], L, 0, 70);
  assert.equal(R.objetivo(js[0], L, "gym", 2), 69);
  const con = R.partida(js, L + 7).alt[0]; js[0].retos = {};
  assert.equal(con - R.partida(js, L + 7).alt[0], 70);
});

test("rescate: las medallas valen doble si el otro saca más de 500 m", () => {
  const js = par();
  for (let d = L; d < L + 90; d++) { js[0].dias[d] = [10000, 20, 9000]; js[1].dias[d] = [5000, 5, 4000]; }
  js[0].sync = js[1].sync = L + 95;
  const p = R.partida(js, L + 60);
  js[1].dias[L + 60] = [20000, 0, 0]; js[1].premios[L + 60] = "baja";
  assert.ok(p.alt[0] - p.alt[1] > 500);
  assert.equal(R.partida(js, L + 61).alt[1] - p.alt[1], 40 + 50); // bronce doble y récord de pasos
});

test("la temporada acaba en el Everest y empieza otra", () => {
  const js = par();
  for (let d = L; d < L + 300; d++) js[0].dias[d] = [10000, 20, 9000];
  js[0].sync = js[1].sync = L + 301;
  const p = R.partida(js, L + 300);
  assert.ok(p.temporada > 1); assert.equal(p.campeones[0], 0);
});

test("entrada: personaje para siempre, sin repetir y sin fechas falsas", () => {
  const ahora = L * 864e5 + 1e7, b = { hoy: L, dias: [[L, 100, 1, 50], [L + 5, 9, 9, 9], [L - 1, "x", 0, 0]], acts: [[5, L, 1, 1800, 5000], [6, L, 9, 1800, 1]], pers: [2, 0] };
  const j = unir(null, b, null, ahora);
  assert.deepEqual(j.pers, [2, 0]);
  assert.deepEqual(Object.keys(j.dias), [String(L)]);
  assert.deepEqual(Object.keys(j.acts), ["5"]);
  assert.deepEqual(unir(j, { hoy: L, pers: [3, 0] }, null, ahora).pers, [2, 0]);
  assert.equal(unir(null, b, { pers: [2, 1] }, ahora).pers, undefined);
  assert.throws(() => unir(null, { hoy: L + 30 }, null, ahora));
  unir(j, { hoy: L, dias: [[L, 50, 0, 0]] }, null, ahora);
  assert.equal(j.dias[L][0], 100);
});

test("vista: estados y perspectiva simétrica", () => {
  const js = par();
  assert.equal(vista(null, null, L).e, "elige");
  assert.equal(vista(js[0], null, L).e, "espera");
  for (let d = L - 20; d <= L + 20; d++) { js[0].dias[d] = [9000 + d % 7, 3, 7000]; js[1].dias[d] = [8000 + d % 5 * 900, 9, 6000]; }
  for (let k = -3; k <= 2; k++) { act(js[0], L + 7 * k + 1, 1, 50, 10); act(js[1], L + 7 * k + 2, 1, 50, 8); act(js[1], L + 7 * k + 3, 0, 60); }
  for (let h = L; h <= L + 20; h++) {
    const a = vista(js[0], js[1], h), b = vista(js[1], js[0], h);
    assert.deepEqual([a.yo.a, a.el.a], [b.el.a, b.yo.a]);
    assert.ok(JSON.stringify(a).length < 4000);
    assert.ok(!JSON.stringify(a).match(/NaN|undefined|Infinity/));
  }
});

test("una partida realista queda reñida y llega a la cima en unos meses", () => {
  const js = par(); let x = 7; const az = () => (x = (x * 16807) % 2147483647) / 2147483647;
  for (let d = L - 28; d < L + 365; d++) js.forEach((j, k) => {
    j.dias[d] = [Math.round(6000 + az() * 8000), Math.round(az() * 20), 7000];
    const w = R.diaSemana(d);
    if ([0, 1, 3, 5].includes(w)) act(j, d, [0, 1, 0, 2, 0, 1][w], 60 + az() * 20, w === 1 || w === 5 ? (k ? 7 : 11) + az() * 2 : 0, d * 86400 + 60000 + k * 60);
  });
  js.forEach((j) => { j.sync = L + 400; });
  const p = R.partida(js, L + 364);
  console.log("temporadas en un año:", p.temporada, "alturas:", p.alt, "campeones:", p.campeones);
  assert.ok(p.temporada >= 3 && p.temporada <= 6);
});
