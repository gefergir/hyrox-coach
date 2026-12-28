module Config {
    // build-temporada.ps1 rellena esta URL con el parámetro -BaseUrl (termina en /).
    const BASE_URL = "";
    // Duelo: también los rellena build-temporada.ps1. Sin DUELO_URL, el apartado no aparece.
    const DUELO_URL = "";
    const PARTIDA = "";       // código secreto, el mismo en los dos relojes
    const JUGADOR = 0;        // 0 o 1, uno por reloj
    const RIVAL = "Rival";    // nombre que se ve en pantalla
    // La mascota nace este día en nivel 0.
    const INICIO = "2026-11-04";
}
