[![Portada: una maqueta facetada del proyecto](docs/cover.jpg)](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)

# Carga Brava

[![tests](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml/badge.svg)](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml)

> **English:** A cargo-truck simulator that crosses Valle del Cauca, Colombia, from the coffee mountains to the Pacific coast. Built with Godot 4.7: open map with six colonial towns, custom truck physics, procedural 3D world, synthesised sound and a radio with original cumbia, bambuco and currulao. Playable in Spanish, English and Portuguese on Android, Windows and the web.
>
> **Português:** Um simulador de caminhões de carga que atravessa o Valle del Cauca, na Colômbia, das montanhas do café até o Pacífico. Feito com Godot 4.7: mapa aberto com seis povoados coloniais, física própria do caminhão, mundo 3D gerado por código, som sintetizado e uma rádio com cumbia, bambuco e currulao originais. Dá para jogar em português, espanhol e inglês, no Android, no Windows e no navegador.

**[▶ Jugar en el navegador](https://filosofocaucano.github.io/carga-brava/)** · **[Descargar para Android](https://github.com/FilosofoCaucano/carga-brava/releases)** · **[La historia del proyecto, con imágenes](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)**

Simulador de camiones de carga por el Valle del Cauca, de la montaña cafetera al Pacífico, hecho en **Godot 4.7** con GDScript. Se exporta a **Android**, Windows y navegador.

![Camión cargado subiendo entre cafetales](docs/img/climb.jpg)

Recoges un viaje en Tuluá, Bugalagrande o Sevilla, escoges por dónde subir y tratas de llegar con la carga entera. La Suave es larga y tranquila. La Pared tiene 19 % de pendiente. Por Quiebrapatas, destapada y con 30 %, solo sube cargado el camión pequeño.

También puedes cruzar el río Cauca: viñedos en Riofrío, bosque de niebla, el lago Calima y la bajada al puerto de Buenaventura.

[![Ver el tráiler](docs/img/trailer.jpg)](https://filosofocaucano.github.io/carga-brava/trailer.mp4)

| | |
|---|---|
| ![La plaza de Tuluá, con su iglesia](docs/img/square.jpg) | ![Una calle con balcones y tiendas](docs/img/town.jpg) |
| ![Bugalagrande de noche, con las ventanas encendidas](docs/img/evening.jpg) | ![Camión pintado de chiva](docs/img/chiva.jpg) |
| ![Quiebrapatas, vía destapada](docs/img/dirt.jpg) | ![Bosque de niebla](docs/img/mist.jpg) |
| ![Puente sobre el río Cauca](docs/img/bridge.jpg) | ![Puerto de Buenaventura](docs/img/port.jpg) |
| ![Mapa con la ruta](docs/img/map.jpg) | ![El taller, donde se compran los camiones](docs/img/shop.jpg) |

## Qué trae

- **Mapa abierto** con 36 vías, 6 pueblos, 9 bodegas, 4 bombas y 3 talleres. Va de los cafetales de Sevilla al puerto de Buenaventura.
- **Pueblos coloniales:** cada uno con su plaza, su iglesia, casas de balcón con flores, tiendas y faroles que se encienden al anochecer.
- **Tres camiones** que se manejan distinto: turbo (4 t), doble troque (16 t) y mula con tráiler articulado (32 t). Empiezas con la turbo y compras los otros con lo que ganas.
- **Pintura:** seis colores y, si quieres, los dibujos de una chiva.
- **Física propia:** cambios y Fuerza, agarre según el piso y la lluvia, frenos que se recalientan, motor que se recalienta, volcamientos, caídas a la cañada y tráiler que se traba en reversa.
- **Nueve cargas**, del café a los contenedores. El pescado paga más, pero no espera.
- **Economía:** el pago depende de la distancia, la subida, el peso y si la carga es frágil o urgente. Hay bono por llegar a tiempo y por parquear en reversa.
- **GPS** con ruta corta o suave, tráfico con semáforo, día y noche, y aguaceros.
- **Radio** con tres emisoras y música original: cumbia, bambuco y currulao.
- **Controles** táctiles con varios dedos, inclinando el celular, con teclado o con control de consola.
- Español, inglés y portugués.

## Jugar

**Navegador:** abre [filosofocaucano.github.io/carga-brava](https://filosofocaucano.github.io/carga-brava/). Abre en segundos: la primera descarga pesa unos 3 MB y las siguientes veces ya está guardada.

**Android:** descarga `carga-brava.apk` de la sección *Releases*, ábrelo en el celular y permite instalar desde esa fuente. Necesita Android 7 o superior de 64 bits.

**Desde el código:** abre la carpeta con [Godot 4.7.2](https://godotengine.org/download) y oprime F5.

| Tecla | Acción |
|---|---|
| Flechas o WASD | Acelerar, frenar y girar |
| Freno, estando quieto | Reversa: suéltalo y vuelve a pisarlo |
| F | Fuerza (cambio bajo) |
| C | Cámara: atrás, cabina o aérea |
| H | Pito |
| R | Radio |
| M | Mapa y viajes |
| Enter | Cargar, entregar, tanquear… |
| Esc | Pausa |

## Pruebas

```bash
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
```

Son más de 6.000 comprobaciones. Las de física repiten ocho recorridos grabados en el prototipo original y exigen la misma velocidad y la misma posición. Otra prueba juega un viaje completo, de cargar a cobrar, y otra revisa que ninguna casa estorbe en la vía. Y un piloto automático lleva los tres camiones cargados hasta el puerto para demostrar que las vías se pueden manejar.

Cómo está armado por dentro: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## Lo que falta

- La primera prueba en un celular de verdad. Hasta ahora se probó en Windows, en un navegador con pantalla táctil simulada y en un emulador de Android 14.

## Créditos

- Juego: Willian David Correa. Nació como prototipo web en Three.js y se portó a Godot con ayuda de Claude.
- Música: original, escrita como notas en `tools/music.py`, con instrumentos sintetizados.
- Letra: [Overpass](https://github.com/RedHatOfficial/Overpass), licencia SIL OFL 1.1 (`assets/fonts/OFL.txt`), recortada a las letras que usa el juego.
- En el navegador, la descarga se descomprime con [xz-decompress](https://github.com/httptoolkit/xz-decompress), licencia MIT.
- Los pueblos son reales; las empresas, las vías y las distancias son inventadas.

Código con licencia [MIT](LICENSE).
