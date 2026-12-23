package com.example.example

import android.content.ContentUris
import android.graphics.Bitmap
import android.graphics.ImageDecoder
import android.media.ThumbnailUtils
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Process
import android.provider.MediaStore
import android.util.Size
import androidx.annotation.RequiresApi
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.ceil

class MainActivity : FlutterActivity() {
    private val threads = mutableListOf<ExecutorService>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Drawing the list matters more than loading photos, and the photos on
        // screen matter more than those prepared ahead.
        val onScreen = newThreads(count = 4, priority = 5)
        val ahead = newThreads(count = 3, priority = 9)
        val mainThread = Handler(Looper.getMainLooper())
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "example/thumbnails")
            .setMethodCallHandler { call, result ->
                fun answer(threads: ExecutorService, work: () -> Any?) = threads.execute {
                    val value = work()
                    mainThread.post { result.success(value) }
                }
                val side = call.argument<Int>("side") ?: 0
                when (call.method) {
                    "load" -> answer(onScreen) {
                        loadThumbnail(call.argument("id")!!, side)
                    }
                    "loadAll" -> answer(ahead) {
                        call.argument<List<String>>("ids")!!.map { loadThumbnail(it, side) }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        threads.forEach { it.shutdownNow() }
        threads.clear()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun newThreads(count: Int, priority: Int): ExecutorService =
        Executors.newFixedThreadPool(count) { task ->
            Thread {
                Process.setThreadPriority(priority)
                task.run()
            }
        }.also { threads += it }

    /** A square thumbnail, `side` pixels wide, or null if there is none. */
    private fun loadThumbnail(id: String, side: Int): ByteArray? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        return runCatching {
            val uri = ContentUris.withAppendedId(
                MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                id.toLong(),
            )
            // Android already keeps a thumbnail of this size, which is several times
            // faster to read than the photo.
            var bitmap = contentResolver.loadThumbnail(uri, Size(512, 512), null)
            if (minOf(bitmap.width, bitmap.height) < side) {
                // That of a long screenshot is too narrow to look sharp.
                bitmap.recycle()
                bitmap = decodePhoto(uri, side)
            }
            val square = ThumbnailUtils.extractThumbnail(
                bitmap,
                side,
                side,
                ThumbnailUtils.OPTIONS_RECYCLE_INPUT,
            )
            ByteArrayOutputStream().use {
                square.compress(Bitmap.CompressFormat.JPEG, 88, it)
                square.recycle()
                it.toByteArray()
            }
        }.getOrNull()
    }

    @RequiresApi(Build.VERSION_CODES.P)
    private fun decodePhoto(uri: Uri, side: Int): Bitmap =
        ImageDecoder.decodeBitmap(
            ImageDecoder.createSource(contentResolver, uri),
        ) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            val scale = side.toFloat() / minOf(info.size.width, info.size.height)
            if (scale < 1) {
                decoder.setTargetSize(
                    ceil(info.size.width * scale).toInt(),
                    ceil(info.size.height * scale).toInt(),
                )
            }
        }
}
