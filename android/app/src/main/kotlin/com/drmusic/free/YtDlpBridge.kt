package com.drmusic.free

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Puente entre Flutter y yt-dlp (vía youtubedl-android).
 *
 * Usa yt-dlp tal como viene: solo arma la línea de comandos y devuelve su salida
 * JSON a Dart. Toda la lógica de YouTube la resuelve yt-dlp.
 */
class YtDlpBridge(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val executor = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "drmusic/ytdlp")
    private val progressChannel = EventChannel(messenger, "drmusic/ytdlp/progress")
    private var progressSink: EventChannel.EventSink? = null

    @Volatile private var initialized = false

    init {
        channel.setMethodCallHandler(this)
        progressChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                progressSink = events
            }

            override fun onCancel(arguments: Any?) {
                progressSink = null
            }
        })
    }

    private fun ensureInit() {
        if (initialized) return
        synchronized(this) {
            if (!initialized) {
                YoutubeDL.getInstance().init(context.applicationContext)
                initialized = true
            }
        }
    }

    /** Formato de audio: M4A (AAC) si existe; si no, el mejor audio (Opus). */
    private val audioFormat = "bestaudio[ext=m4a]/bestaudio"

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        executor.execute {
            try {
                val value: Any? = when (call.method) {
                    "init" -> {
                        ensureInit(); YoutubeDL.getInstance().versionName(context)
                    }
                    "version" -> {
                        ensureInit(); YoutubeDL.getInstance().versionName(context)
                    }
                    "search" -> {
                        ensureInit()
                        val query = call.argument<String>("query")!!
                        val limit = call.argument<Int>("limit") ?: 20
                        val req = YoutubeDLRequest("ytsearch$limit:$query")
                        req.addOption("--flat-playlist")
                        req.addOption("--dump-single-json")
                        req.addOption("--no-warnings")
                        YoutubeDL.getInstance().execute(req).out
                    }
                    "resolve" -> {
                        ensureInit()
                        val id = call.argument<String>("id")!!
                        val req = YoutubeDLRequest("https://www.youtube.com/watch?v=$id")
                        req.addOption("-f", audioFormat)
                        req.addOption("--dump-single-json")
                        req.addOption("--no-playlist")
                        YoutubeDL.getInstance().execute(req).out
                    }
                    "download" -> {
                        ensureInit()
                        val id = call.argument<String>("id")!!
                        val dir = call.argument<String>("dir")!!
                        val req = YoutubeDLRequest("https://www.youtube.com/watch?v=$id")
                        req.addOption("-f", audioFormat)
                        req.addOption("--no-playlist")
                        req.addOption("--no-mtime")
                        req.addOption("-o", "$dir/%(title).150B [%(id)s].%(ext)s")
                        req.addOption("--print", "after_move:filepath")
                        YoutubeDL.getInstance().execute(req, "dl_$id") { progress, eta, _ ->
                            main.post {
                                progressSink?.success(
                                    mapOf("id" to id, "progress" to progress.toDouble(), "eta" to eta)
                                )
                            }
                        }.out.trim().lines().lastOrNull { it.isNotBlank() }
                    }
                    "update" -> {
                        ensureInit()
                        val status = YoutubeDL.getInstance()
                            .updateYoutubeDL(context, YoutubeDL.UpdateChannel.STABLE)
                        mapOf(
                            "status" to (status?.name ?: "ERROR"),
                            "version" to YoutubeDL.getInstance().versionName(context)
                        )
                    }
                    else -> {
                        main.post { result.notImplemented() }
                        return@execute
                    }
                }
                main.post { result.success(value) }
            } catch (e: Throwable) {
                main.post { result.error("YTDLP", e.message ?: e.toString(), null) }
            }
        }
    }
}
