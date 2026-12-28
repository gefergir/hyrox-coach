using Toybox.Graphics;
using Toybox.Math;

// Personajes del Duelo, dibujados con formas simples. Independientes de la mascota.
module Personaje {
    const NOMBRES = ["Escaladora", "Atleta", "Astronauta", "Ninja", "Robot", "Zorro ártico", "Pingüino", "Yeti"];
    // [piel, pelo]
    const ASPECTOS = [[0xF3C39B, 0x3A2418], [0xC98A5C, 0x15100E], [0xF7D3B5, 0xD9A441], [0x7D4E33, 0x0D0A09], [0xF0B88F, 0x9C4A22]];
    const LINEA = 0x04141D;
    const FANTASMA = 0x4F7C8C;

    // Por personaje: [cabeza, brazos y cuerpo, piernas, manos, pies].
    // -1 piel, -2 color del jugador, -3 pelo.
    const COLORES = [
        [-3, -2, 0x14303F, -1, -2],
        [-3, -2, 0x14303F, -1, -2],
        [0xFFFFFF, 0xFFFFFF, 0xDBE9EF, -2, -2],
        [0x16242E, 0x16242E, 0x16242E, -1, -2],
        [0xC4D6DE, 0x8FA8B4, 0x6D8794, 0x8FA8B4, 0x6D8794],
        [0xF4FBFF, 0xF4FBFF, 0xDBEAF2, 0xF4FBFF, 0xDBEAF2],
        [0x12222E, 0x12222E, 0x1B9AA8, 0x12222E, 0x1B9AA8],
        [0xE3F4FB, 0xE3F4FB, 0xC9E4EF, 0xE3F4FB, 0xC9E4EF]
    ];

    function esPersona(id) {
        return id == 0 || id == 1 || id == 3;
    }

    function el(dc, x, y, rx, ry) {
        var a = rx.toNumber();
        var b = ry.toNumber();
        dc.fillEllipse(x.toNumber(), y.toNumber(), a < 1 ? 1 : a, b < 1 ? 1 : b);
    }

    function rr(dc, x, y, w, h, r) {
        dc.fillRoundedRectangle(x.toNumber(), y.toNumber(), w.toNumber() + 1, h.toNumber() + 1, r.toNumber() + 1);
    }

    function poly(dc, x, y, u, pts) {
        var list = new [pts.size()];
        for (var i = 0; i < pts.size(); i++) {
            list[i] = [(x + pts[i][0] * u).toNumber(), (y + pts[i][1] * u).toNumber()];
        }
        dc.fillPolygon(list);
    }

    // (x, y) son los pies; u es la unidad de tamaño (mide unas 13 u de alto).
    // t: segundos de animación. modo: 0 contento, 1 triste, 2 fantasma, 3 levantando pesas. corona: true/false.
    function draw(dc, x, y, u, pers, color, t, modo, corona) {
        var id = pers[0];
        var piel = ASPECTOS[pers[1]][0];
        var pelo = ASPECTOS[pers[1]][1];
        var up = modo != 1;
        var gris = modo == 2;
        var b = y - 4.2 * u;
        var h = b - 4.8 * u;
        var w = up ? Math.sin(t * 5) * 0.35 * u : 0.0;
        var n = 0.22 * u < 1 ? 1 : 0.22 * u;

        var c = new [5];
        for (var i = 0; i < 5; i++) {
            var v = COLORES[id][i];
            c[i] = v == -1 ? piel : (v == -2 ? color : (v == -3 ? pelo : v));
        }
        var T = Graphics.COLOR_TRANSPARENT;

        var s = [];
        if (id == 0) {
            s.add([x + 3.3 * u, h + 0.6 * u, 1.1 * u, 2.3 * u, pelo]);
        } else if (id == 5) {
            s.add([x + 3.1 * u, b + u, 1.9 * u, u, 0xDBEAF2]);
            s.add([x + 4.5 * u, b + 0.3 * u, u, 0.9 * u, color]);
        } else if (id == 7) {
            s.add([x - 3.1 * u, h + 0.5 * u, u, 2 * u, c[0]]);
            s.add([x + 3.1 * u, h + 0.5 * u, u, 2 * u, c[0]]);
        }
        // Brazos: abiertos hacia arriba, caídos (triste) o estirados sobre la cabeza (pesas).
        var armX = 3.2 * u;
        var armY = b - 1.2 * u;
        var armL = 1.4 * u;
        var handX = 4.0 * u;
        var handY = b - 2.7 * u;
        if (modo == 1) {
            armY = b + 0.4 * u;
            armL = 1.7 * u;
            handX = 3.3 * u;
            handY = b + 2.1 * u;
        } else if (modo == 3) {
            armX = 3.8 * u;
            armY = b - 4.3 * u;
            armL = 3.9 * u;
            handX = 3.9 * u;
            handY = b - 8.2 * u;
        }
        s.addAll([
            [x - 1.1 * u, y - 1.4 * u, 0.85 * u, 1.6 * u, c[2]],
            [x + 1.1 * u, y - 1.4 * u, 0.85 * u, 1.6 * u, c[2]],
            [x - 1.35 * u, y - 0.3 * u, 1.15 * u, 0.6 * u, c[4]],
            [x + 1.35 * u, y - 0.3 * u, 1.15 * u, 0.6 * u, c[4]],
            [x - armX, armY + w, 0.85 * u, armL, c[1]],
            [x + armX, armY - w, 0.85 * u, armL, c[1]],
            [x - handX, handY + w, 0.8 * u, 0.8 * u, c[3]],
            [x + handX, handY - w, 0.8 * u, 0.8 * u, c[3]],
            [x, b + 0.2 * u, 2.4 * u, 2.7 * u, c[1]],
            [x, h, (id == 2 ? 3.8 : 3.5) * u, (id == 2 ? 3.7 : 3.3) * u, c[0]]
        ]);

        // Contornos primero y rellenos después, para que las formas se fundan.
        dc.setColor(gris ? FANTASMA : LINEA, T);
        if (id == 5) {
            poly(dc, x, h, u, [[-3.7, -5.1], [-3.5, -0.8], [-0.4, -2.6]]);
            poly(dc, x, h, u, [[3.7, -5.1], [3.5, -0.8], [0.4, -2.6]]);
        }
        for (var i = 0; i < s.size(); i++) {
            el(dc, s[i][0], s[i][1], s[i][2] + n, s[i][3] + n);
        }
        if (gris) {
            // El fantasma es solo la silueta con ojos.
            dc.setColor(0x0A2F3D, T);
            el(dc, x - 1.25 * u, h + 0.35 * u, 0.7 * u, 0.9 * u);
            el(dc, x + 1.25 * u, h + 0.35 * u, 0.7 * u, 0.9 * u);
            return;
        }
        for (var i = 0; i < s.size(); i++) {
            dc.setColor(s[i][4], T);
            el(dc, s[i][0], s[i][1], s[i][2], s[i][3]);
        }
        ropa(dc, x, b, h, u, id, color);
        cara(dc, x, h, u, id, piel, pelo, color, up, t);
        if (corona) {
            dc.setColor(Graphics.COLOR_WHITE, T);
            poly(dc, x, h - 3.4 * u, u, [[-1.5, 0.2], [-1.6, -1.2], [-0.7, -0.4], [0, -1.6], [0.7, -0.4], [1.6, -1.2], [1.5, 0.2]]);
        }
        dc.setPenWidth(1);
    }

    function ropa(dc, x, b, h, u, id, color) {
        var T = Graphics.COLOR_TRANSPARENT;
        if (id <= 1) {
            dc.setColor(LINEA, T);
            rr(dc, x - 2.2 * u, b + 1.3 * u, 4.4 * u, 0.6 * u, 0.2 * u);
            dc.setColor(Graphics.COLOR_WHITE, T);
            rr(dc, x - 0.2 * u, b - 2.1 * u, 0.4 * u, 3.4 * u, 0);
            el(dc, x, b + 1.6 * u, 0.5 * u, 0.5 * u);
        } else if (id == 2) {
            dc.setColor(0x123F50, T);
            rr(dc, x - 1.4 * u, b - 0.4 * u, 2.8 * u, 1.8 * u, 0.4 * u);
            dc.setColor(color, T);
            el(dc, x - 0.6 * u, b + 0.5 * u, 0.35 * u, 0.35 * u);
            dc.setColor(Graphics.COLOR_WHITE, T);
            el(dc, x + 0.6 * u, b + 0.5 * u, 0.35 * u, 0.35 * u);
        } else if (id == 3) {
            dc.setColor(color, T);
            rr(dc, x - 2.3 * u, b + 0.8 * u, 4.6 * u, 0.8 * u, 0.2 * u);
        } else if (id == 4) {
            dc.setColor(LINEA, T);
            el(dc, x, b + 0.2 * u, 1.3 * u, 1.3 * u);
            dc.setColor(color, T);
            el(dc, x, b + 0.2 * u, 0.9 * u, 0.9 * u);
        } else {
            dc.setColor(Graphics.COLOR_WHITE, T);
            el(dc, x, b + 0.6 * u, 1.6 * u, 1.9 * u);
            dc.setColor(color, T);
            rr(dc, x - 2.3 * u, b - 2.1 * u, 4.6 * u, 0.95 * u, 0.45 * u);
            rr(dc, x + 0.7 * u, b - 1.7 * u, 0.95 * u, 2.2 * u, 0.4 * u);
        }
    }

    function cara(dc, x, h, u, id, piel, pelo, color, up, t) {
        var T = Graphics.COLOR_TRANSPARENT;
        if (id <= 1) {
            dc.setColor(piel, T);
            el(dc, x, h + 0.55 * u, 2.95 * u, 2.6 * u);
            dc.setColor(pelo, T);
            if (id == 0) {
                poly(dc, x, h, u, [[-3.1, -0.4], [-3, -2.4], [0, -3.2], [3, -2.4], [3.1, 0], [2.3, -1.1], [0.2, -1.3], [-1.8, -1]]);
            } else {
                poly(dc, x, h, u, [[-3, -0.8], [-2.6, -2.9], [0, -3.3], [2.6, -2.9], [3, -0.8], [1.9, -1.7], [1, -1], [0.1, -1.8], [-0.9, -1], [-1.9, -1.7]]);
            }
            dc.setColor(color, T);
            rr(dc, x - 3.35 * u, h - 2 * u, 6.7 * u, 0.8 * u, 0.35 * u);
        } else if (id == 2) {
            dc.setColor(LINEA, T);
            el(dc, x, h + 0.1 * u, 2.9 * u, 2.6 * u);
            dc.setColor(0x0D5A78, T);
            el(dc, x, h + 0.1 * u, 2.6 * u, 2.3 * u);
        } else if (id == 3) {
            dc.setColor(piel, T);
            rr(dc, x - 2.9 * u, h - 0.9 * u, 5.8 * u, 2.2 * u, u);
            dc.setColor(color, T);
            rr(dc, x - 3.4 * u, h - 2.1 * u, 6.8 * u, 0.9 * u, 0.3 * u);
        } else if (id == 4) {
            dc.setColor(LINEA, T);
            rr(dc, x - 2.7 * u, h - 1.3 * u, 5.4 * u, 3.2 * u, u);
            rr(dc, x - 0.15 * u, h - 4.6 * u, 0.3 * u, 1.4 * u, 0);
            dc.setColor(color, T);
            el(dc, x, h - 4.8 * u, 0.55 * u, 0.55 * u);
        } else if (id == 5) {
            dc.setColor(Graphics.COLOR_WHITE, T);
            poly(dc, x, h, u, [[-3.4, -4.6], [-3.2, -1], [-0.8, -2.6]]);
            poly(dc, x, h, u, [[3.4, -4.6], [3.2, -1], [0.8, -2.6]]);
            dc.setColor(color, T);
            poly(dc, x, h, u, [[-3.1, -3.8], [-2.9, -1.9], [-1.7, -2.6]]);
            poly(dc, x, h, u, [[3.1, -3.8], [2.9, -1.9], [1.7, -2.6]]);
        } else if (id == 6) {
            dc.setColor(Graphics.COLOR_WHITE, T);
            el(dc, x - 1.2 * u, h + 0.5 * u, 1.55 * u, 2 * u);
            el(dc, x + 1.2 * u, h + 0.5 * u, 1.55 * u, 2 * u);
        } else {
            dc.setColor(0x123F50, T);
            poly(dc, x, h, u, [[-2.4, -2.2], [-3.4, -4.4], [-1.3, -2.9]]);
            poly(dc, x, h, u, [[2.4, -2.2], [3.4, -4.4], [1.3, -2.9]]);
            dc.setColor(0x6FC3DC, T);
            el(dc, x, h + 0.5 * u, 2.5 * u, 2.1 * u);
        }

        var ciclo = t * 0.8 + id;
        var blink = ciclo - (ciclo / 3).toNumber() * 3 > 2.88;
        var ey = h + 0.35 * u;
        for (var i = -1; i <= 1; i += 2) {
            var ex = x + i * 1.25 * u;
            if (id == 4) {
                dc.setColor(color, T);
                rr(dc, ex - 0.6 * u, ey - (blink ? 0.1 : 0.6) * u, 1.1 * u, (blink ? 0.2 : 1.1) * u, 0.2 * u);
                continue;
            }
            if (blink) {
                dc.setColor(LINEA, T);
                rr(dc, ex - 0.7 * u, ey, 1.3 * u, 0.2 * u, 0);
                continue;
            }
            dc.setColor(Graphics.COLOR_WHITE, T);
            el(dc, ex, ey, 0.8 * u, u);
            dc.setColor(0x08131A, T);
            el(dc, ex - i * 0.08 * u, ey + (up ? 0.15 : 0.35) * u, 0.55 * u, 0.68 * u);
            dc.setColor(Graphics.COLOR_WHITE, T);
            el(dc, ex - 0.2 * u, ey - 0.15 * u, 0.2 * u, 0.2 * u);
            if (!up) {
                dc.setColor(LINEA, T);
                dc.setPenWidth(0.3 * u < 1 ? 1 : (0.3 * u).toNumber());
                dc.drawLine(ex + i * 0.8 * u, ey - u, ex - i * 0.6 * u, ey - 1.5 * u);
            }
        }

        if (id == 6) {
            dc.setColor(0x1B9AA8, T);
            poly(dc, x, h, u, [[-0.7, 1.2], [0.7, 1.2], [0, 2.2]]);
        } else if (id != 3) {
            if (id == 5) {
                dc.setColor(LINEA, T);
                el(dc, x, h + 1.35 * u, 0.45 * u, 0.32 * u);
            }
            dc.setColor(id == 2 || id == 4 ? Graphics.COLOR_WHITE : LINEA, T);
            dc.setPenWidth(0.27 * u < 1 ? 1 : (0.27 * u).toNumber());
            var r = (0.7 * u).toNumber() + 1;
            if (up) {
                dc.drawArc(x.toNumber(), (h + 1.35 * u).toNumber(), r, Graphics.ARC_COUNTER_CLOCKWISE, 200, 340);
            } else {
                dc.drawArc(x.toNumber(), (h + 2.3 * u).toNumber(), r, Graphics.ARC_COUNTER_CLOCKWISE, 30, 150);
            }
        }
    }
}
