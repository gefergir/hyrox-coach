using Toybox.ActivityMonitor;
using Toybox.Application;
using Toybox.Communications;
using Toybox.Lang;
using Toybox.System;
using Toybox.WatchUi;

// Datos del Duelo. El reloj envía pasos, pisos, distancia y entrenos al servidor, y
// recibe el estado ya calculado (ver duelo-servidor/lib/vista.js). Aquí no hay reglas.
module Duelo {
    var estadoMem = null;
    var enlace = null;
    var fallo = null;      // texto del último error, o null
    var ocupado = false;

    function activo() {
        return Config.DUELO_URL.length() > 0 && Config.PARTIDA.length() > 0;
    }

    function estado() {
        if (estadoMem == null) {
            var e = Application.Storage.getValue("duelo");
            estadoMem = e instanceof Lang.Dictionary ? e : null;
        }
        return estadoMem;
    }

    function guardar(e) {
        estadoMem = e;
        try {
            Application.Storage.setValue("duelo", e);
        } catch (ex) {
            // Sin espacio: se usa la copia en memoria hasta cerrar la app.
        }
    }

    // Línea bajo «Duelo» en el menú principal.
    function resumen() {
        var e = estado();
        if (e == null || !"ok".equals(e["e"])) {
            return "Elige tu personaje";
        }
        var d = e["yo"]["a"] - e["el"]["a"];
        if (d == 0) {
            return "Vais empatados";
        }
        return d > 0 ? "Le sacas " + d + " m" : "Te saca " + (-d) + " m";
    }

    // Elecciones pendientes de enviar: {pers, premio, propio, ritmo}. Se conservan hasta
    // que el servidor las confirma, por si el móvil no está cerca.
    function pendientes() {
        var p = Application.Storage.getValue("dueloPend");
        return p instanceof Lang.Dictionary ? p : {};
    }

    function elegir(clave, valor) {
        var p = pendientes();
        p[clave] = valor;
        Application.Storage.setValue("dueloPend", p);
        sincronizar();
    }

    function num(v) {
        return v == null ? 0 : v.toNumber();
    }

    // [[día, pasos, pisos, metros]] de hoy y de los últimos 7 días.
    function dias() {
        var hoy = Historial.today();
        var info = ActivityMonitor.getInfo();
        var list = [[hoy, num(info.steps), num(info.floorsClimbed), num(info.distance) / 100]];
        var hist = ActivityMonitor.getHistory();
        for (var i = 0; i < hist.size(); i++) {
            var h = hist[i];
            if (h.startOfDay != null) {
                var dn = Historial.momentDay(h.startOfDay);
                if (dn < hoy) {
                    list.add([dn, num(h.steps), num(h.floorsClimbed), num(h.distance) / 100]);
                }
            }
        }
        return list;
    }

    // [[inicio, día, categoría, segundos, metros]] de los últimos 35 días.
    function actividades() {
        var desde = Historial.today() - 35;
        var acts = Historial.load();
        var list = [];
        for (var i = 0; i < acts.size(); i++) {
            var a = acts[i];
            if (a["dn"] >= desde) {
                var cat = a["cat"].equals(Historial.CAT_GYM) ? 0 : (a["cat"].equals(Historial.CAT_CARRERA) ? 1 : 2);
                list.add([a["start"], a["dn"], cat, a["secs"], (a["km"] * 1000).toNumber()]);
            }
        }
        return list;
    }

    function sincronizar() {
        if (enlace == null) {
            enlace = new DueloSync();
        }
        enlace.start();
    }
}

class DueloSync {
    var enviado;
    var repetir;

    function initialize() {
        enviado = null;
        repetir = false;
    }

    function start() {
        // Si ya hay un envío en marcha, se repite al terminar con lo nuevo.
        if (Duelo.ocupado) {
            repetir = true;
            return;
        }
        Duelo.ocupado = true;
        enviado = Duelo.pendientes();
        var body = {
            "g" => Config.PARTIDA,
            "j" => Config.JUGADOR,
            "k" => System.getDeviceSettings().uniqueIdentifier,
            "hoy" => Historial.today(),
            "dias" => Duelo.dias(),
            "acts" => Duelo.actividades()
        };
        var keys = enviado.keys();
        for (var i = 0; i < keys.size(); i++) {
            body[keys[i]] = enviado[keys[i]];
        }
        Communications.makeWebRequest(
            Config.DUELO_URL,
            body,
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => {"Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON},
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onData)
        );
    }

    function onData(code, data) {
        Duelo.ocupado = false;
        if (code == 200 && data instanceof Lang.Dictionary && data["e"] != null) {
            Duelo.fallo = null;
            Duelo.guardar(data);
            // Quita solo lo que se ha enviado: puede haber una elección más reciente.
            var p = Duelo.pendientes();
            var keys = enviado.keys();
            for (var i = 0; i < keys.size(); i++) {
                var k = keys[i];
                if (p[k] != null && p[k].toString().equals(enviado[k].toString())) {
                    p.remove(k);
                }
            }
            Application.Storage.setValue("dueloPend", p);
        } else if (code == 403 || code == 409) {
            Duelo.fallo = "Puesto ya ocupado";
        } else if (code == 400) {
            Duelo.fallo = "Revisa fecha y código";
        } else {
            Duelo.fallo = code < 0 ? "Sin conexión" : "Error " + code;
        }
        WatchUi.requestUpdate();
        if (repetir) {
            repetir = false;
            start();
        }
    }
}
