package com.in4up.collection

import android.graphics.BitmapFactory
import android.os.Handler
import android.os.Looper
import com.google.android.gms.common.moduleinstall.ModuleInstall
import com.google.android.gms.common.moduleinstall.ModuleInstallRequest
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Optional Play-services model; image pixels never leave this process here. */
class AroundMeVisionPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var modules: com.google.android.gms.common.moduleinstall.ModuleInstallClient
    private var labeler: com.google.mlkit.vision.label.ImageLabeler? = null
    private var attached = false
    private var busy = false
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        attached = true
        modules = ModuleInstall.getClient(binding.applicationContext)
        channel = MethodChannel(binding.binaryMessenger, "in4up/around_me_vision")
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        // Do not initialize a vision client on app launch or for API/manual users.
        val engine = labeler ?: ImageLabeling.getClient(ImageLabelerOptions.DEFAULT_OPTIONS)
            .also { labeler = it }
        when (call.method) {
            "available" -> modules.areModulesAvailable(engine)
                .addOnSuccessListener { if (attached) result.success(it.areModulesAvailable()) }
                .addOnFailureListener { if (attached) result.error("unavailable", "Play services unavailable", null) }
            "install" -> {
                // Only called after explicit user consent to the model download.
                val request = ModuleInstallRequest.newBuilder().addApi(engine).build()
                modules.installModules(request)
                    .addOnSuccessListener { if (attached) result.success(true) }
                    .addOnFailureListener { if (attached) result.error("download", "Model download failed", null) }
            }
            "label" -> {
                val bytes = call.arguments as? ByteArray
                if (bytes == null || bytes.isEmpty() || bytes.size > 3 * 1024 * 1024 || busy) {
                    result.error("invalid", "Invalid image or busy", null)
                    return
                }
                busy = true
                // Check first: an inference call must not implicitly download a model.
                modules.areModulesAvailable(engine).addOnSuccessListener { availability ->
                    if (!attached) { busy = false; return@addOnSuccessListener }
                    if (!availability.areModulesAvailable()) {
                        busy = false
                        if (attached) result.error("missing", "Download the model first", null)
                    } else worker.execute {
                        val bitmap = try {
                            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
                            if (bounds.outWidth !in 1..1024 || bounds.outHeight !in 1..1024) null
                            else BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                        } catch (_: Exception) { null }
                        main.post {
                            if (!attached || bitmap == null) {
                                busy = false
                                bitmap?.recycle()
                                if (attached) result.error("invalid", "Invalid image", null)
                            } else {
                                engine.process(InputImage.fromBitmap(bitmap, 0))
                                    .addOnSuccessListener { labels ->
                                        if (attached) result.success(labels.sortedByDescending { it.confidence }
                                            .filter { it.confidence >= 0.65f }.take(5)
                                            .map { mapOf("word" to it.text, "score" to it.confidence.toDouble()) })
                                    }
                                    .addOnFailureListener { if (attached) result.error("inference", "Recognition failed", null) }
                                    .addOnCompleteListener { bitmap.recycle(); busy = false }
                            }
                        }
                    }
                }.addOnFailureListener {
                    busy = false
                    if (attached) result.error("unavailable", "Play services unavailable", null)
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        attached = false
        channel.setMethodCallHandler(null)
        labeler?.close()
        labeler = null
        worker.shutdown()
    }
}
