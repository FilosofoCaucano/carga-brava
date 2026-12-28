# Arquitectura

La regla principal: **la simulación no sabe nada de gráficos**. Por eso se puede probar sin ventana y da el mismo resultado en cualquier equipo.

```
RoadData ──► RoadNetwork ──► Terrain ──► TruckPhysics ──► TruckModel, CameraRig, Hud
                  │              │             ▲
                  │              └─► World ──► ObstacleGrid
                  ├─► Navigator (GPS)
                  └─► JobBoard (viajes y pagos)
Game une todo, guarda la partida y aplica las reglas.
```

| Carpeta | Qué hay |
|---|---|
| `src/world` | Datos del mapa, red de vías, terreno, construcción de las mallas y cielo |
| `src/vehicle` | Ficha de cada camión, su física y su modelo |
| `src/traffic` | Carros, chivas y semáforo |
| `src/core` | Viajes, GPS, cámara y partida guardada |
| `src/ui` | Tablero, controles táctiles, mapa y menús |
| `src/audio` | Efectos sintetizados y la radio |
| `tools` | Hornear el terreno, componer la música, piloto automático, capturas, tráiler e icono |
| `web` | La página del navegador y la receta de su motor |
| `tests` | Pruebas sin dependencias |

## Decisiones

**Física propia en vez de cuerpos rígidos.** El camión avanza a 90 pasos por segundo sobre una superficie calculada con fórmulas. Así se controla con exactitud el agarre, el volcamiento y el tráiler, y las pruebas son repetibles.

**Terreno horneado.** `tools/bake_terrain.gd` resuelve las montañas alrededor de las vías (relajación multigrid) y las guarda en `data/`, un archivo de 100 a 300 KB por región: cada altura se guarda como la diferencia con sus vecinas. Si cambias un mapa, vuelve a correrlo:

```bash
godot --headless --path . --script tools/bake_terrain.gd            # valle
godot --headless --path . --script tools/bake_terrain.gd -- eje
godot --headless --path . --script tools/bake_terrain.gd -- sur
```

**Mundo por código.** Casas, árboles, cultivos y vías salen de una semilla fija. El repositorio no lleva modelos 3D y el APK pesa unos 30 MB, casi todo del motor.

**Árboles.** `Plants` arma cada especie dos veces: la de verdad, con ramas y varias masas de hojas (`MeshBuilder.blob()`), y una liviana que la reemplaza a más de 200 m y no hace sombra. Así los árboles tienen copa redonda sin que la escena pese más. Las hojas reciben la luz un poco desde arriba para que nada quede negro a contraluz.

**Pueblos por copia.** `TownKit` tiene las formas: seis tipos de casa y un edificio con ocho combinaciones de color, la casa de palafito, las iglesias, el faro y lo que va en una plaza. Cada una se arma una sola vez y `MeshBuilder.stamp()` la copia, así que un pueblo entero toma centésimas de segundo. `Towns` decide dónde va cada cosa y las junta por cuadra en pocas mallas: lo que se ve de lejos, lo que solo se ve de cerca (barrotes, flores, gente) y lo que se enciende de noche. Las plazas están en `SQUARES`, en el mapa de cada región. Los edificios solo salen en las vías con `city`.

**Lo que se ve lejos.** A más de 420 m de cualquier vía el terreno se dibuja con triángulos grandes, que siguen el borde del terreno fino para no dejar rendijas. En este renderizador la luz del sol se suma después de la niebla; por eso `DaySky` le quita un poco de color a la niebla, y así las montañas lejanas no quedan más claras que el cielo.

**El Pacífico se agregó al final de las listas.** Las 24 vías del prototipo conservan su número y su forma, así que las medidas grabadas siguen sirviendo. `World.region()` decide qué crece en cada lugar: caña, viñedo, niebla, piña o costa.

**Regiones.** Cada una es un archivo en `src/world/maps`, con sus vías, sitios, plazas y reglas: nivel, entregas que pide, peaje y cuánto paga. `RoadData.use()` escoge el mapa antes de armar el mundo, y al pasar un peaje la escena empieza de nuevo con el otro. Para agregar una región: crear el archivo, sumarla a `RoadData.REGIONS`, hornear su terreno, ponerle un sitio `gate` a cada lado y darle nombre en `data/strings.csv`. `tests/test_regions.gd` revisa que quede bien hecha.

**Monumentos.** Lo que va en `LANDMARKS` se ve desde lejos, encima de un cerro. `bake_terrain.gd` aplana la cima a la altura que diga el mapa.

**Túneles.** Una vía con `tunnel` tampoco aplana el terreno: `bake_terrain.gd` le levanta la montaña encima y `Terrain.holes` deja sin dibujar las celdas que cruza. El tubo tiene luz propia, sin sol. Ahí adentro la cámara no se sale de las paredes y no llueve.

**Puentes.** Una vía con `bridge` no aplana el terreno debajo y lleva baranda a los dos lados (`RoadNetwork.BOTH`).

**Música.** `tools/music.py` tiene las tres canciones escritas como notas y las toca con instrumentos sintetizados (cuerda pulsada, marimba, acordeón, flauta y tambores). Solo hace falta para cambiarlas:

```bash
python tools/music.py ruta/a/ffmpeg
```

**Inclinar para girar.** `TiltSteering` solo mira cuánto cae la gravedad hacia un lado de la pantalla. Da igual si el celular está parado o recostado.

**Tráiler.** `tools/trailer.gd` filma dentro del juego: maneja el piloto automático y el guion mueve la cámara.

**Comparación con el original.** `tests/golden/original.json` guarda medidas y recorridos del prototipo web. Si una prueba de física falla, cambió la forma de manejar: hay que decidir si fue a propósito y volver a grabar.

**Renderizador de compatibilidad.** Usa OpenGL, para que sirva en celulares sencillos y en el navegador.

## La versión web

Tiene que abrir rápido con internet lento, así que lo primero que se descarga es solo lo que necesita la primera imagen. Antes eran 15 MB y ahora son 3.

**Un motor a la medida.** El Godot oficial para navegador trae física, navegación, realidad virtual y mucho más que este juego no usa. `.github/workflows/web-engine.yml` compila uno sin eso (`web/engine/classes.gdbuild` dice qué clases sobran) y lo guarda en la entrega `web-engine-4.7.2`. `web/engine/godot.web.zip.sha256` dice cuál es el que se probó.

**Sombreadores solo cuando hacen falta.** Godot prepara al arrancar la versión de cada sombreador con todas las luces posibles, y en Windows el navegador tarda más de dos segundos en traducir cada una. `web/engine/lazy_shaders.patch` lo deja para cuando algo se dibuja, y ahí la escena solo pide la del sol.

**La página.** `web/shell.html` muestra una foto del menú con el botón en el mismo sitio, baja el motor y el juego comprimidos con xz (un tercio menos que gzip) y guarda una copia en el navegador. El juego le habla con `WebPage`.

**El mundo en dos partes.** `World.build()` arma lo que se ve desde el camión y `World.finish()` pone las vías, los cultivos y los pueblos lejanos con el menú ya en pantalla. Lo que un camión puede chocar sí queda listo desde el principio. Los sonidos también se sintetizan en ese momento, y las canciones suenan mientras se descargan.

```bash
python tools/web_build.py ruta/a/godot     # deja la página lista en build/web; necesita ffmpeg
```

## Exportar

Las opciones están en `export_presets.cfg`. Para Android hacen falta el SDK y un JDK configurados en Godot. Las llaves de firma van en variables de entorno (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` y `_PASSWORD`) y nunca en el repositorio.
