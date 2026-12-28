[![Portada: una maqueta facetada del proyecto](docs/cover.jpg)](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)

# Carga Brava

[![tests](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml/badge.svg)](https://github.com/FilosofoCaucano/carga-brava/actions/workflows/tests.yml)

> **English:** A cargo-truck simulator that crosses the west of Colombia, from the Pacific coast to the coffee mountains. Built with Godot 4.7: three regions with nineteen towns, from colonial squares to the blocks of flats of Cali, a tunnel under the Andes, custom truck physics, procedural 3D world, synthesised sound and a radio with original cumbia, bambuco and currulao. Playable in Spanish, English and Portuguese on Android, Windows and the web.
>
> **Português:** Um simulador de caminhões de carga que atravessa o oeste da Colômbia, do Pacífico até as montanhas do café. Feito com Godot 4.7: três regiões com dezenove povoados e cidades, das praças coloniais aos prédios de Cali, um túnel sob os Andes, física própria do caminhão, mundo 3D gerado por código, som sintetizado e uma rádio com cumbia, bambuco e currulao originais. Dá para jogar em português, espanhol e inglês, no Android, no Windows e no navegador.

**[▶ Jugar en el navegador](https://filosofocaucano.github.io/carga-brava/)** · **[Descargar para Android](https://github.com/FilosofoCaucano/carga-brava/releases)** · **[La historia del proyecto, con imágenes](https://main.dvp96gnnlun1.amplifyapp.com/proyectos/carga-brava.html)**

Simulador de camiones de carga por el Valle del Cauca y el Eje Cafetero, del Pacífico a Manizales y de Buga a Cali, hecho en **Godot 4.7** con GDScript. Se exporta a **Android**, Windows y navegador.

![Camión cargado subiendo entre cafetales](docs/img/climb.jpg)

Recoges un viaje en Tuluá, Bugalagrande o Sevilla, escoges por dónde subir y tratas de llegar con la carga entera. La Suave es larga y tranquila. La Pared tiene 19 % de pendiente. Por Quiebrapatas, destapada y con 30 %, solo sube cargado el camión pequeño.

También puedes cruzar el río Cauca: viñedos en Riofrío, bosque de niebla, el lago Calima y la bajada al puerto de Buenaventura. O seguir de Sevilla hacia el oriente: Caicedonia, Armenia, Calarcá y el **Túnel de La Línea**, con el paso viejo por encima de la montaña para quien se anime.

### Regiones

| Región | Zona | Pueblos | Para entrar |
|---|---|---|---|
| **Valle y Quindío** | 🟢 verde | Tuluá, Bugalagrande, Sevilla, Riofrío, Calima, Buenaventura, Caicedonia, Armenia, Calarcá y Cajamarca | Aquí empiezas |
| **Risaralda y Caldas** | 🟡 amarilla | Pereira, Santa Rosa, Chinchiná y Manizales | 4 entregas y un peaje de $400.000, una sola vez |
| **Cali y sur del Valle** | 🟢 verde | Cali, Yumbo, Palmira, Buga y Jamundí | 2 entregas y un peaje de $200.000, una sola vez |

En la zona amarilla las subidas son más largas y los fletes pagan 40 % más. Se pasa por el Peaje Filandia. A Cali se llega por el Peaje Betania, al sur de Tuluá: edificios, semáforo, la Recta Cali–Palmira entre cañaduzales, y la Vía al Mar, que sube a la montaña mientras Cristo Rey mira la ciudad. Allá los fletes pagan 15 % más. Cada región es un mapa aparte y solo una está en memoria, así que agregar regiones no pone lento el juego.

[![Ver el tráiler](docs/img/trailer.jpg)](https://filosofocaucano.github.io/carga-brava/trailer.mp4)

| | |
|---|---|
| ![La plaza de Tuluá, con su iglesia](docs/img/square.jpg) | ![Una calle con balcones y tiendas](docs/img/town.jpg) |
| ![Bugalagrande de noche, con las ventanas encendidas](docs/img/evening.jpg) | ![Camión pintado de chiva](docs/img/chiva.jpg) |
| ![Quiebrapatas, vía destapada](docs/img/dirt.jpg) | ![Bosque de niebla](docs/img/mist.jpg) |
| ![El Túnel de La Línea por dentro](docs/img/tunnel.jpg) | ![El viaducto de Pereira](docs/img/viaduct.jpg) |
| ![Una calle de Armenia](docs/img/quindio.jpg) | ![El Peaje Filandia, paso a Risaralda y Caldas](docs/img/gate.jpg) |
| ![Una calle de Cali, con edificios](docs/img/cali.jpg) | ![Cristo Rey desde la Vía al Mar](docs/img/cristo.jpg) |
| ![Cali de noche](docs/img/cali_night.jpg) | ![La Recta Cali–Palmira](docs/img/recta.jpg) |
| ![Puente sobre el río Cauca](docs/img/bridge.jpg) | ![Puerto de Buenaventura](docs/img/port.jpg) |
| ![Mapa con la ruta](docs/img/map.jpg) | ![El taller, donde se compran los camiones](docs/img/shop.jpg) |

## Qué trae

- **Tres regiones abiertas** con 99 vías, 19 pueblos y ciudades, 29 bodegas, 10 bombas, 8 talleres y un túnel.
- **Pueblos coloniales:** cada uno con su plaza, su iglesia, casas de balcón con flores, tiendas y faroles que se encienden al anochecer. Cali además tiene edificios, el Gato del Río en la plaza y Cristo Rey en su cerro.
- **Árboles de la región:** samán, mango, guayacán amarillo, guadua, palma, yarumo, helecho y mangle.
- **Tres camiones** que se manejan distinto: turbo (4 t), doble troque (16 t) y mula con tráiler articulado (32 t). El taller dice cuál es fácil, cuál exigente y cuál difícil. Empiezas con la turbo y compras los otros con lo que ganas.
- **Pintura:** seis colores y, si quieres, los dibujos de una chiva.
- **Física propia:** cambios y Fuerza, agarre según el piso y la lluvia, frenos que se recalientan, motor que se recalienta, volcamientos, caídas a la cañada y tráiler que se traba en reversa.
- **Veintinueve cargas**, del café a los contenedores. El pescado, las flores y los chorizos pagan más, pero no esperan.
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

Son más de 11.000 comprobaciones. Las de física repiten ocho recorridos grabados en el prototipo original y exigen la misma velocidad y la misma posición. Otra prueba juega un viaje completo, de cargar a cobrar, y otra revisa que ninguna casa estorbe en la vía. Y un piloto automático lleva los tres camiones cargados hasta el puerto, por el túnel y hasta Manizales, para demostrar que las vías se pueden manejar.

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
