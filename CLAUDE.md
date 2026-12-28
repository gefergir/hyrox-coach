# Hyrox Coach y Mi Temporada

Este repositorio tiene dos apps de Connect IQ independientes para Garmin Forerunner 165 Music:

- `watch/`: **Hyrox Coach**, cronometra los entrenos del plan semanal de Hyrox (`docs/plan.json`). Se compila con `build.ps1`.
- `watch-temporada/`: **Mi Temporada**, con mascota, agenda de la semana y retos (`docs/agenda.json` y `docs/retos.json`). Se compila con `build-temporada.ps1`.

No mezcles el código de las dos apps.

## Plan de Hyrox (imagen semanal)

Cuando el usuario adjunte la imagen de la semana:

1. Usa el agente `plan-semanal` para convertirla en `docs/plan.json`.
2. Si el validador falla, no publiques.
3. Si hay dudas que cambien el crono de una sesión, pregúntalas antes de publicar. Las demás, resúmelas después.
4. Haz commit solo de `docs/plan.json` en `main` con el mensaje `Plan semana N` y haz push. GitHub Pages lo publica y el reloj lo descarga al abrir la app.
5. Responde con los días y duraciones de la semana. No muestres el JSON.

La imagen del Hyrox cambia solo `docs/plan.json`. Nunca `docs/agenda.json`.

## Agenda de la semana (dictada)

Cuando el usuario dicte o cuente su semana de entrenos (gym, series, rodaje, tirada, hyrox):

1. Usa el agente `agenda-semanal` para escribir `docs/agenda.json`.
2. Si `tools/validar_agenda.py` falla, no publiques.
3. Haz commit solo de `docs/agenda.json` en `main` con el mensaje `Agenda semana N` y haz push.
4. Responde con los días y sesiones de la semana. No muestres el JSON.

La agenda cambia solo `docs/agenda.json`. Nunca `docs/plan.json`.

## Retos y nuevas competiciones

Los retos están en `docs/retos.json` (nombre, fecha, tipo `carrera` o `hyrox`, distancia_km).

Cuando el usuario diga que tiene una competición nueva (por ejemplo, «tengo una nueva competición esta semana»):

1. Saca nombre, fecha, tipo y distancia de lo que diga. Si falta la fecha o no está claro si es carrera o hyrox, pregúntalo. En un Hyrox sin distancia, usa 8 km.
2. Si es un HYROX oficial o una carrera con web, comprueba la fecha en la web oficial antes de guardarla. Si es de un gimnasio u otro evento sin web, usa los datos del usuario.
3. Añádela a `docs/retos.json` y quítala de `docs/sugerencias.json` si estaba allí. No borres retos pasados salvo que el usuario lo pida.
4. Valida con `tools/validar_retos.py` (y `tools/validar_sugerencias.py` si lo tocaste), haz commit con el mensaje `Retos: <nombre>` y push a `main`. La app lo descarga al abrirse con el móvil conectado.
5. Responde con la lista de retos y los días que faltan. No muestres el JSON.

## Sugerencias

`docs/sugerencias.json` tiene ideas de HYROX y Hybrid Day en España y Europa, y carreras populares cerca de Valencia. Cuando el usuario pida actualizarlas:

1. Busca eventos futuros y comprueba cada fecha en la web oficial (hyrox.com/find-my-race, hybrid-day.com, carreras.fdmvalencia.es o, para la provincia de Valencia, la API pública de Cronorunner: https://inscripciones.cronorunner.com/api/public/events y /api/public/editions/<slug> con fecha, lugar, distancias, hora y precio). Pon esa URL en `fuente`. Si no puedes confirmar una fecha, no la añadas.
2. Quita los eventos pasados y los que ya están en `docs/retos.json`.
3. Valida con `tools/validar_sugerencias.py`, haz commit con el mensaje `Sugerencias: ...` y push.

## Curiosidad del día

`docs/curiosidades.json` tiene una curiosidad por día ({fecha, tema, titulo, texto}) que Mi Temporada muestra en «Curiosidad del día». Temas: Espacio, Animales, Historia, Valencia, Cuerpo, Ciencia, Lenguaje, Comida, Tecnología, Geografía, Deporte o Tradición. Título de 26 caracteres como máximo y texto de 180.

Solo datos bien establecidos y comprobables; si algo es una estimación o está en debate, dilo en el texto. Aprovecha las fechas señaladas (festivos, efemérides, solsticios). Al añadir un mes nuevo, borra los días que ya hayan pasado, valida con `tools/validar_curiosidades.py`, haz commit con el mensaje `Curiosidades: <mes>` y push.

## Analiza mis entrenos (estadísticas privadas)

Cuando el usuario diga «analiza mis entrenos» (con el reloj conectado por USB al PC):

1. Copia todos los archivos de `GARMIN\Activity` del reloj a `C:\Users\gferr\Documents\hyrox-datos\fit` (fuera del repo: llevan GPS).
2. Ejecuta `python3 tools/analisis.py <fit> <hyrox-datos>/analisis.json <hyrox-datos>/stats_reloj.json`.
3. Compila Mi Temporada con `build-temporada.ps1` (copia `stats_reloj.json` dentro de la app) e instálala en `GARMIN\Apps`.
4. Ejecuta `python3 tools/panel_datos.py <hyrox-datos>/analisis.json <hyrox-datos>/panel`, sube cada JSON como nuevo archivo del panel privado https://claude.ai/artifact/6sF3MSSZoH1imfHpM1ibaL y actualiza su dataset (`url`, `name`, `updated`).

El análisis también guarda, para cada reto ya pasado, el pulso, los parciales por km y las mitades de esa actividad; Mi Temporada los muestra en la ficha del reto superado. Las estadísticas de pulso y carga nunca se suben a GitHub: `watch-temporada/resources/stats.json` está en `.gitignore`. Resume al usuario el ratio de carga, la eficiencia y lo que haya cambiado.

## Entrenos del reloj (Fuerza, Correr libre y series)

Al pulsar una sesión en Semana, Mi Temporada abre un entreno FIT: gym → «Fuerza», rodaje/tirada → «Correr libre», series → lista para elegir. Los entrenos se definen en `tools/entrenos.json`. Para añadir o cambiar una serie, edítalo y ejecuta `python3 tools/generar_entrenos.py`, que regenera `docs/entrenos/*.fit` e `index.json`. Haz commit con el mensaje `Entrenos: ...` y push; la app descarga los nuevos al abrirse. Los nombres deben ser únicos y de menos de 20 caracteres.

## Duelo

Apartado de Mi Temporada en el que compiten dos relojes. Las reglas viven solo en `duelo-servidor/` (funciones de Vercel con un almacén privado); el reloj envía datos y dibuja la respuesta. Tras cambiar reglas, ejecuta `npm test` en `duelo-servidor`. No escribas en el repositorio el nombre del rival, la URL del servidor ni el código de partida: son parámetros de `build-temporada.ps1`. El jugador 1 tiene su agenda y sus retos en `docs/j2/`.

No cambies el código de `watch/` ni de `watch-temporada/` en una actualización semanal.
