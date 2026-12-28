// Valida lo que envía el reloj y lo une a lo guardado del jugador.
const entero = (v, min, max) => Number.isInteger(v) && v >= min && v <= max;
const RETENER = 400;
export class Mala extends Error {}

export function unir(guardado, b, otro, ahora = Date.now()) {
  const j = guardado ?? { dias: {}, acts: {}, premios: {}, retos: {}, ritmos: {}, sync: 0 };
  const real = Math.floor(ahora / 864e5);
  if (!entero(b.hoy, real - 1, real + 1)) throw new Mala("fecha");
  const hoy = b.hoy, lun = hoy - ((((hoy + 3) % 7) + 7) % 7);

  for (const d of (Array.isArray(b.dias) ? b.dias : []).slice(0, 10)) {
    if (!Array.isArray(d) || !entero(d[0], hoy - 10, hoy) || !entero(d[1], 0, 200000) || !entero(d[2], 0, 2000) || !entero(d[3], 0, 300000)) continue;
    // Los contadores del día solo crecen: un envío antiguo no puede bajar el total.
    const v = j.dias[d[0]] ?? [0, 0, 0];
    j.dias[d[0]] = [Math.max(v[0], d[1]), Math.max(v[1], d[2]), Math.max(v[2], d[3])];
  }
  for (const a of (Array.isArray(b.acts) ? b.acts : []).slice(0, 150)) {
    if (!Array.isArray(a) || !entero(a[0], 1, 4e9) || !entero(a[1], hoy - 60, hoy) || !entero(a[2], 0, 2) || !entero(a[3], 600, 86400) || !entero(a[4], 0, 300000)) continue;
    j.acts[a[0]] = [a[1], a[2], a[3], a[4]];
  }
  // El personaje se elige una sola vez y no puede repetirse.
  if (Array.isArray(b.pers) && !j.pers && entero(b.pers[0], 0, 7) && entero(b.pers[1], 0, 4) && otro?.pers?.[0] !== b.pers[0]) {
    j.pers = [b.pers[0], b.pers[1]];
    j.inicio = hoy;
  }
  if (Array.isArray(b.premio) && entero(b.premio[0], hoy - 7, hoy) && ["sube", "baja"].includes(b.premio[1]) && !j.premios[b.premio[0]]) j.premios[b.premio[0]] = b.premio[1];
  // El reto propio se elige de lunes a miércoles (la primera semana, cualquier día) y no se cambia.
  const primera = Math.max(j.inicio ?? 0, otro?.inicio ?? 0) >= lun;
  if (Array.isArray(b.propio) && !j.retos[lun] && (hoy - lun <= 2 || primera) && ["km", "ritmo", "gym", "pasos"].includes(b.propio[0]) && entero(b.propio[1], 0, 2)) j.retos[lun] = [b.propio[0], b.propio[1]];
  // El ritmo anunciado solo vale para carreras que empiecen después.
  if (Array.isArray(b.ritmo) && !j.ritmos[lun] && entero(b.ritmo[0], 150, 720) && entero(b.ritmo[1], 1, 4e9)) j.ritmos[lun] = [b.ritmo[0], b.ritmo[1]];

  for (const k of Object.keys(j.dias)) if (+k < hoy - RETENER) delete j.dias[k];
  for (const k of Object.keys(j.acts)) if (j.acts[k][0] < hoy - RETENER) delete j.acts[k];
  j.sync = Math.max(j.sync, hoy);
  return j;
}
