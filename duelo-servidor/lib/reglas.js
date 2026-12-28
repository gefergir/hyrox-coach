// Reglas del Duelo. Todo el estado se calcula a partir de los datos en bruto de los
// dos jugadores: no se guarda ninguna puntuación, así que nunca se descuadra.
//
// Jugador: {
//   pers: [personaje, pelo], inicio: día en que eligió, sync: último día sincronizado,
//   dias: { dn: [pasos, pisos, metros] },
//   acts: { start: [dn, cat, segundos, metros] },   cat: 0 gym, 1 carrera, 2 hyrox
//   premios: { dn: "sube" | "baja" },
//   retos: { lunes: [tipo, nivel] },                 tipo: km, ritmo, gym, pasos
//   ritmos: { lunes: [seg/km, start mínimo] }
// }
// Los días son "números de día" (días desde 1970-01-01, hora local), como en el reloj.

export const GYM = 0, RUN = 1, HYROX = 2;
export const METROS = {
  bronce: 20, plata: 60, oro: 150, retoDia: 30, retoSemana: 60, fondoMes: 100,
  cordada: 40, extraCordada: 10, record: 50, propio: [20, 40, 70],
};
export const PICOS = [["Montdúver", 841], ["Penyagolosa", 1813], ["Mulhacén", 3479], ["Mont Blanc", 4806], ["Aconcagua", 6961], ["Everest", 8849]];
const CIMA = 8849, TOPE_KM = 0.2, TOPE_RITMO = 0.04, TOPE_GYM = 5400, MARGEN_GYM = 600;
const RESCATE = 500, JUNTOS = 1200, MIN_ENTRENO = 2700;

export const diaSemana = (dn) => (((dn + 3) % 7) + 7) % 7;
export const lunes = (dn) => dn - diaSemana(dn);
const mesDe = (dn) => { const f = new Date(dn * 864e5); return f.getUTCFullYear() * 12 + f.getUTCMonth(); };
const primerDia = (m) => Math.round(Date.UTC(Math.floor(m / 12), m % 12, 1) / 864e5);
const suma = (l) => l.reduce((a, b) => a + b, 0);
const media = (l) => (l.length ? suma(l) / l.length : null);

const cacheActs = new WeakMap();
function actividades(j) {
  let l = cacheActs.get(j);
  if (!l) {
    l = Object.entries(j.acts).map(([s, a]) => ({ start: +s, dn: a[0], cat: a[1], secs: a[2], km: a[3] / 1000 })).sort((a, b) => a.start - b.start);
    cacheActs.set(j, l);
  }
  return l;
}
const actsEntre = (j, a, b, cat) => actividades(j).filter((x) => x.dn >= a && x.dn <= b && (cat === undefined || x.cat === cat));
const dato = (j, dn, i) => (j.dias[dn] ? j.dias[dn][i] : 0);
const datosEntre = (j, a, b, i) => { const l = []; for (let d = a; d <= b; d++) if (j.dias[d]) l.push(j.dias[d][i]); return l; };
const ritmo = (a) => a.secs / a.km;
const km = (j, a, b) => suma(actsEntre(j, a, b, RUN).map((x) => x.km));
const gym = (j, a, b) => suma(actsEntre(j, a, b, GYM).map((x) => Math.min(x.secs, TOPE_GYM)));
const larga = (j, a, b) => actsEntre(j, a, b, RUN).reduce((m, x) => (!m || x.km > m.km ? x : m), null);
// Mejor ritmo en una carrera de 5 km o más: así un día suave o de series no penaliza.
const mejorRitmo = (j, a, b, min = 5) => { const l = actsEntre(j, a, b, RUN).filter((x) => x.km >= min).map(ritmo); return l.length ? Math.min(...l) : null; };

// Las cuatro semanas anteriores a "desde", solo las que tienen datos.
function semanasPrevias(desde, f) {
  const l = [];
  for (let k = 1; k <= 4; k++) { const v = f(desde - 7 * k, desde - 7 * k + 6); if (v) l.push(v); }
  return l;
}
const topado = (v, tope) => Math.min(v, tope);

export function mejoraKm(j, a, b) {
  const hecho = km(j, a, b);
  const base = media(semanasPrevias(lunes(a), (x, y) => km(j, x, y)));
  if (!hecho) return null;
  return base ? topado(hecho / (base * (b - a + 1) / 7) - 1, TOPE_KM) : 0;
}
export function mejoraRitmo(j, a, b) {
  const hecho = mejorRitmo(j, a, b);
  const base = media(semanasPrevias(lunes(a), (x, y) => mejorRitmo(j, x, y)));
  if (!hecho) return null;
  return base ? topado(base / hecho - 1, TOPE_RITMO) : 0;
}
const largaHabitual = (j, a) => media(semanasPrevias(a, (x, y) => larga(j, x, y)?.km));
export function mejoraLarga(j, a, b) {
  const l = larga(j, a, b), base = largaHabitual(j, a);
  if (!l) return null;
  return base ? topado(l.km / base - 1, TOPE_KM) : 0;
}
function mejoraRitmoLargo(j, a, b) {
  const base = largaHabitual(j, a), l = larga(j, a, b);
  if (!l || (base && l.km < base * 0.8)) return null;
  const antes = media(semanasPrevias(a, (x, y) => { const r = larga(j, x, y); return r && ritmo(r); }));
  return antes ? topado(antes / ritmo(l) - 1, TOPE_RITMO) : 0;
}
export function rachaGym(j, lun) {
  let n = 0;
  for (let w = lun; actsEntre(j, w, w + 6, GYM).length >= 2; w -= 7) n++;
  return n;
}

const redondo = (v) => (v === null ? null : Math.round(v * 1000) / 1000);
// Compara dos valores: 0 gana el primero, 1 el segundo, -1 empate. null pierde siempre.
export function gana(a, b, margen = 0) {
  if (a === null && b === null) return -1;
  if (a === null) return 1;
  if (b === null) return 0;
  return Math.abs(a - b) <= margen ? -1 : a > b ? 0 : 1;
}

// Las cinco categorías con medalla, para una semana o un mes.
export function categorias(js, a, b) {
  const fila = (id, f, margen = 0) => { const v = js.map(f); return { id, v, g: v[0] || v[1] ? gana(v[0], v[1], margen) : -1 }; };
  const filas = [
    fila("Pasos", (j) => suma(datosEntre(j, a, b, 0))),
    fila("Km", (j) => redondo(mejoraKm(j, a, b))),
    fila("Ritmo", (j) => redondo(mejoraRitmo(j, a, b))),
    fila("Gym", (j) => gym(j, a, b), MARGEN_GYM),
    fila("Hyrox", (j) => actsEntre(j, a, b, HYROX).length),
  ];
  const [, k, r, g] = filas;
  for (const f of [k, r]) f.g = gana(f.v[0], f.v[1]);
  if (g.g === -1 && g.v[0] && g.v[1]) g.g = gana(rachaGym(js[0], lunes(b)), rachaGym(js[1], lunes(b)));
  return filas;
}

const RETOS_DIA = [
  { t: "Entreno y pasos", d: "45 min de lo que toque y más pasos", u: "pasos", entreno: true, f: (j, dn) => dato(j, dn, 0) },
  { t: "Caza de pasos", d: "Más pasos hoy", u: "pasos", f: (j, dn) => dato(j, dn, 0) },
  { t: "Escaleras", d: "Más pisos subidos", u: "pisos", f: (j, dn) => dato(j, dn, 1) },
  { t: "Supera tu media", d: "Más pasos sobre tu día normal", u: "%", i: 0 },
  { t: "Entreno y pisos", d: "45 min de lo que toque y más pisos", u: "pisos", entreno: true, f: (j, dn) => dato(j, dn, 1) },
  { t: "Km del día", d: "Andando y corriendo, sobre tu media", u: "%", i: 2 },
  { t: "Domingo activo", d: "Más pasos que tus domingos", u: "%", i: 0, domingo: true },
];
export function retoDia(js, dn) {
  const r = RETOS_DIA[diaSemana(dn)];
  if (r.f) {
    const v = js.map((j) => (r.entreno && !actsEntre(j, dn, dn).some((x) => x.secs >= MIN_ENTRENO) ? null : r.f(j, dn)));
    return { ...r, v, bruto: js.map((j) => r.f(j, dn)), g: v[0] || v[1] ? gana(v[0], v[1]) : -1 };
  }
  const bases = js.map((j) => media(r.domingo ? [7, 14, 21, 28].map((k) => dato(j, dn - k, r.i)).filter(Boolean) : datosEntre(j, dn - 28, dn - 1, r.i).filter(Boolean)));
  // Si a alguno le falta historial, ese día se compara el total.
  if (bases.some((b) => !b)) {
    const v = js.map((j) => dato(j, dn, r.i));
    return { ...r, u: r.i === 2 ? "m" : "pasos", v, bruto: v, g: gana(v[0], v[1]) };
  }
  const v = js.map((j, k) => redondo(dato(j, dn, r.i) / bases[k] - 1));
  return { ...r, v, bruto: v, g: gana(v[0], v[1]) };
}

export function retoSemana(js, lun, inicio) {
  const n = ((((lun - lunes(inicio)) / 7) % 4) + 4) % 4, fin = lun + 6;
  if (n === 0) { const v = js.map((j) => redondo(mejoraLarga(j, lun, fin))); return { t: "Duelo de fondo", d: "Alarga tu tirada habitual", u: "%", v, g: gana(v[0], v[1]) }; }
  if (n === 1) {
    const v = js.map((j) => {
      const r = j.ritmos?.[lun];
      const a = r && actsEntre(j, lun, fin, RUN).find((x) => x.start >= r[1] && x.km >= 3);
      return a ? Math.round(Math.abs(ritmo(a) - r[0])) : null;
    });
    return { t: "Clava el ritmo", d: "Di un ritmo y acércate", u: "s", v, g: gana(v[0] === null ? null : -v[0], v[1] === null ? null : -v[1]) };
  }
  if (n === 2) { const v = js.map((j) => redondo(mejoraRitmoLargo(j, lun, fin))); return { t: "Fondo a ritmo", d: "Mejora el ritmo de tu tirada larga", u: "%", v, g: gana(v[0], v[1]) }; }
  const v = js.map((j) => ([GYM, RUN, HYROX].every((c) => actsEntre(j, lun, fin, c).length) ? redondo(mejoraKm(j, lun, fin)) : null));
  return { t: "Completo", d: "Gym, run y Hyrox en la semana", u: "%", v, g: gana(v[0], v[1]) };
}

export function reyFondo(js, mes) {
  const top = (j, m) => { const l = actsEntre(j, primerDia(m), primerDia(m + 1) - 1, RUN).map((x) => x.km).sort((a, b) => b - a); return l.length >= 2 ? l[0] + l[1] : null; };
  const v = js.map((j) => { const h = top(j, mes), b = top(j, mes - 1); return h === null ? null : b ? redondo(topado(h / b - 1, TOPE_KM)) : 0; });
  return { v, g: gana(v[0], v[1]) };
}

// Reto contra uno mismo. Objetivo según las cuatro semanas anteriores.
export function objetivo(j, lun, tipo, nivel) {
  const f = [1, 1.07, 1.15][nivel], fr = [1, 0.98, 0.96][nivel];
  if (tipo === "km") return Math.round((media(semanasPrevias(lun, (a, b) => km(j, a, b))) ?? 5) * f * 10) / 10;
  if (tipo === "gym") return Math.round(((media(semanasPrevias(lun, (a, b) => gym(j, a, b))) ?? 2700) * f) / 60);
  if (tipo === "pasos") return Math.round(((media(datosEntre(j, lun - 28, lun - 1, 0)) ?? 7000) * f) / 100) * 100;
  const r = media(semanasPrevias(lun, (a, b) => mejorRitmo(j, a, b)));
  return r ? Math.round(r * fr) : null;
}
export function progreso(j, lun, tipo, obj) {
  if (tipo === "km") return Math.round(km(j, lun, lun + 6) * 10) / 10;
  if (tipo === "gym") return Math.round(gym(j, lun, lun + 6) / 60);
  if (tipo === "pasos") return datosEntre(j, lun, lun + 6, 0).filter((p) => p >= obj).length;
  const r = mejorRitmo(j, lun, lun + 6);
  return r ? Math.round(r) : null;
}
export const cumplido = (tipo, obj, hecho) => (obj === null || hecho === null ? false : tipo === "ritmo" ? hecho <= obj : tipo === "pasos" ? hecho >= 5 : hecho >= obj);

function records(j, dn) {
  let n = 0;
  const previos = datosEntre(j, dn - 365, dn - 1, 0);
  if (previos.length >= 14 && dato(j, dn, 0) > Math.max(...previos)) n++;
  const antes = actsEntre(j, 0, dn - 1, RUN), hoy = actsEntre(j, dn, dn, RUN);
  for (const min of [5, 10]) {
    const p = antes.filter((x) => x.km >= min).map(ritmo), h = hoy.filter((x) => x.km >= min).map(ritmo);
    if (p.length >= 3 && h.length && Math.min(...h) < Math.min(...p)) n++;
  }
  if (antes.length >= 3 && hoy.length && Math.max(...hoy.map((x) => x.km)) > Math.max(...antes.map((x) => x.km))) n++;
  return n;
}

export function cordadas(js, dn) {
  const usadas = new Set(), l = [];
  for (const a of actsEntre(js[0], dn, dn)) {
    const b = actsEntre(js[1], dn, dn).find((x) => x.cat === a.cat && !usadas.has(x.start) && Math.abs(x.start - a.start) <= JUNTOS);
    if (b) { usadas.add(b.start); l.push([a, b]); }
  }
  return l;
}

// Recorre los días cerrados y devuelve la partida.
export function partida(js, hoy) {
  const inicio = Math.max(js[0].inicio, js[1].inicio);
  const p = { inicio, temporada: 1, alt: [0, 0], medallas: [[0, 0, 0], [0, 0, 0]], corona: -1, campeones: [], pendientes: [[], []], semana: null, cordada: null, cerrado: inicio - 1 };
  const sube = (k, m) => { p.alt[k] = Math.max(0, p.alt[k] + m); };
  // Un día se cierra cuando los dos han sincronizado después, o tras una semana de espera.
  const cerrable = (dn) => dn < hoy && ((js[0].sync > dn && js[1].sync > dn) || hoy - dn > 7);
  for (let dn = inicio; cerrable(dn); dn++) {
    const doble = [p.alt[1] - p.alt[0] > RESCATE ? 2 : 1, p.alt[0] - p.alt[1] > RESCATE ? 2 : 1];
    const medalla = (k, tipo, metros) => { if (k >= 0) { p.medallas[k][tipo]++; sube(k, metros * doble[k]); } };

    medalla(gana(dato(js[0], dn, 0), dato(js[1], dn, 0)), 2, METROS.bronce);
    const g = retoDia(js, dn).g;
    if (g >= 0) {
      const elegido = js[g].premios?.[dn];
      if (elegido === "baja") sube(1 - g, -METROS.retoDia); else sube(g, METROS.retoDia);
      if (!elegido && hoy - dn <= 3) p.pendientes[g].push(dn);
    }
    for (const par of cordadas(js, dn)) {
      sube(0, METROS.cordada); sube(1, METROS.cordada);
      p.cordada = { dn, cat: par[0].cat, min: Math.round(par[0].secs / 60), km: par[0].km };
      if (par[0].cat === RUN) {
        const m = js.map((j, k) => { const b = media(semanasPrevias(lunes(dn), (x, y) => mejorRitmo(j, x, y, 3))); return b && par[k].km >= 3 ? redondo(b / ritmo(par[k]) - 1) : null; });
        const e = m.includes(null) ? -1 : gana(m[0], m[1]);
        if (e >= 0) sube(e, METROS.extraCordada);
        p.cordada.m = m;
      }
    }
    js.forEach((j, k) => sube(k, METROS.record * records(j, dn)));

    if (diaSemana(dn) === 6) {
      const lun = dn - 6, desde = Math.max(lun, inicio), cs = categorias(js, desde, dn), total = [0, 0];
      for (const c of cs) { medalla(c.g, 1, METROS.plata); if (c.g >= 0) total[c.g]++; }
      const rs = retoSemana(js, lun, inicio);
      if (rs.g >= 0) sube(rs.g, METROS.retoSemana);
      else if (rs.v[0] !== null) { sube(0, METROS.retoSemana); sube(1, METROS.retoSemana); }
      js.forEach((j, k) => {
        const r = j.retos?.[lun];
        if (!r) return;
        const obj = objetivo(j, lun, r[0], r[1]);
        if (cumplido(r[0], obj, progreso(j, lun, r[0], obj))) sube(k, METROS.propio[r[1]]);
      });
      p.semana = { lun, total, g: gana(total[0], total[1]) };
    }
    if (mesDe(dn + 1) !== mesDe(dn)) {
      const desde = Math.max(primerDia(mesDe(dn)), inicio);
      if (dn - desde >= 13) {
        for (const c of categorias(js, desde, dn)) medalla(c.g, 0, METROS.oro);
        const r = reyFondo(js, mesDe(dn));
        if (r.g >= 0) { sube(r.g, METROS.fondoMes); p.corona = r.g; }
        else if (r.v[0] !== null) { sube(0, METROS.fondoMes); sube(1, METROS.fondoMes); }
      }
    }
    p.cerrado = dn;
    if (Math.max(...p.alt) >= CIMA) {
      p.campeones.push(gana(p.alt[0], p.alt[1]));
      p.temporada++;
      p.alt = [0, 0];
    }
  }
  return p;
}
