package com.drmusic.free

import android.app.Activity
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Log
import com.yausername.ffmpeg.FFmpeg
import java.io.File
import java.util.concurrent.TimeUnit

/**
 * Guarda carátulas dentro de los archivos de música del celular con FFmpeg, para que se
 * vean también en otros reproductores. Android pide permiso una vez para todo el lote
 * (MediaStore.createWriteRequest); si el usuario dice que no, no se toca nada.
 */
class CoverEmbedder(private val context: Context) {

    /** Petición de permiso para modificar [uris] (Android 11+), o null si no hace falta. */
    fun writeRequest(uris: List<Uri>): android.app.PendingIntent? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            MediaStore.createWriteRequest(context.contentResolver, uris)
        } else {
            null
        }

    /** Incrusta cada carátula. Devuelve cuántas salieron bien y las que fallaron con su motivo. */
    fun embed(items: List<Map<String, String>>): Map<String, Any> {
        FFmpeg.getInstance().init(context.applicationContext)
        val work = File(context.cacheDir, "embed").apply { mkdirs() }
        var ok = 0
        val failed = mutableListOf<Map<String, String>>()
        for (item in items) {
            val uri = Uri.parse(item["uri"]!!)
            val cover = File(item["cover"]!!)
            try {
                val (name, path) = info(uri)
                val ext = name.substringAfterLast('.', "").lowercase()
                if (ext !in SUPPORTED) throw IllegalStateException("formato .$ext no admite carátula")
                val input = File(work, "in.$ext")
                val output = File(work, "out.$ext")
                output.delete()
                context.contentResolver.openInputStream(uri)!!.use { i -> input.outputStream().use { i.copyTo(it) } }
                run(ffmpegArgs(input, cover, output, ext))
                if (!output.exists() || output.length() < input.length() / 2) {
                    throw IllegalStateException("FFmpeg no generó el archivo")
                }
                context.contentResolver.openOutputStream(uri, "wt")!!.use { o -> output.inputStream().use { it.copyTo(o) } }
                input.delete()
                output.delete()
                // La carátula guardada en caché ("sin carátula") ya no vale.
                val id = uri.lastPathSegment
                File(File(context.cacheDir, "local_art"), "$id.none").delete()
                File(File(context.cacheDir, "local_art"), "$id.jpg").delete()
                if (path != null) MediaScannerConnection.scanFile(context, arrayOf(path), null, null)
                ok++
            } catch (e: Exception) {
                Log.w("DRCOVER", "no se pudo guardar en $uri: $e")
                failed += mapOf("uri" to uri.toString(), "error" to (e.message ?: e.toString()))
            }
        }
        return mapOf("ok" to ok, "failed" to failed)
    }

    private fun info(uri: Uri): Pair<String, String?> {
        @Suppress("DEPRECATION")
        val cols = arrayOf(MediaStore.MediaColumns.DISPLAY_NAME, MediaStore.MediaColumns.DATA)
        context.contentResolver.query(uri, cols, null, null, null)?.use { c ->
            if (c.moveToFirst()) return (c.getString(0) ?: "") to c.getString(1)
        }
        throw IllegalStateException("no se encontró el archivo")
    }

    private fun ffmpegArgs(input: File, cover: File, output: File, ext: String): List<String> {
        val args = mutableListOf(
            "-y", "-i", input.path, "-i", cover.path,
            "-map", "0:a", "-map", "1:0",
            "-c:a", "copy", "-c:v", "mjpeg",
            // Cuadrada, recortada al centro (las miniaturas de YouTube son 16:9).
            "-vf", "crop=min(iw\\,ih):min(iw\\,ih),scale=600:600",
            "-disposition:v", "attached_pic",
            "-metadata:s:v", "title=Album cover", "-metadata:s:v", "comment=Cover (front)",
        )
        if (ext == "mp3") args += listOf("-id3v2_version", "3")
        args += output.path
        return args
    }

    private fun run(args: List<String>) {
        val bin = File(context.applicationInfo.nativeLibraryDir, "libffmpeg.so")
        val packages = File(context.noBackupFilesDir, "youtubedl-android/packages")
        val pb = ProcessBuilder(listOf(bin.path) + args).redirectErrorStream(true)
        pb.environment()["LD_LIBRARY_PATH"] =
            "${packages.path}/python/usr/lib:${packages.path}/ffmpeg/usr/lib"
        val p = pb.start()
        val log = p.inputStream.bufferedReader().readText()
        if (!p.waitFor(180, TimeUnit.SECONDS)) {
            p.destroy()
            throw IllegalStateException("FFmpeg tardó demasiado")
        }
        if (p.exitValue() != 0) throw IllegalStateException("FFmpeg: ${log.takeLast(300)}")
    }

    private companion object {
        val SUPPORTED = setOf("mp3", "m4a", "mp4", "flac")
    }
}
