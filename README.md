# DR Music Free para Android

**Español** · [English](README.en.md)

Reproductor de música **gratis y de código abierto** para Android. Es la versión móvil de
DR Music Free para escritorio, hecha en Flutter. Busca y reproduce música de YouTube
directamente desde el celular con [yt-dlp](https://github.com/yt-dlp/yt-dlp), sin servidor y sin
anuncios.

> **Estado:** en desarrollo (fase 5 de 5). F1, F2, F3 y F4 terminadas.

La app está en **español, inglés y portugués**: usa el idioma del celular (español si el tuyo no
está) y se puede cambiar en Ajustes → Idioma.

## Funciones

| Fase | Funciones | Estado |
|---|---|---|
| F1 | Buscar y reproducir desde YouTube con yt-dlp, música en segundo plano, controles en la notificación y en la pantalla de bloqueo, botón "Actualizar YouTube (yt-dlp)" y guía de batería para Xiaomi/HyperOS | Lista |
| F2 | Favoritas, listas de reproducción, descargas (M4A/AAC, u Opus si no hay M4A), biblioteca, historial y mixes automáticos | Lista |
| F3 | Música local del celular y radio en vivo ([Radio Browser](https://www.radio-browser.info)): países por continente, "Sorpréndeme" y géneros de todo el mundo | Lista |
| F4 | Letras sincronizadas ([LRCLIB](https://lrclib.net)) que se guardan para verlas sin internet, ajuste de sincronía, "Buscar letra" a mano (corrigiendo título y artista) y modo karaoke a pantalla completa | Lista |
| Extras | Búsqueda con pestañas (canciones, artistas, listas y álbumes) y scroll infinito; reproducción automática, "Iniciar radio" y "Para ti" sin repetir lo escuchado; temporizador para dormir; copia de seguridad en un archivo; aviso de nuevas versiones | Lista |
| F5 | Diseño final, globo interactivo de la radio (tocar un lugar y oír sus emisoras), bienvenida con nombre, fondo para toda la app, carátulas para la música del celular, buscar en tu música y filtrar la biblioteca por género y orden, géneros automáticos y mixes por género, idiomas (español, inglés y portugués), APK firmado, página web y publicación | En curso |

## Plan de la F5 (publicación)

En este orden:

1. **Repositorio público en GitHub** en la organización
   [codigodan](https://github.com/codigodan) (`codigodan/dr-music-android`), con el código,
   el README y la licencia GPL-3.0. Autor de los commits: "Código Dan"
   <codigodan@users.noreply.github.com>. La app ya apunta ahí para buscar actualizaciones.
2. **GitHub Actions** que compila y firma el APK de release. El certificado de la llave de firma
   lleva solo "Código Dan" (CN=Código Dan, sin datos personales); la llave y sus contraseñas van
   en los secretos del repositorio, nunca en el código.
3. **Primer Release** con el APK `DR-Music-Free-vX.Y.Z.apk` y sus novedades. La app ya revisa
   GitHub Releases una vez al día y avisa "Hay una nueva versión".
4. **Página web en Cloudflare Pages** (gratis, dominio `.pages.dev`, sin anuncios): colores de la
   app, capturas, video o GIF del karaoke, lista de funciones, botón grande "Descargar APK" a la
   última versión, guía para instalar un APK en Android y en Xiaomi/HyperOS, aviso legal, enlaces
   al código y a facebook.com/codigodan, y la firma "Hecho con ❤️ por Código Dan".
5. **Publicación en Código Dan.**

Donaciones voluntarias y discretas: botón "Invítame un café ☕" en la página y en
Ajustes → Acerca de, con Ko-fi y una llave Bre-B tipo alias. La app es y seguirá siendo gratis.

## Para la 1.1

Las funciones de la versión 1.0 están cerradas. Las ideas nuevas se anotan aquí y llegan
después del primer lanzamiento:

- (Por ahora vacía.)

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

Las traducciones están en `lib/l10n/app_es.arb` (principal), `app_en.arb` y `app_pt.arb`.

## Tecnologías

- [Flutter](https://flutter.dev): interfaz.
- [yt-dlp](https://github.com/yt-dlp/yt-dlp) dentro de la app mediante
  [youtubedl-android](https://github.com/yausername/youtubedl-android) (incluye Python y QuickJS).
  Se puede actualizar desde Ajustes con "Actualizar YouTube (yt-dlp)".
- [just_audio](https://pub.dev/packages/just_audio) y [audio_service](https://pub.dev/packages/audio_service):
  reproducción en segundo plano.
- [Riverpod](https://riverpod.dev): estado de la app.
- [LRCLIB](https://lrclib.net): letras. [Radio Browser](https://www.radio-browser.info): emisoras de radio.
  [Deezer](https://developers.deezer.com/api) e [iTunes Search](https://performance-partners.apple.com/search-api):
  carátulas para la música que no trae la suya y el género de cada canción (sin claves).

## Aviso legal

**DR Music Free es un proyecto personal y educativo, sin fines de lucro.** No tiene anuncios,
no cobra nada y no recoge datos de los usuarios.

- Respeta los **derechos de autor** de artistas y sellos. No descargues ni distribuyas
  contenido protegido sin permiso.
- Respeta los **[Términos de servicio de YouTube](https://www.youtube.com/t/terms)**.
  Cada usuario es responsable del uso que le dé a la aplicación.
- Las letras provienen de LRCLIB y pertenecen a sus autores; solo se muestran para uso personal.
- Este proyecto no está afiliado, patrocinado ni respaldado por YouTube ni Google.
- Solo trabaja con YouTube, con la música local del celular y con emisoras de radio públicas
  (Radio Browser). No descarga de otros servicios de streaming.

## Licencia

© 2026 Código Dan. Distribuido bajo la licencia
[GNU General Public License v3.0](LICENSE) (GPL-3.0), porque usa youtubedl-android, que es GPL-3.0.
Puedes usar, estudiar, modificar y compartir este programa, siempre que las versiones que
distribuyas sigan siendo GPL-3.0 e incluyan su código fuente.
