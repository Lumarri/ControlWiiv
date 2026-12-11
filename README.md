<div align="center">

<img src="docs/assets/banner.svg" width="100%" alt="ControlWiiv: tu celular, tu mando para Cemu" />

<br />

![Flutter](https://img.shields.io/badge/Flutter-3.47.7-71e1d1?style=flat-square&labelColor=17232d)
![Android](https://img.shields.io/badge/Android-ARM64%20%C2%B7%20API%2024%2B-71e1d1?style=flat-square&labelColor=17232d)
![Windows](https://img.shields.io/badge/Windows-Receptor%20x64-a4d5f2?style=flat-square&labelColor=17232d)
![DSU](https://img.shields.io/badge/DSU-v1001-d5c598?style=flat-square&labelColor=17232d)
![Version](https://img.shields.io/badge/Versi%C3%B3n-1.0.0-71e1d1?style=flat-square&labelColor=17232d)

**Juega en la PC. Lleva los controles en el celular.**

Mando Android hecho en Flutter para Cemu, pensado para Breath of the Wild.
Dos palancas, controles multitáctiles y giroscopio por hotspot o cable USB.

[**Descargar v1.0.0**](https://github.com/Lumarri/ControlWiiv/releases/tag/v1.0.0)
&nbsp; · &nbsp; [Capturas](#capturas)
&nbsp; · &nbsp; [Empezar](#empezar)
&nbsp; · &nbsp; [Guía completa](docs/GUIA.md)
&nbsp; · &nbsp; [Desarrollo](#desarrollo)

</div>

## El mando

<img src="docs/screenshots/controller-android.png" width="100%" alt="Captura real del mando ControlWiiv en Android, con palancas, cruceta, botones y calibración de movimiento" />

<p align="center"><sub>Captura real de la app en un Moto G24 Power. El juego se muestra en la PC.</sub></p>

| Tus controles | Lo que puedes hacer |
| --- | --- |
| **17 botones + dos palancas** | A/B/X/Y, L/R/ZL/ZR, cruceta, +/−, L3/R3 y Home. |
| **Multitáctil** | Moverte, girar la cámara y mantener varios botones a la vez. |
| **Giroscopio** | Enviar movimiento a Cemu, calibrar el sesgo y ajustar sensibilidad. Requiere sensor compatible. |
| **Hotspot o USB** | Usar el enlace local del celular y la PC sin un router. |
| **Conexión con PIN** | Vincular un celular al receptor de Windows y ver su tiempo de respuesta. |
| **Liberación automática** | Volver a controles neutrales cuando se corta la señal o pausas la app. |

## Descargar

| Archivo | Para qué sirve |
| --- | --- |
| [**ControlWiiv.apk**](https://github.com/Lumarri/ControlWiiv/releases/download/v1.0.0/ControlWiiv.apk) | Instalar el mando en Android **ARM64, API 24 o superior**. |
| [**ControlWiiv-Receptor.exe**](https://github.com/Lumarri/ControlWiiv/releases/download/v1.0.0/ControlWiiv-Receptor.exe) | Abrir el receptor en **Windows x64**, sin instalar Python. |
| [**Paquete completo ZIP**](https://github.com/Lumarri/ControlWiiv/releases/download/v1.0.0/ControlWiiv-1.0.0.zip) | APK, receptor, guía y asistentes de conexión. Recomendado para empezar. |
| [SHA256SUMS.txt](https://github.com/Lumarri/ControlWiiv/releases/download/v1.0.0/SHA256SUMS.txt) | Comprobar la integridad de las descargas. |

La APK de esta entrega está firmada para instalación local con una clave de
desarrollo. Los ejecutables se distribuyen en **Releases**; el repositorio
contiene el código fuente, la documentación y las capturas.

## Empezar

1. Descarga y descomprime el **paquete completo**. Instala `ControlWiiv.apk` en el celular.
2. Abre **`ControlWiiv-Receptor.exe` en Windows** y deja su ventana abierta.
3. Elige hotspot o USB siguiendo la tabla de abajo.
4. Pulsa **Conectar** en la app e introduce el PIN que muestra el receptor.
5. En Cemu abre **Options → Input settings**, elige **Wii U GamePad** y añade
   **DSUController** en **`127.0.0.1:26760`**. Asigna los botones, activa movimiento
   si corresponde y guarda el perfil.

### Si compartes datos móviles a la PC

**No necesitas un router.** La conexión del mando viaja por el enlace local;
puedes seguir compartiendo internet desde el celular.

| Tu conexión | Qué elegir |
| --- | --- |
| **La PC se conecta al hotspot del celular** | En la app, **Wi-Fi / hotspot**. Escribe la **IP de la PC** que muestra el receptor y el PIN. |
| **Prefieres un cable o tu PC no tiene Wi-Fi** | Activa **Depuración USB**, autoriza la PC y ejecuta **`Conectar-USB.cmd`**. Elige **Cable USB** en la app. Necesita ADB / Platform Tools. |
| **Ya compartes internet por anclaje USB** | Puedes probar la IP del adaptador USB con el modo de red. Si Android restringe ese recorrido, usa el enlace USB por ADB. |

> En la app se introduce la **IP de la computadora**. En Cemu se introduce
> **127.0.0.1**, porque el receptor y Cemu se ejecutan en la misma PC.

Consulta la [guía de conexión, mapeo y solución de problemas](docs/GUIA.md) para
configurar el firewall, identificar la IP correcta y asignar las palancas.

## Capturas

Las siguientes vistas se renderizan **desde los widgets reales de Flutter** para
documentar la interfaz. Usan capacidades de sensores simuladas, no contienen
credenciales reales y no representan una sesión conectada.

| Wi-Fi / hotspot | Cable USB |
| :---: | :---: |
| <img src="docs/screenshots/connection-wifi.png" width="100%" alt="Vista de conexión por hotspot: IP de la computadora y PIN del receptor" /> | <img src="docs/screenshots/connection-usb.png" width="100%" alt="Vista de conexión por USB: instrucciones de depuración y PIN" /> |

<details>
<summary><strong>Ver ajustes del mando</strong></summary>

<p align="center"><img src="docs/screenshots/settings.png" width="850" alt="Ajustes de giroscopio, sensibilidad, vibración y zona muerta de las palancas" /></p>

</details>

## Comprobado y pendiente

| Comprobación | Estado |
| --- | --- |
| Análisis de Flutter | Sin incidencias en la entrega inicial. |
| Pruebas de Flutter | **8 aprobadas**: conexión, multitáctil, adaptación y pausa. |
| Pruebas del receptor | **9 aprobadas**: protocolo, PIN, controles y desconexión. |
| Recorrido real Android → USB → Windows → DSU | **Verificado en Moto G24 Power / Android 14**: 17 botones, ambas palancas, cuatro dedos y sensores. |
| Receptor Windows empaquetado | Arranque, autenticación y paquetes DSU comprobados. |
| Partida de Breath of the Wild dentro de Cemu | **Pendiente de comprobar.** |
| Hotspot físico | **Pendiente de comprobar en hardware.** |

El [resultado de la prueba de dispositivo](docs/validation/device-smoke.json)
queda disponible junto al código. Esta versión no incluye Bluetooth directo,
transmisión de pantalla ni rumble enviado desde el juego; la vibración es una
respuesta táctil local a tus pulsaciones.

## Cómo funciona

```mermaid
flowchart LR
    A["Celular Android\nFlutter + sensores"] -->|"Hotspot o USB por ADB\nTCP 26761 + PIN"| B["Receptor Windows\nPython / ejecutable"]
    B -->|"DSU v1001\nUDP 127.0.0.1:26760"| C["Cemu\nWii U GamePad"]
```

La app envía el estado completo aproximadamente a 60 Hz. El receptor lo convierte
al protocolo DSU, por lo que no hay que instalar un mando virtual XInput.
El proyecto no usa cuentas, telemetría ni servicios en la nube para jugar.

## Desarrollo

**Stack:** Flutter 3.47.7 · Dart 3.13.5 · Android/Kotlin · Python 3.10+.

```sh
git clone https://github.com/Lumarri/ControlWiiv.git
cd ControlWiiv
flutter pub get
flutter analyze
flutter test
python -m unittest receiver.test_receiver -v
```

Ejecuta esos comandos secuencialmente. La [guía técnica](docs/GUIA.md#compilar-y-probar)
explica cómo compilar la APK, empaquetar el receptor y repetir la prueba por USB.

```text
lib/                 App Flutter, controles y conexión
android/             Sensores y preferencias nativas en Kotlin
receiver/            Receptor TCP y servidor DSU para Cemu
scripts/             Asistentes de Windows: receptor, USB y hotspot
test/                Pruebas de Flutter
integration_test/    Prueba con un teléfono Android real
tools/               Empaquetado, verificación y render de capturas
docs/                Guía, imágenes y evidencia de validación
```

¿Quieres mejorar el proyecto? Consulta [CONTRIBUTING.md](CONTRIBUTING.md) o
[abre una propuesta](https://github.com/Lumarri/ControlWiiv/issues/new/choose).

<div align="center">

---

**ControlWiiv** · Tu aventura, en tus manos.

[Volver arriba](#readme)

</div>
