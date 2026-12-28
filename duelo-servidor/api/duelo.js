// POST /api/duelo  {j: 0|1, k: identificador del reloj, hoy, dias, acts, ...}
// Cada jugador se guarda en su propio archivo privado: los dos relojes nunca escriben
// en el mismo sitio. El primer reloj que usa un puesto se lo queda.
import { get, put } from "@vercel/blob";
import { createHash, timingSafeEqual } from "node:crypto";
import { Mala, unir } from "../lib/entrada.js";
import { vista } from "../lib/vista.js";

const ruta = (n) => `duelo/jugador-${n}.json`;
async function leer(n) {
  const r = await get(ruta(n), { access: "private", useCache: false });
  if (!r) return null;
  if (r.statusCode !== 200) throw new Error("lectura " + r.statusCode);
  return JSON.parse(await new Response(r.stream).text());
}

export default async function handler(req, res) {
  res.setHeader("Cache-Control", "no-store");
  if (req.method !== "POST") return res.status(405).json({ error: "metodo" });
  const b = req.body;
  if (!b || typeof b !== "object" || (b.j !== 0 && b.j !== 1) || typeof b.k !== "string" || b.k.length < 16 || b.k.length > 128) return res.status(400).json({ error: "datos" });
  try {
    const [yo, el] = await Promise.all([leer(b.j), leer(1 - b.j)]);
    const h = createHash("sha256").update(b.k).digest("hex");
    if (yo && !timingSafeEqual(Buffer.from(yo.h), Buffer.from(h))) return res.status(403).json({ error: "puesto ocupado" });
    // Un mismo reloj no puede ocupar los dos puestos.
    if (el && el.h === h) return res.status(409).json({ error: "mismo reloj" });
    const j = unir(yo, b, el);
    j.h = h;
    await put(ruta(b.j), JSON.stringify(j), { access: "private", allowOverwrite: true, addRandomSuffix: false, contentType: "application/json" });
    return res.status(200).json(vista(j, el, b.hoy));
  } catch (e) {
    if (e instanceof Mala) return res.status(400).json({ error: e.message });
    console.error(e);
    return res.status(500).json({ error: "servidor" });
  }
}
