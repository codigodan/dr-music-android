# DR Music Free para Android

Reproductor de música **gratis y de código abierto** para Android. Es la versión móvil de
DR Music Free para escritorio, hecha en Flutter. Busca y reproduce música de YouTube
directamente desde el celular, sin servidor y sin anuncios.

> **Estado:** en desarrollo (fase 1 de 5).

## Funciones

| Fase | Funciones | Estado |
|---|---|---|
| F1 | Buscar en YouTube y reproducir con música en segundo plano; controles en la notificación y en la pantalla de bloqueo; cola, aleatorio y repetir | En curso |
| F2 | Biblioteca, listas de reproducción, favoritas, historial y mixes automáticos | Pendiente |
| F3 | Descargas (M4A/AAC, u Opus si no hay M4A) y música local del celular | Pendiente |
| F4 | Letras sincronizadas (LRCLIB) y modo karaoke | Pendiente |
| F5 | Diseño final, bienvenida con nombre, fondos personalizados y APK firmado | Pendiente |

## Instalación

El APK se publica en la sección **Releases** de este repositorio (no está en Play Store).
Descarga `DR-Music-Free-vX.Y.Z.apk`, ábrelo en el celular y permite la instalación desde
esa fuente cuando Android lo pida.

## Compilar desde el código

Requisitos: Flutter estable (3.50 o superior), Android SDK y JDK 17 o superior.

```bash
flutter pub get
flutter run            # en un celular conectado por USB
flutter build apk      # APK de prueba
```

## Tecnologías

Flutter · [youtube_explode_dart](https://pub.dev/packages/youtube_explode_dart) ·
[just_audio](https://pub.dev/packages/just_audio) ·
[audio_service](https://pub.dev/packages/audio_service) ·
[Riverpod](https://riverpod.dev) · [LRCLIB](https://lrclib.net) (letras)

## Aviso legal

**DR Music Free es un proyecto personal y educativo, sin fines de lucro.** No tiene anuncios,
no cobra nada y no recoge datos de los usuarios.

- Respeta los **derechos de autor** de artistas y sellos. No descargues ni distribuyas
  contenido protegido sin permiso.
- Respeta los **[Términos de servicio de YouTube](https://www.youtube.com/t/terms)**.
  Cada usuario es responsable del uso que le dé a la aplicación.
- Las letras provienen de LRCLIB y pertenecen a sus autores; solo se muestran para uso personal.
- Este proyecto no está afiliado, patrocinado ni respaldado por YouTube ni Google.
- Solo trabaja con YouTube y con la música local del celular. No admite otros servicios de
  streaming.

## Licencia

[MIT](LICENSE) © 2026 Código Dan
