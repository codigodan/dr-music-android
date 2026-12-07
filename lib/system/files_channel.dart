import 'package:flutter/services.dart';

/// Guardar y abrir archivos de texto con el selector de Android (FilesBridge.kt).
class FilesChannel {
  static const _ch = MethodChannel('drmusic/files');

  /// Guarda [text] donde elija el usuario. Devuelve el nombre del archivo o null si canceló.
  static Future<String?> saveText(String name, String text, {String mime = 'application/json'}) =>
      _ch.invokeMethod<String>('saveText', {'name': name, 'text': text, 'mime': mime});

  /// Texto del archivo que elija el usuario, o null si canceló.
  static Future<String?> openText() => _ch.invokeMethod<String>('openText');
}
