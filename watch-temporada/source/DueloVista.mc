using Toybox.Application;
using Toybox.Attention;
using Toybox.Graphics;
using Toybox.Lang;
using Toybox.Math;
using Toybox.Time;
using Toybox.Timer;
using Toybox.WatchUi;

// Pantallas del Duelo. Medidas en fracciones de pantalla: valen para 390x390 (165) y
// 360x360 (265S).
class DueloView extends WatchUi.View {
    const YO = 0x2FF0A4;
    const EL = 0x4AA8FF;
    const NEGRO = 0x03090E;
    const HONDO = 0x062A3A;
    const HIELO = 0xEEFAFF;
    const SUAVE = 0xA9CFDD;
    const BLANCO = 0xFFFFFF;
    const FRAMES = 80;       // 8 s de animación; luego la pantalla queda quieta

    const CENTRO = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;
    const CAMINO = [[0.385, 0.90], [0.67, 0.825], [0.33, 0.71], [0.645, 0.595], [0.405, 0.475], [0.55, 0.385], [0.5, 0.285]];

    var e;                   // último estado recibido
    var pags;
    var pag;
    var periodo;
    var pers;                // elección en curso [personaje, aspecto]
    var paso;                // 0 personaje, 1 aspecto
    var frame;
    var timer;
    var w;
    var h;

    function initialize() {
        View.initialize();
        pag = 0;
        periodo = 1;
        pers = [0, 0];
        paso = 0;
        frame = 0;
        timer = null;
        e = null;
        pags = [];
    }

    function onShow() {
        Duelo.sincronizar();
        animar();
    }

    function onHide() {
        parar();
    }

    function animar() {
        frame = 0;
        if (timer == null) {
            timer = new Timer.Timer();
            timer.start(method(:onTick), 100, true);
        }
        WatchUi.requestUpdate();
    }

    function parar() {
        if (timer != null) {
            timer.stop();
            timer = null;
        }
    }

    function onTick() {
        frame += 1;
        if (frame >= FRAMES) {
            parar();
        }
        WatchUi.requestUpdate();
    }

    function modo() {
        if (e == null) {
            return :espera;
        }
        if ("elige".equals(e["e"])) {
            return Duelo.pendientes()["pers"] != null ? :espera : :elige;
        }
        return "ok".equals(e["e"]) ? :ok : :espera;
    }

    // Lee el estado nuevo y rehace la lista de pantallas sin perder la actual.
    function refrescar() {
        var nuevo = Duelo.estado();
        if (nuevo == e) {
            return;
        }
        e = nuevo;
        if (modo() == :elige && e["ocupado"] == pers[0]) {
            pers = [(pers[0] + 1) % Personaje.NOMBRES.size(), 0];
        }
        if (modo() != :ok) {
            return;
        }
        var actual = pag < pags.size() ? pags[pag] : null;
        pags = [];
        var cer = e["cer"];
        var estreno = false;
        if (cer != null && Application.Storage.getValue("dueloCer") != cer["id"]) {
            Application.Storage.setValue("dueloCer", cer["id"]);
            pags.add(:ceremonia);
            estreno = true;
        }
        pags.addAll([:montana, :reto, :semanal, :run, :fondo, :propio, :gym, :marcador, :medallas]);
        if (e["cord"] != null) {
            pags.add(:cordada);
        }
        if (cer != null && !estreno) {
            pags.add(:ceremonia);
        }
        pag = 0;
        for (var i = 0; i < pags.size(); i++) {
            if (!estreno && pags[i] == actual) {
                pag = i;
            }
        }
        if (estreno && (Attention has :vibrate)) {
            Attention.vibrate([new Attention.VibeProfile(80, 250), new Attention.VibeProfile(0, 120), new Attention.VibeProfile(80, 400)]);
        }
    }

    function move(d) {
        if (modo() == :elige) {
            if (paso == 1) {
                var n = Personaje.ASPECTOS.size();
                pers[1] = (pers[1] + d + n) % n;
            } else {
                var m = Personaje.NOMBRES.size();
                pers[0] = (pers[0] + d + m) % m;
                if (pers[0] == e["ocupado"]) {
                    pers[0] = (pers[0] + d + m) % m;
                }
            }
        } else if (modo() == :ok) {
            pag = (pag + d + pags.size()) % pags.size();
        }
        animar();
    }

    // START: la acción de cada pantalla.
    function accion() {
        var m = modo();
        if (m == :espera) {
            Duelo.sincronizar();
            WatchUi.requestUpdate();
            return;
        }
        if (m == :elige) {
            if (paso == 0 && Personaje.esPersona(pers[0])) {
                paso = 1;
                animar();
                return;
            }
            WatchUi.pushView(new WatchUi.Confirmation("¿" + Personaje.NOMBRES[pers[0]] + " para siempre?"),
                new DueloConfirmar(self), WatchUi.SLIDE_UP);
            return;
        }
        var p = pags[pag];
        if (p == :marcador) {
            periodo = (periodo + 1) % 3;
            animar();
        } else if (hayPremio() && (p == :montana || p == :reto)) {
            var menu = new WatchUi.Menu2({:title => "¡Reto ganado!"});
            menu.addItem(new WatchUi.MenuItem("Subes tú", "+30 m", "sube", {}));
            menu.addItem(new WatchUi.MenuItem("Baja " + Config.RIVAL, "Bola de nieve: -30 m", "baja", {}));
            WatchUi.pushView(menu, new DueloPremio(e["premio"]), WatchUi.SLIDE_UP);
        } else if (p == :propio && puedeElegirReto()) {
            var op = e["propio"]["op"];
            var menu = new WatchUi.Menu2({:title => "Contra ti"});
            for (var i = 0; i < op.size(); i++) {
                menu.addItem(new WatchUi.MenuItem(op[i][1], "Desde " + op[i][2][0], i, {}));
            }
            WatchUi.pushView(menu, new DueloRetoTipo(op), WatchUi.SLIDE_UP);
        } else if (p == :semanal && faltaRitmo()) {
            var menu = new WatchUi.Menu2({:title => "Tu ritmo"});
            for (var s = 210; s <= 510; s += 5) {
                menu.addItem(new WatchUi.MenuItem(RetoStats.fmtRitmo(s) + " /km", null, s, {}));
            }
            menu.setFocus(24);
            WatchUi.pushView(menu, new DueloRitmo(), WatchUi.SLIDE_UP);
        } else {
            move(1);
        }
    }

    function atras() {
        if (modo() == :elige && paso == 1) {
            paso = 0;
            animar();
            return true;
        }
        return false;
    }

    function hayPremio() {
        return e["premio"] != null && Duelo.pendientes()["premio"] == null;
    }

    function puedeElegirReto() {
        return e["propio"]["op"] != null && e["propio"]["abierto"] == true && Duelo.pendientes()["propio"] == null;
    }

    function faltaRitmo() {
        return "".equals(e["sem"]["ritmo"]) && Duelo.pendientes()["ritmo"] == null;
    }

    // ---------- Dibujo ----------

    function color(dc, c) {
        dc.setColor(c, Graphics.COLOR_TRANSPARENT);
    }

    // Escribe con la fuente más grande de la lista que quepa en maxW.
    function txt(dc, x, y, s, fuentes, c, maxW) {
        var f = fuentes[fuentes.size() - 1];
        for (var i = 0; i < fuentes.size(); i++) {
            if (dc.getTextWidthInPixels(s, fuentes[i]) <= maxW * w) {
                f = fuentes[i];
                break;
            }
        }
        color(dc, c);
        dc.drawText(x * w, y * h, f, s, CENTRO);
    }

    function mini(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, [Graphics.FONT_XTINY], c, maxW);
    }

    function normal(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY], c, maxW);
    }

    function grande(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY], c, maxW);
    }

    function poli(dc, c, pts) {
        color(dc, c);
        var l = new [pts.size()];
        for (var i = 0; i < pts.size(); i++) {
            l[i] = [(pts[i][0] * w).toNumber(), (pts[i][1] * h).toNumber()];
        }
        dc.fillPolygon(l);
    }

    function caja(dc, c, x, y, bw, bh, r) {
        color(dc, c);
        dc.fillRoundedRectangle((x * w).toNumber(), (y * h).toNumber(), (bw * w).toNumber() + 1, (bh * h).toNumber() + 1, (r * w).toNumber() + 1);
    }

    function mezcla(a, b, t) {
        var r = ((a >> 16) & 0xFF) + ((((b >> 16) & 0xFF) - ((a >> 16) & 0xFF)) * t).toNumber();
        var g = ((a >> 8) & 0xFF) + ((((b >> 8) & 0xFF) - ((a >> 8) & 0xFF)) * t).toNumber();
        var l = (a & 0xFF) + (((b & 0xFF) - (a & 0xFF)) * t).toNumber();
        return (r << 16) | (g << 8) | l;
    }

    function cielo(dc, a, b) {
        var n = 20;
        for (var i = 0; i < n; i++) {
            color(dc, mezcla(a, b, i.toFloat() / (n - 1)));
            var y0 = h * i / n;
            dc.fillRectangle(0, y0, w, h * (i + 1) / n - y0 + 1);
        }
    }

    function estrellas(dc) {
        for (var i = 0; i < 26; i++) {
            color(dc, (i + frame / 3) % 5 == 0 ? 0x4C6A78 : BLANCO);
            dc.fillCircle((i * 97 % 390) * w / 390, (i * 53 % 170) * h / 390, i % 4 == 0 ? 2 : 1);
        }
    }

    // Aurora: tres cintas opacas de tonos mezclados con el cielo.
    function aurora(dc, y, t) {
        var tonos = [0x0D5C48, 0x0E6468, 0x14466F, 0x1A8A66];
        for (var j = 0; j < 4; j++) {
            var pts = [];
            var alto = j == 3 ? 0.03 : 0.10;
            var base = y + (j == 3 ? 0.02 : j * 0.055);
            for (var i = 0; i <= 13; i++) {
                pts.add([i / 13.0, onda(base, i / 13.0, t, j)]);
            }
            for (var i = 13; i >= 0; i--) {
                pts.add([i / 13.0, onda(base, i / 13.0, t, j) + alto]);
            }
            poli(dc, tonos[j], pts);
        }
    }

    function onda(base, x, t, j) {
        return base + Math.sin(x * 6.7 + t * 0.5 + j * 1.3) * 0.045 + Math.sin(x * 15 - t * 0.3) * 0.012;
    }

    function heroe(dc, x, y, u, quien, t, md) {
        var d = quien == 0 ? e["yo"] : e["el"];
        Personaje.draw(dc, x * w, y * h, u * w, d["p"], quien == 0 ? YO : EL, t, md, d["c"] == true && md == 0);
    }

    function onUpdate(dc) {
        w = dc.getWidth();
        h = dc.getHeight();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        refrescar();
        dc.setColor(NEGRO, NEGRO);
        dc.clear();
        var t = frame / 10.0;
        var m = modo();
        if (m == :elige) {
            drawElegir(dc, t);
            return;
        }
        if (m == :espera) {
            drawEspera(dc, t);
            return;
        }
        var p = pags[pag];
        if (p == :montana) { drawMontana(dc, t); }
        else if (p == :reto) { drawReto(dc, t); }
        else if (p == :semanal) { drawSemanal(dc, t); }
        else if (p == :run) { drawRun(dc, t); }
        else if (p == :fondo) { drawFondo(dc, t); }
        else if (p == :propio) { drawPropio(dc, t); }
        else if (p == :gym) { drawGym(dc, t); }
        else if (p == :marcador) { drawMarcador(dc, t); }
        else if (p == :medallas) { drawMedallas(dc); }
        else if (p == :cordada) { drawCordada(dc, t); }
        else { drawCeremonia(dc, t); }
        puntos(dc);
    }

    // Indicador de página en el borde izquierdo.
    function puntos(dc) {
        var n = pags.size();
        for (var i = 0; i < n; i++) {
            var a = Math.PI + ((n - 1) / 2.0 - i) * 0.075;
            color(dc, i == pag ? BLANCO : 0x4C6A78);
            dc.fillCircle(w / 2 + Math.cos(a) * w * 0.475, h / 2 + Math.sin(a) * h * 0.475, i == pag ? 4 : 2);
        }
    }

    function drawElegir(dc, t) {
        cielo(dc, NEGRO, 0x0B5D63);
        estrellas(dc);
        aurora(dc, 0.17, t);
        color(dc, 0x0A2A38);
        dc.fillEllipse(w / 2, (h * 0.745).toNumber(), (w * 0.36).toNumber(), (h * 0.06).toNumber());
        color(dc, HIELO);
        dc.fillEllipse(w / 2, (h * 0.735).toNumber(), (w * 0.27).toNumber(), (h * 0.042).toNumber());
        normal(dc, 0.5, 0.11, paso == 1 ? "Pelo y piel" : "Tu personaje", BLANCO, 0.6);
        Personaje.draw(dc, w * 0.5, h * 0.735, w * 0.032, pers, YO, t, 0, false);
        poli(dc, BLANCO, [[0.5, 0.025], [0.53, 0.05], [0.47, 0.05]]);
        poli(dc, BLANCO, [[0.5, 0.975], [0.53, 0.95], [0.47, 0.95]]);
        grande(dc, 0.5, 0.835, Personaje.NOMBRES[pers[0]], BLANCO, 0.66);
        mini(dc, 0.5, 0.91, paso == 0 && Personaje.esPersona(pers[0]) ? "START: seguir" : "START: elegir", YO, 0.5);
    }

    function drawEspera(dc, t) {
        cielo(dc, NEGRO, 0x0A4A5A);
        estrellas(dc);
        aurora(dc, 0.18, t);
        var elegido = null;
        if (e != null && "espera".equals(e["e"])) {
            elegido = e["yo"]["p"];
        } else {
            elegido = Duelo.pendientes()["pers"];
        }
        if (elegido != null) {
            Personaje.draw(dc, w * 0.5, h * 0.60, w * 0.024, elegido, YO, t, 0, false);
        }
        var l1 = "Conectando...";
        var l2 = "Ten el móvil cerca";
        if (!Duelo.ocupado && Duelo.fallo != null) {
            l1 = Duelo.fallo;
            l2 = "START: reintentar";
        } else if (e != null && "espera".equals(e["e"])) {
            l1 = "Falta " + Config.RIVAL;
            l2 = "Empieza cuando elija";
        }
        grande(dc, 0.5, 0.70, l1, BLANCO, 0.8);
        mini(dc, 0.5, 0.79, l2, SUAVE, 0.76);
    }

    // Punto del camino a la fracción f (0 abajo, 1 en la cima).
    function enCamino(f) {
        var k = f * (CAMINO.size() - 1);
        var i = k.toNumber();
        if (i >= CAMINO.size() - 1) {
            return CAMINO[CAMINO.size() - 1];
        }
        var a = CAMINO[i];
        var b = CAMINO[i + 1];
        return [a[0] + (b[0] - a[0]) * (k - i), a[1] + (b[1] - a[1]) * (k - i)];
    }

    function altura(a) {
        var lo = e["pico"][2];
        var f = (a - lo).toFloat() / (e["pico"][1] - lo);
        return f < 0 ? 0.0 : (f > 1 ? 1.0 : f);
    }

    function drawMontana(dc, t) {
        cielo(dc, NEGRO, 0x14907F);
        estrellas(dc);
        aurora(dc, 0.17, t);
        poli(dc, 0x0C5A66, [[0, 0.64], [0.18, 0.42], [0.33, 0.58], [0.49, 0.38], [1, 0.67], [1, 1], [0, 1]]);
        poli(dc, 0x094652, [[1, 0.60], [0.85, 0.41], [0.69, 0.62], [0.62, 1], [1, 1]]);
        poli(dc, 0x0F4A6B, [[0.05, 1], [0.5, 0.215], [0.955, 1]]);
        poli(dc, 0x072D45, [[0.5, 0.215], [0.955, 1], [0.55, 1], [0.60, 0.64], [0.487, 0.46]]);
        poli(dc, BLANCO, [[0.5, 0.215], [0.623, 0.43], [0.57, 0.40], [0.533, 0.45], [0.49, 0.40], [0.446, 0.456], [0.418, 0.405], [0.38, 0.426]]);
        poli(dc, 0xA9D8EC, [[0.5, 0.215], [0.623, 0.43], [0.57, 0.40], [0.533, 0.45], [0.513, 0.36]]);
        color(dc, 0xD5F5FF);
        for (var i = 0; i <= 60; i++) {
            var q = enCamino(i / 60.0);
            dc.fillCircle(q[0] * w, q[1] * h, 2);
        }
        caja(dc, BLANCO, 0.497, 0.14, 0.005, 0.08, 0);
        poli(dc, YO, [[0.505, 0.14], [0.57 + Math.sin(t * 4) * 0.008, 0.16], [0.505, 0.183]]);
        mini(dc, 0.5, 0.09, e["pico"][0] + " " + e["pico"][1] + " m", BLANCO, 0.56);

        var ya = e["yo"]["a"];
        var ea = e["el"]["a"];
        var a = enCamino(altura(ya));
        var b = enCamino(altura(ea));
        // Si están pegados, cada uno a un lado del camino.
        var dx = (a[1] - b[1]).abs() < 0.12 && (a[0] - b[0]).abs() < 0.12 ? 0.07 : 0.0;
        if (ya >= ea) {
            heroe(dc, a[0] - dx, a[1], 0.0135, 0, t, 0);
            heroe(dc, b[0] + dx, b[1], 0.0135, 1, t + 1, 0);
        } else {
            heroe(dc, b[0] + dx, b[1], 0.0135, 1, t + 1, 0);
            heroe(dc, a[0] - dx, a[1], 0.0135, 0, t, 0);
        }
        caja(dc, NEGRO, 0.06, 0.49, 0.20, 0.13, 0.035);
        mini(dc, 0.16, 0.525, "Tú", YO, 0.2);
        mini(dc, 0.16, 0.585, ya + " m", BLANCO, 0.2);
        caja(dc, NEGRO, 0.74, 0.49, 0.20, 0.13, 0.035);
        mini(dc, 0.84, 0.525, Config.RIVAL, EL, 0.2);
        mini(dc, 0.84, 0.585, ea + " m", BLANCO, 0.2);
        caja(dc, hayPremio() ? YO : NEGRO, 0.22, 0.86, 0.56, 0.085, 0.04);
        var pie = Duelo.resumen();
        if (hayPremio()) {
            pie = "START: tu premio";
        } else if (e["dias"] > 1) {
            pie = Config.RIVAL + ": hace " + e["dias"] + " días";
        }
        mini(dc, 0.5, 0.902, pie, hayPremio() ? NEGRO : BLANCO, 0.54);
    }

    function drawReto(dc, t) {
        var r = e["reto"];
        cielo(dc, 0x0B6B74, NEGRO);
        mini(dc, 0.5, 0.10, "Reto del día", 0xC9F5EA, 0.5);
        grande(dc, 0.5, 0.185, r["t"], BLANCO, 0.74);
        mini(dc, 0.5, 0.265, r["d"], SUAVE, 0.86);
        heroe(dc, 0.25, 0.60, 0.022, 0, t, 0);
        heroe(dc, 0.75, 0.60, 0.022, 1, t + 1, 0);
        for (var i = 0; i < 2; i++) {
            var x = i == 0 ? 0.10 : 0.52;
            var g = r["g"] == i;
            caja(dc, 0x1C4656, x, 0.635, 0.38, 0.045, 0.02);
            var bw = 0.38 * r["pc"][i] / 100.0;
            if (bw > 0.045) {
                caja(dc, i == 0 ? YO : EL, i == 0 ? x + 0.38 - bw : x, 0.635, bw, 0.045, 0.02);
            }
            grande(dc, i == 0 ? 0.29 : 0.71, 0.74, r["v"][i] + (g ? " *" : ""), g ? (i == 0 ? YO : EL) : BLANCO, 0.36);
        }
        var pie = "Premio: 30 m";
        if (hayPremio()) {
            pie = "START: premio de ayer";
        } else if (r["falta"] == true) {
            pie = "Te falta el entreno";
        } else if (!"%".equals(r["u"])) {
            pie = r["u"] + " · premio 30 m";
        }
        mini(dc, 0.5, 0.85, pie, hayPremio() ? YO : BLANCO, 0.62);
    }

    function drawSemanal(dc, t) {
        var r = e["sem"];
        cielo(dc, 0x0A62B8, NEGRO);
        mini(dc, 0.5, 0.10, "Reto de la semana", 0xC9E4FF, 0.56);
        grande(dc, 0.5, 0.185, r["t"], BLANCO, 0.74);
        mini(dc, 0.5, 0.265, r["d"], SUAVE, 0.86);
        heroe(dc, 0.28, 0.62, 0.023, 0, t, 0);
        heroe(dc, 0.72, 0.62, 0.023, 1, t + 1, 0);
        for (var i = 0; i < 2; i++) {
            grande(dc, i == 0 ? 0.28 : 0.72, 0.70, r["v"][i], r["g"] == i ? (i == 0 ? YO : EL) : BLANCO, 0.38);
        }
        var pie = r["dias"] == 0 ? "Último día" : "Quedan " + r["dias"] + " días";
        var destaca = false;
        if (r["ritmo"] != null) {
            if (faltaRitmo()) {
                pie = "START: di tu ritmo";
                destaca = true;
            } else if (r["ritmo"].length() > 0) {
                pie = "Tu objetivo: " + r["ritmo"];
            } else {
                pie = "Ritmo guardado";
            }
        }
        normal(dc, 0.5, 0.80, pie, destaca ? YO : BLANCO, 0.68);
        mini(dc, 0.5, 0.88, "Premio: 60 m", SUAVE, 0.5);
    }

    // Etiqueta redondeada para quien va ganando.
    function pastilla(dc, x, y, s, gana, c) {
        if (gana) {
            var tw = dc.getTextWidthInPixels(s, Graphics.FONT_XTINY).toFloat() / w + 0.05;
            caja(dc, c, x - tw / 2, y - 0.036, tw, 0.072, 0.036);
        }
        mini(dc, x, y, s, gana ? NEGRO : BLANCO, 0.4);
    }

    function drawRun(dc, t) {
        var r = e["run"];
        cielo(dc, NEGRO, 0x0A5560);
        estrellas(dc);
        aurora(dc, 0.13, t);
        caja(dc, 0x0C4D5C, 0, 0.40, 1, 0.6, 0);
        caja(dc, HIELO, 0, 0.40, 1, 0.115, 0);
        for (var i = 0; i < 7; i++) {
            var x = i * 0.18 - (t * 0.25 - (t * 0.25 / 0.18).toNumber() * 0.18);
            caja(dc, 0x8CCBE0, x, 0.45, 0.09, 0.012, 0);
        }
        grande(dc, 0.5, 0.10, "Run", BLANCO, 0.4);
        var j = Math.sin(t * 7).abs() * 0.013;
        heroe(dc, 0.34, 0.485 - j, 0.0185, 0, t * 2, 0);
        heroe(dc, 0.66, 0.472 + j, 0.0185, 1, t * 2 + 1, 0);
        mini(dc, 0.5, 0.57, "Ritmo", 0xC9F5EA, 0.2);
        mini(dc, 0.5, 0.755, "Km", 0xC9F5EA, 0.2);
        for (var i = 0; i < 2; i++) {
            var x = i == 0 ? 0.27 : 0.73;
            var c = i == 0 ? YO : 0x8CC8FF;
            grande(dc, x, 0.575, r["r"][i], c, 0.26);
            pastilla(dc, x, 0.66, r["rp"][i], r["rg"] == i, i == 0 ? YO : EL);
            grande(dc, x + (i == 0 ? 0.03 : -0.03), 0.755, r["k"][i], c, 0.26);
            pastilla(dc, x + (i == 0 ? 0.05 : -0.05), 0.84, r["kp"][i], r["kg"] == i, i == 0 ? YO : EL);
        }
        mini(dc, 0.5, 0.925, "Sobre tu media", SUAVE, 0.4);
    }

    function drawFondo(dc, t) {
        var r = e["fondo"];
        cielo(dc, NEGRO, 0x0A5560);
        estrellas(dc);
        aurora(dc, 0.10, t);
        normal(dc, 0.5, 0.11, "Tirada larga", BLANCO, 0.6);
        mini(dc, 0.5, 0.19, "Esta semana", 0xC9F5EA, 0.6);
        caja(dc, 0x072D45, 0, 0.29, 1, 0.47, 0);
        for (var k = 0; k <= 4; k++) {
            var gx = 0.17 + k * 0.17;
            caja(dc, 0x2E4F63, gx, 0.29, 0.004, 0.47, 0);
            mini(dc, gx, 0.80, (k * 5) + (k == 4 ? " %" : ""), SUAVE, 0.2);
        }
        for (var i = 0; i < 2; i++) {
            var y = i == 0 ? 0.50 : 0.72;
            var pc = r["pc"][i] / 100.0;
            var x = 0.17 + pc * 0.68;
            caja(dc, i == 0 ? YO : EL, 0.17, y, pc * 0.68 + 0.02, 0.026, 0.013);
            var s = r["k"][i] + "  " + r["p"][i];
            if (x > 0.52) {
                mini(dc, 0.17 + (x - 0.06 - 0.17) / 2, y - 0.055, s, BLANCO, 0.5);
            } else {
                mini(dc, x + 0.28, y - 0.055, s, BLANCO, 0.5);
            }
            heroe(dc, x, y - Math.sin(t * 7 + i).abs() * 0.01, 0.0125, i, t * 2 + i, 0);
        }
        var pie = r["g"] == -1 ? "Vais empatados" : (r["g"] == 0 ? "Vas ganando" : "Gana " + Config.RIVAL);
        normal(dc, 0.5, 0.885, pie, r["g"] == 0 ? YO : BLANCO, 0.56);
    }

    function drawPropio(dc, t) {
        var r = e["propio"];
        cielo(dc, NEGRO, 0x0B5D63);
        estrellas(dc);
        aurora(dc, 0.12, t);
        poli(dc, 0x062330, [[0, 0.44], [1, 0.41], [1, 1], [0, 1]]);
        grande(dc, 0.5, 0.11, "Contra ti", BLANCO, 0.56);
        heroe(dc, 0.36, 0.55 - Math.sin(t * 7 + 1).abs() * 0.01, 0.021, 0, t * 2 + 1, 2);
        heroe(dc, 0.64, 0.55 - Math.sin(t * 7).abs() * 0.012, 0.021, 0, t * 2, 0);
        if (r["t"] != null) {
            normal(dc, 0.5, 0.64, r["t"], BLANCO, 0.82);
            caja(dc, 0x1C4656, 0.17, 0.70, 0.66, 0.055, 0.027);
            var bw = 0.66 * r["pc"] / 100.0;
            if (bw > 0.06) {
                caja(dc, YO, 0.17, 0.70, bw, 0.055, 0.027);
            }
            normal(dc, 0.5, 0.81, r["ok"] == true ? "¡Conseguido!" : "Llevas " + r["h"], r["ok"] == true ? YO : BLANCO, 0.66);
            mini(dc, 0.5, 0.89, ["Suave", "Normal", "Valiente"][r["n"]] + ": +" + r["m"] + " m", SUAVE, 0.5);
        } else if (puedeElegirReto()) {
            normal(dc, 0.5, 0.66, "Elige tu reto", BLANCO, 0.8);
            mini(dc, 0.5, 0.74, "Hasta 70 m esta semana", SUAVE, 0.76);
            normal(dc, 0.5, 0.83, "START: elegir", YO, 0.6);
        } else {
            var pend = Duelo.pendientes()["propio"] != null;
            normal(dc, 0.5, 0.67, pend ? "Reto guardado" : "Sin reto esta semana", BLANCO, 0.82);
            mini(dc, 0.5, 0.76, pend ? "Se envía con el móvil cerca" : "El lunes puedes elegir otro", SUAVE, 0.78);
        }
    }

    function drawGym(dc, t) {
        var r = e["gym"];
        cielo(dc, 0x083A4C, NEGRO);
        grande(dc, 0.5, 0.10, "Gym", BLANCO, 0.4);
        for (var i = 0; i < 2; i++) {
            var x = i == 0 ? 0.29 : 0.71;
            var c = i == 0 ? YO : EL;
            var y = 0.265 + Math.sin(t * 2) * (i == 0 ? -0.012 : 0.012);
            caja(dc, 0xD5E7EF, x - 0.15, y, 0.30, 0.014, 0);
            for (var s = -1; s <= 1; s += 2) {
                caja(dc, c, x + s * 0.13 - 0.014, y - 0.05, 0.028, 0.115, 0.01);
                caja(dc, BLANCO, x + s * 0.162 - 0.011, y - 0.03, 0.022, 0.075, 0.008);
            }
            heroe(dc, x, 0.52, 0.0175, i, 0, 0);
            grande(dc, x, 0.60, r["t"][i], r["g"] == i ? c : BLANCO, 0.36);
            var ses = r["s"][i] == 1 ? "1 sesión" : r["s"][i] + " sesiones";
            pastilla(dc, x, 0.695, ses, r["g"] == i, c);
            mini(dc, x + (i == 0 ? 0.04 : -0.04), 0.84, r["r"][i] + " sem", i == 0 ? YO : 0x8CC8FF, 0.3);
        }
        mini(dc, 0.5, 0.775, "Racha", SUAVE, 0.3);
        mini(dc, 0.5, 0.915, "Esta semana", SUAVE, 0.4);
    }

    function drawMarcador(dc, t) {
        cielo(dc, NEGRO, HONDO);
        var m = e["marc"][periodo];
        for (var i = 0; i < 3; i++) {
            var x = 0.29 + i * 0.21;
            if (i == periodo) {
                caja(dc, BLANCO, x - 0.105, 0.085, 0.21, 0.075, 0.037);
            }
            mini(dc, x, 0.122, e["marc"][i][0], i == periodo ? NEGRO : SUAVE, 0.21);
        }
        heroe(dc, 0.18, 0.43, 0.0125, 0, t, 0);
        heroe(dc, 0.82, 0.43, 0.0125, 1, t + 1, 0);
        color(dc, BLANCO);
        dc.drawText(w / 2, h * 0.29, Graphics.FONT_NUMBER_MILD, m[1][0] + " - " + m[1][1], CENTRO);
        var filas = m[2];
        for (var i = 0; i < filas.size(); i++) {
            var f = filas[i];
            var y = 0.50 + i * 0.088;
            var medio = [0.33, 0.33, 0.32, 0.29, 0.235][i];
            mini(dc, 0.5, y, f[0], BLANCO, 0.2);
            for (var k = 0; k < 2; k++) {
                var gana = f[3] == k || f[3] == -1;
                var bw = medio * (0.5 + 0.5 * f[4 + k] / 100.0);
                var bx = k == 0 ? 0.405 - bw : 0.595;
                caja(dc, k == 0 ? (gana ? YO : 0x13614C) : (gana ? EL : 0x1C4A70), bx, y - 0.036, bw, 0.072, 0.036);
                color(dc, gana ? NEGRO : BLANCO);
                dc.drawText((k == 0 ? 0.385 : 0.615) * w, y * h, Graphics.FONT_XTINY, f[1 + k],
                    (k == 0 ? Graphics.TEXT_JUSTIFY_RIGHT : Graphics.TEXT_JUSTIFY_LEFT) | Graphics.TEXT_JUSTIFY_VCENTER);
            }
        }
        mini(dc, 0.5, 0.945, "START: cambiar", SUAVE, 0.36);
    }

    function drawMedallas(dc) {
        cielo(dc, 0x07394B, NEGRO);
        normal(dc, 0.5, 0.095, "Medallas", BLANCO, 0.5);
        mini(dc, 0.25, 0.19, "Tú", YO, 0.3);
        mini(dc, 0.75, 0.19, Config.RIVAL, EL, 0.3);
        var tipos = [["Mes", 0xFFC83D, 0xFFE08A], ["Semana", 0xB9C7D2, 0xEEF5FA], ["Día", 0xC67D48, 0xEEAE7C]];
        for (var i = 0; i < 3; i++) {
            var y = 0.33 + i * 0.225;
            poli(dc, YO, [[0.46, y - 0.09], [0.495, y - 0.09], [0.52, y], [0.485, y]]);
            poli(dc, EL, [[0.54, y - 0.09], [0.505, y - 0.09], [0.48, y], [0.515, y]]);
            color(dc, NEGRO);
            dc.fillCircle(w / 2, y * h, (w * 0.06).toNumber());
            color(dc, tipos[i][1]);
            dc.fillCircle(w / 2, y * h, (w * 0.054).toNumber());
            color(dc, tipos[i][2]);
            dc.fillCircle(w / 2, y * h, (w * 0.038).toNumber());
            mini(dc, 0.5, y + 0.092, tipos[i][0], SUAVE, 0.3);
            color(dc, YO);
            dc.drawText(w * 0.25, y * h, Graphics.FONT_NUMBER_MILD, e["yo"]["m"][i], CENTRO);
            color(dc, EL);
            dc.drawText(w * 0.75, y * h, Graphics.FONT_NUMBER_MILD, e["el"]["m"][i], CENTRO);
        }
    }

    function drawCordada(dc, t) {
        var r = e["cord"];
        cielo(dc, NEGRO, 0x17A08C);
        estrellas(dc);
        aurora(dc, 0.23, t);
        poli(dc, HIELO, [[0, 0.68], [1, 0.62], [1, 1], [0, 1]]);
        grande(dc, 0.5, 0.13, "¡Cordada!", BLANCO, 0.7);
        mini(dc, 0.5, 0.225, r["t"], BLANCO, 0.7);
        color(dc, BLANCO);
        for (var i = 0; i <= 20; i++) {
            var f = i / 20.0;
            var y = 0.575 + f * (1 - f) * (0.24 + Math.sin(t * 3) * 0.04);
            dc.fillCircle((0.36 + f * 0.28) * w, y * h, 3);
        }
        heroe(dc, 0.30, 0.675, 0.0235, 0, t, 0);
        heroe(dc, 0.70, 0.665, 0.0235, 1, t + 0.6, 0);
        normal(dc, 0.5, 0.765, "+40 m para los dos", NEGRO, 0.8);
        if (r["p"] != null) {
            mini(dc, 0.5, 0.835, "Mejora de ritmo", 0x0B4A63, 0.6);
            mini(dc, 0.37, 0.90, r["p"][0], 0x007A52, 0.24);
            mini(dc, 0.63, 0.90, r["p"][1], 0x0A62B8, 0.24);
        }
    }

    function drawCeremonia(dc, t) {
        var r = e["cer"];
        cielo(dc, 0x0A62B8, NEGRO);
        for (var i = 0; i < 12; i++) {
            var a = i * Math.PI / 6 + t * 0.15;
            poli(dc, 0x1A5C96, [[0.5, 0.49], [0.5 + Math.cos(a) * 0.8, 0.49 + Math.sin(a) * 0.8], [0.5 + Math.cos(a + 0.22) * 0.8, 0.49 + Math.sin(a + 0.22) * 0.8]]);
        }
        var g = r["g"];
        // El ganador, en el escalón alto de la derecha. En empate, los dos arriba.
        var alto = g == 0 ? 0 : 1;
        var y2 = g == -1 ? 0.61 : 0.71;
        caja(dc, BLANCO, 0.505, 0.61, 0.245, 0.4, 0.02);
        caja(dc, g == -1 ? BLANCO : 0x7FB6CC, 0.25, y2, 0.25, 0.4, 0.02);
        grande(dc, 0.627, 0.68, "1", NEGRO, 0.2);
        grande(dc, 0.375, y2 + 0.065, g == -1 ? "1" : "2", NEGRO, 0.2);
        var tonos = [YO, BLANCO, EL, 0x19C8C8];
        for (var i = 0; i < 26; i++) {
            color(dc, tonos[i % 4]);
            dc.fillRectangle((i * 47 % 390) * w / 390, ((i * 61 + frame * (6 + i % 4 * 2)) % 430 - 20) * h / 390, 5, 9);
        }
        heroe(dc, 0.375, y2, 0.018, 1 - alto, t, g == -1 ? 0 : 1);
        heroe(dc, 0.627, 0.61, 0.0225, alto, t, 0);
        var titulo = g == -1 ? "¡Semana empatada!" : (g == 0 ? "¡Semana para ti!" : "¡Semana para " + Config.RIVAL + "!");
        normal(dc, 0.5, 0.15, titulo, BLANCO, 0.76);
        mini(dc, 0.5, 0.225, r["v"][0] + " - " + r["v"][1], BLANCO, 0.4);
        caja(dc, NEGRO, 0.18, 0.82, 0.64, 0.095, 0.047);
        mini(dc, 0.5, 0.867, g == -1 ? "Hoy nadie paga" : (g == 0 ? "Te deben la apuesta" : "Pagas la apuesta"), BLANCO, 0.6);
    }
}

class DueloDelegate extends WatchUi.BehaviorDelegate {
    var view;

    function initialize(aView) {
        BehaviorDelegate.initialize();
        view = aView;
    }

    function onNextPage() {
        view.move(1);
        return true;
    }

    function onPreviousPage() {
        view.move(-1);
        return true;
    }

    function onSelect() {
        view.accion();
        return true;
    }

    function onBack() {
        return view.atras();
    }
}

class DueloConfirmar extends WatchUi.ConfirmationDelegate {
    var view;

    function initialize(aView) {
        ConfirmationDelegate.initialize();
        view = aView;
    }

    function onResponse(resp) {
        if (resp == WatchUi.CONFIRM_YES) {
            Duelo.elegir("pers", [view.pers[0], view.pers[1]]);
        }
        view.paso = 0;
        return true;
    }
}

class DueloPremio extends WatchUi.Menu2InputDelegate {
    var dia;

    function initialize(aDia) {
        Menu2InputDelegate.initialize();
        dia = aDia;
    }

    function onSelect(item) {
        Duelo.elegir("premio", [dia, item.getId()]);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

class DueloRetoTipo extends WatchUi.Menu2InputDelegate {
    var op;

    function initialize(aOp) {
        Menu2InputDelegate.initialize();
        op = aOp;
    }

    function onSelect(item) {
        var o = op[item.getId()];
        var menu = new WatchUi.Menu2({:title => o[1]});
        var niveles = ["Suave", "Normal", "Valiente"];
        var metros = [20, 40, 70];
        for (var i = 0; i < 3; i++) {
            menu.addItem(new WatchUi.MenuItem(niveles[i] + " · +" + metros[i] + " m", o[2][i], i, {}));
        }
        // Sustituye al primer menú: al elegir se vuelve directamente al Duelo.
        WatchUi.switchToView(menu, new DueloRetoNivel(o[0]), WatchUi.SLIDE_LEFT);
    }
}

class DueloRetoNivel extends WatchUi.Menu2InputDelegate {
    var tipo;

    function initialize(aTipo) {
        Menu2InputDelegate.initialize();
        tipo = aTipo;
    }

    function onSelect(item) {
        Duelo.elegir("propio", [tipo, item.getId()]);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// El ritmo anunciado vale para las carreras que empiecen a partir de ahora.
class DueloRitmo extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        Duelo.elegir("ritmo", [item.getId(), Time.now().value()]);
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}
