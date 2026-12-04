package com.in4up.cabin

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Bundle

/** One consent per capture. This activity must be opened while the app is visible. */
class CabinCaptureRequestActivity : Activity() {
    companion object {
        private const val REQUEST_CAPTURE = 0x6C11
        fun newIntent(context: Context, requestId: Long, overlay: Boolean): Intent =
            Intent(context, CabinCaptureRequestActivity::class.java).apply {
                putExtra(CabinSystemAudioService.EXTRA_REQUEST_ID, requestId)
                putExtra(CabinSystemAudioService.EXTRA_OVERLAY, overlay)
            }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // A recreated Activity is still waiting for the original result.
        if (savedInstanceState != null) return
        val requestId = intent.getLongExtra(CabinSystemAudioService.EXTRA_REQUEST_ID, -1)
        if (!CabinSystemAudioService.isCurrent(requestId)) { finish(); return }
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Dart sống thì vẫn báo lỗi về Dart; Dart chết thì kết thúc lặng lẽ.
            CabinSystemAudioService.listener?.onError("unavailable")
            finish()
            return
        }
        // CABIN-BG-RESUME-001 — listener == null là TRẠNG THÁI HỒI SINH chuẩn
        // (Dart chết, user bấm thông báo «Tiếp tục thu âm»): vẫn xin consent
        // bình thường; service sẽ chạy headless (PCM→WAV) chờ Dart nhận lại.
        try {
            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            @Suppress("DEPRECATION")
            startActivityForResult(manager.createScreenCaptureIntent(), REQUEST_CAPTURE)
        } catch (_: Exception) {
            CabinSystemAudioService.listener?.onError("consent_unavailable")
            finish()
        }
    }

    @Deprecated("MediaProjection consent uses the Activity result API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_CAPTURE) return
        val requestId = intent.getLongExtra(CabinSystemAudioService.EXTRA_REQUEST_ID, -1)
        if (!CabinSystemAudioService.isCurrent(requestId)) { finish(); return }
        if (resultCode != RESULT_OK || data == null) {
            CabinSystemAudioService.listener?.onError("consent_denied")
            finish()
            return
        }
        try {
            val service = Intent(this, CabinSystemAudioService::class.java).apply {
                action = CabinSystemAudioService.ACTION_START
                putExtra(CabinSystemAudioService.EXTRA_RESULT_CODE, resultCode)
                putExtra(CabinSystemAudioService.EXTRA_RESULT_DATA, data)
                putExtra(CabinSystemAudioService.EXTRA_REQUEST_ID, requestId)
                putExtra(CabinSystemAudioService.EXTRA_OVERLAY,
                    intent.getBooleanExtra(CabinSystemAudioService.EXTRA_OVERLAY, false))
                // CABIN-BG-RESUME-001 — Dart chết ⇒ listener null ⇒ thu ngầm
                // (PCM→WAV chờ Dart nhận lại). Dart sống ⇒ thu thường.
                putExtra(CabinSystemAudioService.EXTRA_HEADLESS,
                    CabinSystemAudioService.listener == null)
                // Consent mới luôn thay thế capture headless đang chạy
                // (teardown nhưng GIỮ file WAV đã thu).
                putExtra(CabinSystemAudioService.EXTRA_TAKEOVER, true)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(service)
            else startService(service)
        } catch (_: Exception) {
            CabinSystemAudioService.listener?.onError("service_unavailable")
        }
        finish()
    }
}
