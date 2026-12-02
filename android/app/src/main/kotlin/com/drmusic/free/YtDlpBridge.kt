package com.drmusic.free

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Puente entre Flutter y yt-dlp (vía youtubedl-android).
 *
 * Usa yt-dlp tal como viene: solo arma la línea de comandos con opciones
 * documentadas de yt-dlp y devuelve su salida JSON a Dart.
 */
class YtDlpBridge(private val context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val executor = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "drmusic/ytdlp")
    private val progressChannel = EventChannel(messenger, "drmusic/ytdlp/progress")
    private var progressSink: EventChannel.EventSink? = null

    /** Caché de yt-dlp (--cache-dir): guarda el reproductor de YouTube ya procesado. */
    private val cacheDir: File by lazy { File(context.cacheDir, "yt-dlp").apply { mkdirs() } }

    @Volatile private var initialized = false

    /**
     * Mantiene el procesador despierto mientras yt-dlp trabaja: con la pantalla
     * apagada, Android puede dormir la CPU a mitad de una búsqueda o resolución.
     */
    private val wakeLock: PowerManager.WakeLock by lazy {
        context.getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "DRMusic:ytdlp")
            .apply { setReferenceCounted(true) }
    }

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

    private fun YoutubeDLRequest.common(call: MethodCall): YoutubeDLRequest {
        if (call.argument<Boolean>("cache") != false) addOption("--cache-dir", cacheDir.absolutePath)
        addOption("--no-warnings")
        call.argument<List<String>>("extra")?.let { extra ->
            var i = 0
            while (i < extra.size) {
                val name = extra[i]
                val value = extra.getOrNull(i + 1)
                if (value != null && !value.startsWith("--")) {
                    addOption(name, value); i += 2
                } else {
                    addOption(name); i += 1
                }
            }
        }
        return this
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        executor.execute {
            // Máximo 10 min por si yt-dlp se queda colgado.
            wakeLock.acquire(10 * 60 * 1000L)
            try {
                val value: Any? = when (call.method) {
                    "init", "version" -> {
                        ensureInit(); YoutubeDL.getInstance().versionName(context)
                    }
                    "search" -> {
                        ensureInit()
                        val query = call.argument<String>("query")!!
                        val limit = call.argument<Int>("limit") ?: 20
                        val req = YoutubeDLRequest("ytsearch$limit:$query").common(call)
                        req.addOption("--flat-playlist")
                        req.addOption("--dump-single-json")
                        YoutubeDL.getInstance().execute(req).out
                    }
                    "resolve" -> {
                        ensureInit()
                        val id = call.argument<String>("id")!!
                        val req = YoutubeDLRequest("https://www.youtube.com/watch?v=$id").common(call)
                        req.addOption("-f", audioFormat)
                        req.addOption("--dump-single-json")
                        req.addOption("--no-playlist")
                        YoutubeDL.getInstance().execute(req, "resolve_$id").out
                    }
                    "resolveVerbose" -> {
                        // Solo para medir: escribe en logcat cada línea de yt-dlp -v con su hora.
                        ensureInit()
                        val ids = call.argument<List<String>>("ids")!!
                        val id = ids.first()
                        val req = YoutubeDLRequest(ids.map { "https://www.youtube.com/watch?v=$it" }).common(call)
                        req.addOption("-f", audioFormat)
                        req.addOption("-v")
                        req.addOption("--simulate")
                        req.addOption("--no-playlist")
                        val t0 = System.currentTimeMillis()
                        val resp = YoutubeDL.getInstance().execute(req, "verbose_$id", true) { _, _, line ->
                            android.util.Log.i("DRVERBOSE", "+${System.currentTimeMillis() - t0} ms  $line")
                        }
                        android.util.Log.i("DRVERBOSE", "+${System.currentTimeMillis() - t0} ms  FIN (exit ${resp.exitCode})")
                        resp.out
                    }
                    "pythonStartup" -> {
                        // Solo para medir: cuánto tarda en arrancar Python + yt-dlp sin red.
                        ensureInit()
                        val req = YoutubeDLRequest(emptyList())
                        req.addOption("--version")
                        YoutubeDL.getInstance().execute(req).out.trim()
                    }
                    "download" -> {
                        ensureInit()
                        val id = call.argument<String>("id")!!
                        val dir = call.argument<String>("dir")!!
                        val req = YoutubeDLRequest("https://www.youtube.com/watch?v=$id").common(call)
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
                        // Un yt-dlp nuevo puede traer otro procesamiento del reproductor.
                        cacheDir.deleteRecursively(); cacheDir.mkdirs()
                        mapOf(
                            "status" to (status?.name ?: "ERROR"),
                            "version" to YoutubeDL.getInstance().versionName(context)
                        )
                    }
                    "cancel" -> {
                        YoutubeDL.getInstance().destroyProcessById(call.argument<String>("processId")!!)
                    }
                    else -> {
                        main.post { result.notImplemented() }
                        return@execute
                    }
                }
                main.post { result.success(value) }
            } catch (e: Throwable) {
                main.post { result.error("YTDLP", e.message ?: e.toString(), null) }
            } finally {
                if (wakeLock.isHeld) wakeLock.release()
            }
        }
    }
}
