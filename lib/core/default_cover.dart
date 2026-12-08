import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../app/theme.dart';
import '../widgets/app_logo.dart';

/// Carátula por defecto (el logo: la nota sobre el degradado azul) para la notificación y la
/// pantalla de bloqueo cuando la canción no trae la suya. Android necesita un archivo, así que
/// se dibuja una vez en PNG. Null hasta que esté lista.
String? defaultCoverPath;

/// Dibuja el PNG si aún no existe (cambiar la versión del nombre si cambia el dibujo).
Future<void> prepareDefaultCover() async {
  final dir = await getApplicationSupportDirectory();
  final file = File('${dir.path}/default_cover_v1.png');
  if (!file.existsSync()) {
    const size = 512.0;
    const rect = Rect.fromLTWH(0, 0, size, size);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, rect);
    // A sangre (sin esquinas redondeadas): Android recorta la carátula a su gusto.
    canvas.drawRect(rect, Paint()..shader = AppColors.logoGradient.createShader(rect));
    const LogoNotePainter().paint(canvas, const Size(size, size));
    final picture = recorder.endRecording();
    final image = await picture.toImage(size.toInt(), size.toInt());
    picture.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (png == null) return;
    await file.writeAsBytes(png.buffer.asUint8List(), flush: true);
  }
  defaultCoverPath = file.path;
}
