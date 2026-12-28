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
    var fuentes;             // letras ya creadas, por tamaño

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
        fuentes = {};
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

    // Letra condensada del tamaño pedido (en píxeles), o la más pequeña del sistema.
    function fuente(px) {
        var f = fuentes[px];
        if (f == null) {
            if (Graphics has :getVectorFont) {
                f = Graphics.getVectorFont({:face => ["RobotoCondensedRegular", "RobotoRegular"], :size => px});
            }
            if (f == null) {
                f = Graphics.FONT_XTINY;
            }
            fuentes[px] = f;
        }
        return f;
    }

    // Texto centrado. tam es la altura como fracción de pantalla; se reduce si no cabe en maxW.
    function txt(dc, x, y, s, tam, c, maxW) {
        var px = (tam * w).toNumber();
        var f = fuente(px);
        var tw = dc.getTextWidthInPixels(s, f);
        if (tw > maxW * w) {
            f = fuente((px * maxW * w / tw).toNumber());
        }
        color(dc, c);
        dc.drawText(x * w, y * h, f, s, CENTRO);
    }

    function mini(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, 0.062, c, maxW);
    }

    function normal(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, 0.078, c, maxW);
    }

    function grande(dc, x, y, s, c, maxW) {
        txt(dc, x, y, s, 0.105, c, maxW);
    }

    // Flecha de mejora (verde agua) o de bajada (gris), al lado de un número.
    function flecha(dc, x, y, s) {
        if (s.equals("—")) {
            return;
        }
        if (s.find("-") == 0) {
            poli(dc, 0x5F7F8C, [[x - 0.018, y - 0.013], [x + 0.018, y - 0.013], [x, y + 0.016]]);
        } else {
            poli(dc, BLANCO, [[x - 0.018, y + 0.013], [x + 0.018, y + 0.013], [x, y - 0.016]]);
        }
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
        else if (p == :medallas) { drawMedallas(dc, t); }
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
        Personaje.draw(dc, w * 0.5, h * 0.735, w * 0.032, pers, YO, t, 0, false);
        poli(dc, BLANCO, [[0.5, 0.025], [0.53, 0.05], [0.47, 0.05]]);
        poli(dc, BLANCO, [[0.5, 0.975], [0.53, 0.95], [0.47, 0.95]]);
        normal(dc, 0.5, 0.85, paso == 1 ? "Pelo y piel" : Personaje.NOMBRES[pers[0]], BLANCO, 0.6);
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
        normal(dc, 0.5, 0.71, l1, BLANCO, 0.8);
        mini(dc, 0.5, 0.79, l2, SUAVE, 0.7);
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
        mini(dc, 0.5, 0.09, e["pico"][0], BLANCO, 0.5);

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
        mini(dc, 0.15, 0.56, ya.toString(), YO, 0.2);
        mini(dc, 0.85, 0.56, ea.toString(), 0x8CC8FF, 0.2);
        if (hayPremio()) {
            accionPie(dc, 0.91, "Tu premio");
        } else if (e["dias"] > 2) {
            mini(dc, 0.5, 0.93, "Sin datos hace " + e["dias"] + " días", BLANCO, 0.44);
        }
    }

    // Botón que se abre con START. Solo sale cuando hay algo que elegir.
    function accionPie(dc, y, s) {
        caja(dc, YO, 0.31, y - 0.045, 0.38, 0.09, 0.045);
        mini(dc, 0.5, y, s, NEGRO, 0.34);
    }

    function drawReto(dc, t) {
        var r = e["reto"];
        cielo(dc, 0x0B6B74, NEGRO);
        mini(dc, 0.5, 0.11, "Hoy", 0xC9F5EA, 0.3);
        normal(dc, 0.5, 0.19, r["d"], BLANCO, 0.72);
        heroe(dc, 0.28, 0.63, 0.024, 0, t, 0);
        heroe(dc, 0.72, 0.63, 0.024, 1, t + 1, 0);
        for (var i = 0; i < 2; i++) {
            var x = i == 0 ? 0.13 : 0.53;
            var bw = 0.34 * r["pc"][i] / 100.0;
            caja(dc, 0x1C4656, x, 0.675, 0.34, 0.03, 0.015);
            if (bw > 0.03) {
                caja(dc, i == 0 ? YO : EL, i == 0 ? x + 0.34 - bw : x, 0.675, bw, 0.03, 0.015);
            }
            normal(dc, i == 0 ? 0.30 : 0.70, 0.765, r["v"][i], r["g"] == i ? (i == 0 ? YO : EL) : SUAVE, 0.32);
        }
        if (hayPremio()) {
            accionPie(dc, 0.88, "Tu premio");
        } else if (r["falta"] == true) {
            mini(dc, 0.5, 0.88, "Te falta el entreno", SUAVE, 0.5);
        }
    }

    function drawSemanal(dc, t) {
        var r = e["sem"];
        cielo(dc, 0x0A62B8, NEGRO);
        mini(dc, 0.5, 0.11, "Esta semana", 0xC9E4FF, 0.4);
        normal(dc, 0.5, 0.19, r["d"], BLANCO, 0.72);
        heroe(dc, 0.28, 0.65, 0.025, 0, t, 0);
        heroe(dc, 0.72, 0.65, 0.025, 1, t + 1, 0);
        for (var i = 0; i < 2; i++) {
            normal(dc, i == 0 ? 0.29 : 0.71, 0.745, r["v"][i], r["g"] == i ? (i == 0 ? YO : EL) : SUAVE, 0.36);
        }
        if (faltaRitmo()) {
            accionPie(dc, 0.88, "Di tu ritmo");
        } else if (r["ritmo"] != null && r["ritmo"].length() > 0) {
            mini(dc, 0.5, 0.87, "Objetivo " + r["ritmo"], SUAVE, 0.5);
        }
    }

    // Número con pastilla de color para quien va ganando.
    function pastilla(dc, x, y, s, gana, c) {
        if (gana) {
            caja(dc, c, x - 0.12, y - 0.05, 0.24, 0.10, 0.05);
        }
        normal(dc, x, y, s, gana ? NEGRO : BLANCO, 0.2);
    }

    function drawRun(dc, t) {
        var r = e["run"];
        cielo(dc, NEGRO, 0x0A5560);
        estrellas(dc);
        aurora(dc, 0.10, t);
        caja(dc, 0x072D45, 0, 0.50, 1, 0.5, 0);
        caja(dc, HIELO, 0, 0.50, 1, 0.12, 0);
        for (var i = 0; i < 7; i++) {
            var x = i * 0.18 - (t * 0.25 - (t * 0.25 / 0.18).toNumber() * 0.18);
            caja(dc, 0x8CCBE0, x, 0.555, 0.09, 0.012, 0);
        }
        var j = Math.sin(t * 7).abs() * 0.013;
        heroe(dc, 0.33, 0.59 - j, 0.025, 0, t * 2, 0);
        heroe(dc, 0.67, 0.575 + j, 0.025, 1, t * 2 + 1, 0);
        mini(dc, 0.5, 0.70, "Ritmo", SUAVE, 0.16);
        mini(dc, 0.5, 0.82, "Km", SUAVE, 0.16);
        for (var i = 0; i < 2; i++) {
            var c = i == 0 ? YO : EL;
            var lado = i == 0 ? -1 : 1;
            pastilla(dc, 0.5 + lado * 0.21, 0.70, r["r"][i], r["rg"] == i, c);
            flecha(dc, 0.5 + lado * 0.365, 0.70, r["rp"][i]);
            pastilla(dc, 0.5 + lado * 0.21, 0.82, r["k"][i], r["kg"] == i, c);
            flecha(dc, 0.5 + lado * 0.365, 0.82, r["kp"][i]);
        }
    }

    function drawFondo(dc, t) {
        var r = e["fondo"];
        cielo(dc, NEGRO, 0x0A5560);
        estrellas(dc);
        aurora(dc, 0.17, t);
        mini(dc, 0.5, 0.11, "Tirada larga", BLANCO, 0.5);
        caja(dc, 0x072D45, 0, 0.36, 1, 0.64, 0);
        for (var i = 0; i < 2; i++) {
            var y = i == 0 ? 0.57 : 0.82;
            var pc = r["pc"][i] / 100.0;
            var x = 0.24 + pc * 0.44;
            caja(dc, 0x1C4656, 0.20, y, 0.60, 0.022, 0.011);
            caja(dc, i == 0 ? YO : EL, 0.20, y, x - 0.20, 0.022, 0.011);
            heroe(dc, x, y - Math.sin(t * 7 + i).abs() * 0.01, 0.015, i, t * 2 + i, 0);
            normal(dc, x > 0.5 ? x - 0.22 : x + 0.24, y - 0.07, r["p"][i], r["g"] == i ? BLANCO : SUAVE, 0.3);
        }
    }

    function drawPropio(dc, t) {
        var r = e["propio"];
        cielo(dc, NEGRO, 0x0B5D63);
        estrellas(dc);
        aurora(dc, 0.12, t);
        poli(dc, 0x062330, [[0, 0.44], [1, 0.41], [1, 1], [0, 1]]);
        mini(dc, 0.5, 0.11, "Contra ti", BLANCO, 0.5);
        heroe(dc, 0.34, 0.59 - Math.sin(t * 7 + 1).abs() * 0.01, 0.025, 0, t * 2 + 1, 2);
        heroe(dc, 0.66, 0.59 - Math.sin(t * 7).abs() * 0.012, 0.025, 0, t * 2, 0);
        if (r["t"] != null) {
            normal(dc, 0.5, 0.68, r["t"], BLANCO, 0.76);
            caja(dc, 0x1C4656, 0.20, 0.75, 0.60, 0.04, 0.02);
            var bw = 0.60 * r["pc"] / 100.0;
            if (bw > 0.04) {
                caja(dc, YO, 0.20, 0.75, bw, 0.04, 0.02);
            }
            mini(dc, 0.5, 0.86, r["ok"] == true ? "¡Conseguido!" : r["h"], r["ok"] == true ? YO : SUAVE, 0.5);
        } else if (puedeElegirReto()) {
            accionPie(dc, 0.74, "Elige tu reto");
        } else {
            mini(dc, 0.5, 0.74, Duelo.pendientes()["propio"] != null ? "Reto guardado" : "Vuelve el lunes", SUAVE, 0.6);
        }
    }

    function drawGym(dc, t) {
        var r = e["gym"];
        cielo(dc, 0x083A4C, NEGRO);
        mini(dc, 0.5, 0.11, "Gym", BLANCO, 0.3);
        for (var i = 0; i < 2; i++) {
            var x = i == 0 ? 0.29 : 0.71;
            var c = i == 0 ? YO : EL;
            var sube = Math.sin(t * 2) * (i == 0 ? -0.008 : 0.008);
            var y = 0.30 + sube;
            heroe(dc, x, 0.63 + sube, 0.0245, i, 0, 3);
            caja(dc, 0xD5E7EF, x - 0.17, y, 0.34, 0.014, 0);
            for (var s = -1; s <= 1; s += 2) {
                caja(dc, c, x + s * 0.15 - 0.014, y - 0.055, 0.028, 0.125, 0.01);
                caja(dc, BLANCO, x + s * 0.182 - 0.011, y - 0.035, 0.022, 0.085, 0.008);
            }
            pastilla(dc, x, 0.735, r["t"][i], r["g"] == i, c);
        }
        if (r["r"][0] > 1 || r["r"][1] > 1) {
            mini(dc, 0.5, 0.86, "Racha " + r["r"][0] + " - " + r["r"][1], SUAVE, 0.4);
        }
    }

    function drawMarcador(dc, t) {
        cielo(dc, NEGRO, HONDO);
        var m = e["marc"][periodo];
        mini(dc, 0.5, 0.10, m[0], BLANCO, 0.3);
        for (var i = 0; i < 3; i++) {
            color(dc, i == periodo ? BLANCO : 0x4C6A78);
            dc.fillCircle(w * (0.46 + i * 0.04), h * 0.15, 3);
        }
        heroe(dc, 0.23, 0.42, 0.0165, 0, t, 0);
        heroe(dc, 0.77, 0.42, 0.0165, 1, t + 1, 0);
        txt(dc, 0.5, 0.31, m[1][0] + " - " + m[1][1], 0.19, BLANCO, 0.36);
        var filas = m[2];
        for (var i = 0; i < filas.size(); i++) {
            var f = filas[i];
            var y = 0.505 + i * 0.083;
            mini(dc, 0.5, y, f[0], SUAVE, 0.16);
            mini(dc, 0.30, y, f[1], f[3] == 0 ? YO : 0x7E9AA6, 0.24);
            mini(dc, 0.70, y, f[2], f[3] == 1 ? EL : 0x7E9AA6, 0.24);
        }
    }

    function drawMedallas(dc, t) {
        cielo(dc, 0x07394B, NEGRO);
        heroe(dc, 0.27, 0.36, 0.0165, 0, t, 0);
        heroe(dc, 0.73, 0.36, 0.0165, 1, t + 1, 0);
        var tonos = [[0xFFC83D, 0xFFE08A], [0xB9C7D2, 0xEEF5FA], [0xC67D48, 0xEEAE7C]];
        for (var i = 0; i < 3; i++) {
            var y = 0.47 + i * 0.17;
            poli(dc, YO, [[0.46, y - 0.08], [0.495, y - 0.08], [0.52, y], [0.485, y]]);
            poli(dc, EL, [[0.54, y - 0.08], [0.505, y - 0.08], [0.48, y], [0.515, y]]);
            color(dc, NEGRO);
            dc.fillCircle(w / 2, y * h, (w * 0.055).toNumber());
            color(dc, tonos[i][0]);
            dc.fillCircle(w / 2, y * h, (w * 0.05).toNumber());
            color(dc, tonos[i][1]);
            dc.fillCircle(w / 2, y * h, (w * 0.034).toNumber());
            txt(dc, 0.28, y, e["yo"]["m"][i].toString(), 0.12, YO, 0.2);
            txt(dc, 0.72, y, e["el"]["m"][i].toString(), 0.12, EL, 0.2);
        }
    }

    function drawCordada(dc, t) {
        cielo(dc, NEGRO, 0x17A08C);
        estrellas(dc);
        aurora(dc, 0.23, t);
        poli(dc, HIELO, [[0, 0.68], [1, 0.62], [1, 1], [0, 1]]);
        normal(dc, 0.5, 0.13, "¡Cordada!", BLANCO, 0.6);
        color(dc, BLANCO);
        for (var i = 0; i <= 20; i++) {
            var f = i / 20.0;
            var y = 0.575 + f * (1 - f) * (0.24 + Math.sin(t * 3) * 0.04);
            dc.fillCircle((0.36 + f * 0.28) * w, y * h, 3);
        }
        heroe(dc, 0.30, 0.675, 0.0235, 0, t, 0);
        heroe(dc, 0.70, 0.665, 0.0235, 1, t + 0.6, 0);
        normal(dc, 0.5, 0.80, "+40 m", 0x0B4A63, 0.4);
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
        var titulo = g == -1 ? "¡Empate!" : (g == 0 ? "¡Ganas tú!" : "¡Gana " + Config.RIVAL + "!");
        normal(dc, 0.5, 0.15, titulo, BLANCO, 0.6);
        mini(dc, 0.5, 0.225, g == -1 ? "Hoy nadie paga" : (g == 0 ? "Te deben la apuesta" : "Pagas la apuesta"), 0xC9E4FF, 0.6);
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
