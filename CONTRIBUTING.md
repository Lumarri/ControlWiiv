# Contribuir a ControlWiiv

Las mejoras de conexión, accesibilidad y compatibilidad con otros teléfonos son
bienvenidas. Describe el comportamiento que quieres cambiar antes de abrir un PR.

## Preparar el entorno

Necesitas Flutter 3.47.7 / Dart 3.13.5 o una versión compatible, Android SDK, JDK
y Python 3.10 o superior. El receptor no tiene dependencias de ejecución de pip.

```sh
flutter pub get
flutter analyze
flutter test
python -m unittest receiver.test_receiver -v
```

Ejecuta los comandos de Flutter de forma secuencial; consulta la advertencia de
compilación de la [guía](docs/GUIA.md#compilar-y-probar).

## Capturas y documentación

La captura principal se tomó en un Moto G24 Power. Las vistas de conexión y
ajustes se renderizan desde los widgets reales de Flutter, con los sensores
simulados y sin abrir conexiones:

```sh
flutter test tools/capture_ui_test.dart --dart-define=FLUTTER_SDK=/ruta/al/flutter
```

El comando actualiza `docs/screenshots/connection-wifi.png`, `connection-usb.png`
y `settings.png`. Revisa las imágenes antes de subirlas y conserva en el README
la distinción entre captura de dispositivo y render de interfaz.

## Antes de abrir un PR

- Explica el problema, el cambio y cómo lo comprobaste.
- No subas claves de firma, PIN de sesiones reales, archivos `.env`, cachés ni
  logs con direcciones de red personales.
- Para cambios de transporte, comprueba que los botones se liberan al cortar
  la conexión y que no se pierde el control multitáctil.
- Si pruebas en hardware, indica teléfono, versión de Android, modo de conexión
  y versión de Cemu. No marques como verificada una partida que no ejecutaste.
- Si solo cambias documentación, revisa enlaces, imágenes y comandos.
