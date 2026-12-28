// Prepara lo que dibuja el reloj: textos ya formateados y siempre desde el punto de
// vista de quien pregunta (posición 0 = yo, 1 = rival).
import * as R from "./reglas.js";

const mil = (n) => String(Math.round(n)).replace(/\B(?=(\d{3})+(?!\d))/g, ".");
const dec = (n) => n.toFixed(1).replace(".", ",");
const pct = (v) => (v === null ? "—" : (v >= 0 ? "+" : "-") + dec(Math.abs(v) * 100) + " %");
const hm = (s) => { const m = Math.round(s / 60); return Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0"); };
const rit = (s) => (s === null ? "—" : Math.floor(s / 60) + ":" + String(Math.round(s) % 60).padStart(2, "0"));
const conUnidad = (v, u) => (v === null ? "—" : u === "%" ? pct(v) : u === "m" ? dec(v / 1000) + " km" : u === "s" ? "a " + v + " s" : mil(v));
const texto = (id, v) => (id === "Km" || id === "Ritmo" ? pct(v) : id === "Gym" ? hm(v) : mil(v));
const NOMBRES = { km: "Corre", ritmo: "Ritmo", gym: "Gym", pasos: "Pasos" };

// Longitud de cada barra (0-100) respecto a la mayor.
function barras(v) {
  const m = Math.max(v[0] ?? 0, v[1] ?? 0);
  return v.map((x) => (m > 0 && x > 0 ? Math.round((x / m) * 100) : 0));
}
const filas = (cs) => cs.map((c) => [c.id, texto(c.id, c.v[0]), texto(c.id, c.v[1]), c.g, ...barras(c.v)]);
const cuenta = (cs) => [0, 1].map((k) => cs.filter((c) => c.g === k).length);

export function vista(yo, el, hoy) {
  if (!yo?.pers) return { e: "elige", ocupado: el?.pers ? el.pers[0] : -1 };
  if (!el?.pers) return { e: "espera", yo: { p: yo.pers } };
  const js = [yo, el], p = R.partida(js, hoy), lun = R.lunes(hoy), desde = Math.max(lun, p.inicio);
  const f = new Date(hoy * 864e5), mes1 = Math.max(p.inicio, Math.round(Date.UTC(f.getUTCFullYear(), f.getUTCMonth(), 1) / 864e5));

  const pasos = js.map((j) => j.dias[hoy]?.[0] ?? 0), pisos = js.map((j) => j.dias[hoy]?.[1] ?? 0);
  const dia = [["Pasos", pasos], ["Pisos", pisos]].map(([id, v]) => ({ id, v, g: R.gana(v[0], v[1]) }));
  const sem = R.categorias(js, desde, hoy), mes = R.categorias(js, mes1, hoy);
  const rd = R.retoDia(js, hoy), rs = R.retoSemana(js, lun, p.inicio);

  const alto = Math.max(...p.alt), i = Math.max(0, R.PICOS.findIndex((x) => x[1] > alto));
  const [pico, techo] = R.PICOS[i], suelo = i ? R.PICOS[i - 1][1] : 0;

  const [, ckm, crit, cgym] = sem;
  const kms = js.map((j) => Object.values(j.acts).filter((a) => a[1] === R.RUN && a[0] >= desde && a[0] <= hoy));
  const mejor = kms.map((l) => { const r = l.filter((a) => a[3] >= 5000).map((a) => (a[2] / a[3]) * 1000); return r.length ? Math.min(...r) : null; });
  const larga = js.map((j) => R.mejoraLarga(j, lun, lun + 6));
  const largaKm = kms.map((l) => (l.length ? dec(Math.max(...l.map((a) => a[3])) / 1000) + " km" : "—"));

  const r = yo.retos?.[lun];
  let propio;
  if (r) {
    const [t, n] = r, obj = R.objetivo(yo, lun, t, n), h = R.progreso(yo, lun, t, obj);
    const fmt = (v) => (v === null ? "—" : t === "km" ? dec(v) + " km" : t === "gym" ? hm(v * 60) : t === "ritmo" ? rit(v) : v + " días");
    propio = {
      t: t === "pasos" ? mil(obj) + " pasos, 5 días" : `${NOMBRES[t]} ${fmt(obj)}`, n, m: R.METROS.propio[n], h: fmt(h), ok: R.cumplido(t, obj, h),
      pc: h === null || !obj ? 0 : Math.min(100, Math.round((t === "pasos" ? h / 5 : t === "ritmo" ? obj / h : h / obj) * 100)),
    };
  } else {
    // Opciones: [tipo, título, [objetivo suave, normal, valiente]]
    propio = { op: ["km", "ritmo", "gym", "pasos"].map((t) => {
      const o = [0, 1, 2].map((n) => R.objetivo(yo, lun, t, n));
      return o[0] === null ? null : [t, { km: "Más km", ritmo: "Más rápido", gym: "Más gym", pasos: "Pasos, 5 días" }[t], o.map((v) => (t === "km" ? dec(v) + " km" : t === "gym" ? hm(v * 60) : t === "ritmo" ? rit(v) + " /km" : mil(v)))];
    }).filter(Boolean), abierto: hoy - lun <= 2 || lun < p.inicio };
  }
  const c = p.cordada && hoy - p.cordada.dn <= 7 ? p.cordada : null;
  return {
    e: "ok", temp: p.temporada, dias: hoy - el.sync,
    yo: { p: yo.pers, a: p.alt[0], m: p.medallas[0], c: p.corona === 0 }, el: { p: el.pers, a: p.alt[1], m: p.medallas[1], c: p.corona === 1 },
    pico: [pico, techo, suelo],
    marc: [["Hoy", cuenta(dia), filas(dia)], ["Semana", cuenta(sem), filas(sem)], ["Mes", cuenta(mes), filas(mes)]],
    reto: { t: rd.t, d: rd.d, u: rd.u, v: rd.bruto.map((v) => conUnidad(v, rd.u)), pc: barras(rd.u === "%" ? rd.bruto.map((v) => 1 + v) : rd.bruto), g: rd.g, falta: rd.entreno && rd.v[0] === null },
    sem: { t: rs.t, d: rs.d, v: rs.v.map((v) => conUnidad(v, rs.u)), g: rs.g, dias: lun + 6 - hoy, ritmo: rs.u === "s" ? (yo.ritmos?.[lun] ? rit(yo.ritmos[lun][0]) : "") : null },
    run: { r: mejor.map(rit), rp: crit.v.map(pct), rg: crit.g, k: kms.map((l) => dec(l.reduce((s, a) => s + a[3], 0) / 1000)), kp: ckm.v.map(pct), kg: ckm.g },
    fondo: { k: largaKm, p: larga.map(pct), pc: larga.map((v) => (v === null ? 0 : Math.max(0, Math.round((v / 0.2) * 100)))), g: R.gana(...larga) },
    gym: { t: cgym.v.map(hm), s: js.map((j) => Object.values(j.acts).filter((a) => a[1] === R.GYM && a[0] >= desde && a[0] <= hoy).length), g: cgym.g, r: js.map((j) => Math.max(R.rachaGym(j, lun), R.rachaGym(j, lun - 7))) },
    propio, premio: p.pendientes[0][0] ?? null,
    cord: c && { t: ["Gym", "Run", "Hyrox"][c.cat] + (c.cat === R.RUN ? ` · ${dec(c.km)} km` : ` · ${c.min} min`), p: c.m && !c.m.includes(null) ? c.m.map(pct) : null },
    cer: p.semana && { id: p.semana.lun, v: p.semana.total, g: p.semana.g },
    camp: p.campeones.length ? p.campeones[p.campeones.length - 1] : null,
  };
}
