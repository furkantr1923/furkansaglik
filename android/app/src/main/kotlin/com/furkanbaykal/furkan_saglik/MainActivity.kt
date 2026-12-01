package com.furkanbaykal.furkan_saglik

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * FURKAN SAĞLIK MERKEZİ — Android giriş noktası.
 * "furkansaglik/phone" kanalı: CALL_PHONE izni verilmişse doğrudan arama başlatır
 * (yalnızca kullanıcı 112 butonuna basıp 3 sn geri sayımı iptal etmediğinde çağrılır).
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "furkansaglik/phone").setMethodCallHandler { call, result ->
            if (call.method == "call") {
                val number = call.argument<String>("number")
                if (number.isNullOrBlank() || !number.matches(Regex("^[0-9+]{3,15}$"))) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                if (ContextCompat.checkSelfPermission(this, Manifest.permission.CALL_PHONE) != PackageManager.PERMISSION_GRANTED) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                try {
                    val intent = Intent(Intent.ACTION_CALL, Uri.parse("tel:$number"))
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(true)
                } catch (e: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
