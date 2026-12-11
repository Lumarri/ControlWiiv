# ControlWiiv

[Volver al repositorio](../README.md) · [Descargar v1.0.0](https://github.com/Lumarri/ControlWiiv/releases/tag/v1.0.0)

Mando para **Android + Windows + Cemu**, hecho en Flutter. Pensado para jugar
**The Legend of Zelda: Breath of the Wild** mirando el juego en la PC y usando
el celular como mando. Incluye dos palancas analógicas, cruceta, A/B/X/Y,
L/R/ZL/ZR, +/−, L3/R3, Home y movimiento con el giroscopio del teléfono.

## Empezar

1. Instala `dist/ControlWiiv.apk` en el celular (el APK incluido es para Android ARM64).
2. En la PC abre `Iniciar-Receptor.cmd`. Aparecerán las IP de la PC y un PIN de
   seis dígitos. El PIN cambia cada vez que abres el receptor.
3. Conecta por uno de los métodos de abajo y pulsa **Conectar** en la app.
4. Configura Cemu una sola vez como se explica más abajo.

El receptor debe quedarse abierto mientras juegas. El mando no transmite la
pantalla del juego ni necesita cuentas o servidores de internet.

## Tu caso: compartes datos del celular a la PC

**No hace falta un router ni contratar Wi-Fi.** La conexión del mando usa el
enlace local entre el celular y la PC; los datos móviles siguen dando internet.

| Cómo compartes internet | Cómo conectar el mando |
| --- | --- |
| Hotspot / zona Wi-Fi del celular | Conecta la PC al hotspot. En la app elige **Wi-Fi / hotspot** y escribe la **IP de la PC** que muestra el receptor y su PIN. |
| Anclaje USB | Puedes usar **Wi-Fi / hotspot** en la app con la IP de la PC del adaptador de anclaje USB. Aunque el modo se llama Wi-Fi, utiliza cualquier red IP local. Si Android bloquea ese recorrido, usa el modo Cable USB por ADB. |
| La PC no tiene adaptador Wi-Fi | Usa **Cable USB**. También puedes usar la red de anclaje USB de la fila anterior. |

No escribas la puerta de enlace ni la IP del celular: el destino es la PC.
Si el receptor muestra varias IP, usa la del adaptador conectado al celular;
`ipconfig` en Windows te permite identificarlo. No uses IP de VPN, WSL o VirtualBox.
Algunos teléfonos o adaptadores restringen el tráfico del hotspot: el modo USB
por ADB evita depender de esa red.

### Cable USB por ADB (sin anclaje de red)

1. Usa un cable que transfiera datos.
2. En Android activa **Opciones de desarrollador → Depuración USB** y acepta
   la autorización de esta PC en la pantalla del celular.
3. Abre `Conectar-USB.cmd`. Crea `adb reverse tcp:26761 tcp:26761`.
4. Mantén abierto el receptor. En la app elige **Cable USB**, escribe el PIN y
   conecta. No hay que introducir una IP ni activar anclaje USB.

Necesitas [Android SDK Platform Tools](https://developer.android.com/tools/releases/platform-tools)
en el PATH o en la ubicación habitual del SDK. Repite `Conectar-USB.cmd` si
desconectas el cable o reinicias el celular. Si hay varios teléfonos, ejecuta
`scripts/Connect-USB.ps1 -DeviceId SERIAL`.

### Bluetooth

Esta versión implementa **red IP local y USB por ADB**. No implementa Bluetooth
HID, RFCOMM ni emparejamiento Bluetooth desde la app. Una red de anclaje Bluetooth
PAN puede transportar la conexión IP si tu teléfono y Windows la permiten, pero
no está verificada y no es la opción recomendada para jugar.

## Configurar Cemu

Con la app conectada y el receptor abierto:

1. Abre **Options → Input settings**.
2. En **Emulated controller** selecciona **Wii U GamePad** para el jugador 1.
3. Pulsa **+**, selecciona **DSUController**, IP **127.0.0.1** y puerto **26760**.
4. Busca y añade **Controller 1**. El receptor ofrece un mando neutral aunque
   el teléfono se haya desconectado, para que el perfil no desaparezca.
5. Pulsa cada casilla de asignación en Cemu y luego toca el botón correspondiente
   en el celular. Para las palancas, mueve el eje en la dirección solicitada.
6. Activa **Use motion** en los ajustes de ese controlador, si tu versión muestra
   esa opción. Guarda el perfil como `ControlWiiv BOTW`.

Los nombres que Cemu muestra para los botones DSU son de un DualShock. La app
mantiene las posiciones de Nintendo:

| App / Wii U | Nombre que puede mostrar Cemu |
| --- | --- |
| A (derecha) | Circle |
| B (abajo) | Cross |
| X (arriba) | Triangle |
| Y (izquierda) | Square |
| − / + | Share / Options |
| L3 / R3 | Stick L / Stick R |
| ZL / ZR / L / R | ZL / ZR / L / R |
| Home | Touch (se refleja ahí porque Cemu no expone el bit Home de DSU) |

Si notas doble zona muerta, baja la de Cemu: la app ya aplica una zona muerta
ajustable (12 % por defecto). No se instala un dispositivo XInput: el mando
aparece dentro de Cemu por la API DSU.

## Movimiento y controles

- Pantalla horizontal, multitáctil real: puedes caminar, girar la cámara y
  mantener varios botones a la vez.
- Los botones L3/R3 están separados para agacharse y usar el catalejo.
- **Calibrar** mide el sesgo del giroscopio durante aproximadamente un segundo;
  deja quieto el teléfono. Si detecta movimiento rechaza esa calibración.
- Ajustes de sensibilidad, inversión horizontal del giroscopio, zona muerta y
  respuesta táctil. Se guardan localmente junto con la última IP y modo.
- La vibración es respuesta a tus toques; esta versión no recibe rumble de Cemu.
- El giroscopio necesita hardware compatible; si no existe se indica en la app
  y los botones y palancas siguen funcionando.
- Muestra tiempo de ida y vuelta al receptor y si hay una suscripción DSU activa.
  “Cemu recibiendo” significa suscriptor DSU activo; no detecta si BOTW está abierto.
- Si no llegan entradas durante 350 ms, el receptor publica botones y palancas
  neutrales. Al mandar la app al fondo se desconecta y libera los controles.

## Si no conecta

- **PIN incorrecto:** usa el que muestra la ventana actual del receptor.
- **Wi-Fi no conecta:** revisa la IP y que PC y celular pertenezcan al mismo
  enlace local. Si Windows bloquea el puerto, ejecuta `Permitir-Hotspot.cmd`
  **como administrador**. Solo permite TCP 26761 desde la subred local; no abre
  puertos del router. Para quitar la regla:
  `Remove-NetFirewallRule -Name ControlWiiv-Phone-Local` en PowerShell administrador.
- **USB no conecta:** `adb devices` debe mostrar `device`, no `unauthorized`.
  Ejecuta otra vez `Conectar-USB.cmd`. No confundir ADB con el anclaje USB de internet.
- **Cemu no encuentra el mando:** verifica DSUController y 127.0.0.1:26760. Cierra
  otros servidores DSU como DS4Windows si ocupan ese puerto. Reinicia la búsqueda.
- **Giroscopio deriva:** calibra con el teléfono quieto y comprueba Use motion.
- **El receptor no abre:** en la versión de código fuente instala Python 3.10+
  con Tcl/Tk y la opción Add Python to PATH. El ejecutable incluido en el paquete
  de distribución no necesita Python instalado.

## Compilar y probar

Requiere Flutter con soporte Android, JDK y Android SDK. El proyecto se creó
con Flutter 3.47.7 / Dart 3.13.5. Android mínimo: el definido por Flutter (API 24
en este entorno); target SDK 36. Solo se implementó la plataforma Android.

```powershell
flutter pub get
flutter analyze
flutter test
python -m unittest receiver.test_receiver -v
flutter build apk --release
```

El APK se genera en `build/app/outputs/flutter-apk/app-release.apk`. La firma de
esta compilación local es la de desarrollo; para publicar en una tienda configura
tu propia clave de firma en `android/app/build.gradle.kts`.

El receptor utiliza exclusivamente la biblioteca estándar de Python:

```powershell
python -m receiver.server
python -m receiver.server --headless --host 127.0.0.1 --pin 123456
```

Para verificar el recorrido real Android → USB → Windows → DSU con un teléfono
autorizado conectado, en una terminal ejecuta `python tools/device_smoke.py` y en otra:

```powershell
adb reverse tcp:26761 tcp:26761
flutter test integration_test/usb_test.dart -d SERIAL
```

La prueba mantiene cuatro dedos a la vez, recorre todos los botones y comprueba
los datos DSU y la liberación al desconectar. Escribe `artifacts/device-smoke.json`.
Esta prueba no ejecuta Zelda: la validación final dentro del juego depende de tu
instalación de Cemu y del mapeo que guardes.

En Flutter 3.47.7 ejecuta los comandos de Flutter **secuencialmente**. Ejecutar
`flutter pub get`, `flutter analyze` o pruebas a la vez que un build release puede
regenerar el registro de plugins de desarrollo durante la compilación
([incidencia de Flutter](https://github.com/flutter/flutter/issues/193430)).

Para crear el ejecutable de Windows (opcional):

```powershell
python -m venv build/receiver-env
build/receiver-env/Scripts/python -m pip install -r receiver/requirements-build.txt
build/receiver-env/Scripts/python -m PyInstaller --noconfirm --onefile --windowed --name ControlWiiv-Receptor --distpath dist --workpath build/receiver --specpath build receiver/server.py
```

## Validación de esta entrega

- `flutter analyze`: sin incidencias.
- 8 pruebas de Flutter y 9 pruebas del receptor Python aprobadas.
- Prueba real en **Moto G24 Power, Android 14, ARM64**, por `adb reverse`:
  17 botones, ambas palancas con cuatro dedos simultáneos, muestras de sensores
  recibidas por DSU y estado neutral al desconectar. Resultado guardado en
  `artifacts/device-smoke.json`.
- Ejecutable Windows comprobado como proceso independiente: arranque,
  autenticación y publicación de DSU con CRC32 válido.
- No se ejecutó Breath of the Wild ni se verificó un hotspot físico durante estas
  pruebas. Configura y comprueba el perfil dentro de tu instalación de Cemu.

## Arquitectura

```text
Flutter (Android) ── TCP 26761 / JSON + PIN ── Python (Windows)
                    hotspot / red de anclaje      │
                    o adb reverse por USB        └── DSU v1001 / UDP 127.0.0.1:26760 ── Cemu
```

La app envía el estado completo aproximadamente a 60 Hz con TCP_NODELAY y un
máximo de seis estados pendientes de confirmación; los cambios táctiles se
envían inmediatamente si hay espacio. El receptor publica DSU a 60 Hz,
comprueba CRC32 y suscripciones por slot/MAC, y no acepta más de un jugador.
Los sensores Android se leen sin plugins externos con MethodChannel/EventChannel,
se rotan al paisaje actual y convierten a g y grados/segundo. La marca de tiempo
de movimiento solo avanza con nuevas muestras de acelerómetro.

El PIN controla el acceso local; el transporte no usa TLS. No expongas el
receptor a internet. No hay telemetría ni servicios en la nube.

Referencias utilizadas: [protocolo DSU](https://v1993.github.io/cemuhook-protocol/),
[implementación DSU de Cemu](https://github.com/cemu-project/Cemu/blob/main/src/input/api/DSU/DSUController.cpp),
[sensores Android](https://developer.android.com/develop/sensors-and-location/sensors/sensors_overview),
[ADB](https://developer.android.com/tools/adb).
