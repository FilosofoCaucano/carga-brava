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
| `src/audio` | Sonidos sintetizados al arrancar: no hay archivos de audio |
| `tools` | Hornear el terreno, tomar capturas e icono |
| `tests` | Pruebas sin dependencias |

## Decisiones

**Física propia en vez de cuerpos rígidos.** El camión avanza a 90 pasos por segundo sobre una superficie calculada con fórmulas. Así se controla con exactitud el agarre, el volcamiento y el tráiler, y las pruebas son repetibles.

**Terreno horneado.** `tools/bake_terrain.gd` resuelve las montañas alrededor de las vías (relajación multigrid) y las guarda en `data/terrain.bin`, de unos 430 KB. Si cambias `RoadData`, vuelve a correrlo:

```bash
godot --headless --path . --script tools/bake_terrain.gd
```

**Mundo por código.** Casas, árboles, cultivos y vías salen de una semilla fija. El repositorio no lleva modelos 3D y el APK pesa unos 26 MB, casi todo del motor.

**Comparación con el original.** `tests/golden/original.json` guarda medidas y recorridos del prototipo web. Si una prueba de física falla, cambió la forma de manejar: hay que decidir si fue a propósito y volver a grabar.

**Renderizador de compatibilidad.** Usa OpenGL, para que sirva en celulares sencillos y en el navegador.

## Exportar

Las opciones están en `export_presets.cfg`. Para Android hacen falta el SDK y un JDK configurados en Godot. Las llaves de firma van en variables de entorno (`GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` y `_PASSWORD`) y nunca en el repositorio.
