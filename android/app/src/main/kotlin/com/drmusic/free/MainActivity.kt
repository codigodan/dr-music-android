package com.drmusic.free

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

// AudioServiceActivity permite que el reproductor siga sonando en segundo plano
// y se controle desde la notificación y la pantalla de bloqueo.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        YtDlpBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        SystemBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        LocalMusicBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
    }
}
