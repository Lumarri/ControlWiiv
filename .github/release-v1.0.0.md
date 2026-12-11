# ControlWiiv 1.0.0

Tu celular Android como mando para Cemu, con dos palancas, 17 botones,
multitactil y sensores de movimiento a traves de DSU.

## Descargas

- **ControlWiiv.apk**: app para Android ARM64, API 24 o superior.
- **ControlWiiv-Receptor.exe**: receptor para Windows x64; no necesita Python instalado.
- **ControlWiiv-1.0.0.zip**: paquete completo con APK, receptor y asistentes USB/hotspot.
- **SHA256SUMS.txt**: sumas de verificacion de las tres descargas.

Abre el receptor en Windows y usa el PIN en la app. Por Wi-Fi, conecta la PC al
hotspot del celular. Por cable, ejecuta `Conectar-USB.cmd` con Depuracion USB
activada. En Cemu usa Wii U GamePad y DSUController en `127.0.0.1:26760`.

## Verificacion

Conexion real Android -> USB -> Windows -> DSU probada en Moto G24 Power:
17 botones, ambas palancas, cuatro dedos simultaneos, datos de sensores y
liberacion de controles al desconectar. Tambien pasan 8 pruebas Flutter y
9 pruebas Python del receptor.

## Limites de esta version

No incluye Bluetooth directo, transmision de pantalla ni rumble desde el juego.
La vibracion es respuesta tactil local. No se ejecuto una partida de Breath of
the Wild ni se verifico un hotspot fisico durante las pruebas.

La compilacion Android usa una firma de desarrollo para instalacion local.

Consulta el README y la guia del repositorio para mapear los botones en Cemu.
