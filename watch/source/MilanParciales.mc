using Toybox.Graphics;
using Toybox.Lang;
using Toybox.WatchUi;

// Parciales de una carrera ya terminada (HYROX Milan): resumen y los 16 tramos,
// comparados con el mismo tramo de tu mejor simulacro.
class ParcialesView extends WatchUi.View {
    const POR_PAGINA = 4;

    var race;
    var res;
    var sim;
    var pages;
    var page;

    function initialize(aRace) {
        View.initialize();
        race = aRace;
        res = Simulacro.raceResult(aRace);
        sim = Simulacro.best();
        var n = splits().size();
        pages = 1 + (n + POR_PAGINA - 1) / POR_PAGINA;
        page = 0;
    }

    function splits() {
        return res != null && res["splits"] instanceof Lang.Array ? res["splits"] : [];
    }

    function simSplit(i) {
        if (sim == null || !(sim["splits"] instanceof Lang.Array) || i >= sim["splits"].size()) {
            return null;
        }
        return sim["splits"][i];
    }

    function move(delta) {
        page = (page + delta + pages) % pages;
        WatchUi.requestUpdate();
    }

    function text(dc, x, y, font, s, color, just) {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, s, just | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    function center(dc, y, font, s, color) {
        text(dc, dc.getWidth() / 2, y, font, s, color, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Nombre corto del tramo ("Run 1 · 1 km" -> "Run 1").
    function nombre(i) {
        var s = Simulacro.TRAMOS[i][0];
        var p = s.find(" · ");
        return p != null ? s.substring(0, p) : s;
    }

    function dots(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var step = h * 0.045;
        var y0 = h / 2 - step * (pages - 1) / 2;
        for (var i = 0; i < pages; i++) {
            dc.setColor(i == page ? Graphics.COLOR_WHITE : 0x3A4A6B, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle((w * 0.94).toNumber(), (y0 + i * step).toNumber(), i == page ? 4 : 3);
        }
    }

    function onUpdate(dc) {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();
        if (res == null) {
            center(dc, dc.getHeight() * 0.5, Graphics.FONT_SMALL, "Sin resultado", Graphics.COLOR_WHITE);
            return;
        }
        if (page == 0) {
            drawResumen(dc);
        } else {
            drawTramos(dc, (page - 1) * POR_PAGINA);
        }
        dots(dc);
    }

    function drawResumen(dc) {
        var h = dc.getHeight();
        var gold = 0xFFC93C;
        var gray = Graphics.COLOR_LT_GRAY;
        var sp = splits();

        var correr = 0;
        var estaciones = 0;
        var mejorRun = -1;
        var peorEst = -1;
        for (var i = 0; i < sp.size(); i++) {
            if (Simulacro.TRAMOS[i][1]) {
                correr += sp[i];
                if (mejorRun < 0 || sp[i] < sp[mejorRun]) {
                    mejorRun = i;
                }
            } else {
                estaciones += sp[i];
                if (peorEst < 0 || sp[i] > sp[peorEst]) {
                    peorEst = i;
                }
            }
        }

        center(dc, h * 0.13, Graphics.FONT_XTINY, race["titulo"].toUpper(), gold);
        center(dc, h * 0.27, Graphics.FONT_MEDIUM, Simulacro.fmt(res["total"]), Graphics.COLOR_WHITE);
        if (sim != null) {
            var d = res["total"] - sim["total"];
            center(dc, h * 0.37, Graphics.FONT_XTINY, Simulacro.fmtDelta(d) + " vs simulacro", d <= 0 ? 0x2ECC71 : 0xFF5C5C);
        }
        center(dc, h * 0.49, Graphics.FONT_XTINY, "Carrera " + Simulacro.fmt(correr), 0x4DA8FF);
        center(dc, h * 0.57, Graphics.FONT_XTINY, "Estaciones " + Simulacro.fmt(estaciones), 0x00E5A8);
        if (mejorRun >= 0) {
            center(dc, h * 0.69, Graphics.FONT_XTINY, "Mejor run: " + nombre(mejorRun) + " " + Simulacro.fmt(sp[mejorRun]), gray);
        }
        if (peorEst >= 0) {
            center(dc, h * 0.77, Graphics.FONT_XTINY, "Más lenta: " + nombre(peorEst) + " " + Simulacro.fmt(sp[peorEst]), gray);
        }
        center(dc, h * 0.88, Graphics.FONT_XTINY, "DOWN: parciales", 0x3A4A6B);
    }

    function drawTramos(dc, from) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var sp = splits();
        center(dc, h * 0.13, Graphics.FONT_XTINY, "PARCIALES " + (from + 1) + "-" + (from + POR_PAGINA), 0xFFC93C);
        for (var k = 0; k < POR_PAGINA; k++) {
            var i = from + k;
            if (i >= sp.size()) {
                break;
            }
            var y = h * (0.27 + k * 0.17);
            var color = Simulacro.TRAMOS[i][1] ? 0x4DA8FF : 0x00E5A8;
            text(dc, w * 0.14, y, Graphics.FONT_XTINY, nombre(i), color, Graphics.TEXT_JUSTIFY_LEFT);
            text(dc, w * 0.84, y, Graphics.FONT_TINY, Simulacro.fmt(sp[i]), Graphics.COLOR_WHITE, Graphics.TEXT_JUSTIFY_RIGHT);
            var s = simSplit(i);
            if (s != null) {
                var d = sp[i] - s;
                text(dc, w * 0.84, y + h * 0.065, Graphics.FONT_XTINY, Simulacro.fmtDelta(d), d <= 0 ? 0x2ECC71 : 0xFF5C5C, Graphics.TEXT_JUSTIFY_RIGHT);
            }
        }
    }
}

// UP/DOWN o deslizar cambia de página; START también avanza.
class ParcialesDelegate extends WatchUi.BehaviorDelegate {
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
        view.move(1);
        return true;
    }
}
