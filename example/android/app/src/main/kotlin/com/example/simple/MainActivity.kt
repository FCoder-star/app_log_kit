package com.example.simple

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "app_log_kit_simple",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "throwIndexOutOfBounds" -> {
                    val values = listOf("first")
                    values[3]
                    result.success(null)
                }

                "throwNullPointer" -> {
                    val value: String? = null
                    value!!.length
                    result.success(null)
                }

                "throwOutOfMemory" -> {
                    throw OutOfMemoryError("Simple simulated Android OOM")
                }

                else -> result.notImplemented()
            }
        }
    }
}
