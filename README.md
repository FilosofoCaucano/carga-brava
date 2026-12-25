[![Portada: una maqueta facetada del proyecto](docs/cover.jpg)](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)

# Carga Brava

[![tests](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml/badge.svg)](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml)

> **English:** A cargo-truck simulator set between the valley and the mountains of Valle del Cauca, Colombia. Built with Godot 4.7: open map, custom truck physics, procedural 3D world and synthesised sound. Playable in Spanish, English and Portuguese on Android, Windows and the web.

**[▶ Jugar en el navegador](https://filosofocaucano.github.io/carga-brava/)** · **[Descargar para Android](https://github.com/FilosofoCaucano/carga-brava/releases)** · **[La historia del proyecto, con imágenes](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)**

Simulador de camiones de carga entre el valle y la montaña del Valle del Cauca, hecho en **Godot 4.7** con GDScript. Se exporta a **Android**, Windows y navegador.

![Camión cargado subiendo entre cafetales](docs/img/climb.jpg)

Recoges un viaje en Tuluá, Bugalagrande o Sevilla, escoges por dónde subir y tratas de llegar con la carga entera. La Suave es larga y tranquila. La Pared tiene 19 % de pendiente. Por Quiebrapatas, destapada y con 30 %, solo sube cargado el camión pequeño.

| | |
|---|---|
| ![Calle de pueblo](docs/img/town.jpg) | ![Mapa con la ruta](docs/img/map.jpg) |
| ![Quiebrapatas, vía destapada](docs/img/dirt.jpg) | ![Mula en el muelle](docs/img/dock.jpg) |

## Qué trae

- **Mapa abierto** con 24 vías, 3 pueblos, 5 bodegas, 3 bombas y 2 talleres.
- **Tres camiones** que se manejan distinto: turbo (4 t), doble troque (16 t) y mula con tráiler articulado (32 t).
- **Física propia:** cambios y Fuerza, agarre según el piso y la lluvia, frenos que se recalientan, motor que se recalienta, volcamientos, caídas a la cañada y tráiler que se traba en reversa.
- **Economía:** el pago depende de la distancia, la subida, el peso y si la carga es frágil. Hay bono por llegar a tiempo y por parquear en reversa.
- **GPS** con ruta corta o suave, tráfico con semáforo, día y noche, y aguaceros.
- **Controles** táctiles con varios dedos, teclado y control de consola.
- Español, inglés y portugués.

## Jugar

**Navegador:** abre [filosofocaucano.github.io/carga-brava](https://filosofocaucano.github.io/carga-brava/). La primera vez descarga unos 40 MB.

**Android:** descarga `carga-brava.apk` de la sección *Releases*, ábrelo en el celular y permite instalar desde esa fuente. Necesita Android 7 o superior de 64 bits.

**Desde el código:** abre la carpeta con [Godot 4.7.2](https://godotengine.org/download) y oprime F5.

| Tecla | Acción |
|---|---|
| Flechas o WASD | Acelerar, frenar y girar |
| Freno, estando quieto | Reversa: suéltalo y vuelve a pisarlo |
| F | Fuerza (cambio bajo) |
| C | Cámara: atrás, cabina o aérea |
| H | Pito |
| M | Mapa y viajes |
| Enter | Cargar, entregar, tanquear… |
| Esc | Pausa |

## Pruebas

```bash
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
```

Son más de 1.400 comprobaciones. Las de física repiten ocho recorridos grabados en el prototipo original y exigen la misma velocidad y la misma posición. Otra prueba juega un viaje completo, de cargar a cobrar.

Cómo está armado por dentro: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Lo que falta

- La primera prueba en un celular de verdad. Hasta ahora se probó en Windows, en un navegador con pantalla táctil simulada y en un emulador de Android 14.
- Girar inclinando el celular.
- Música o radio.
- Que los camiones se compren, en vez de estar todos libres.

## Créditos

- Juego: Willian David Correa. Nació como prototipo web en Three.js y se portó a Godot con ayuda de Claude.
- Letra: [Overpass](https://github.com/RedHatOfficial/Overpass), licencia SIL OFL 1.1 (`assets/fonts/OFL.txt`).
- Los pueblos son reales; las empresas, las vías y las distancias son inventadas.

Código con licencia [MIT](LICENSE).
