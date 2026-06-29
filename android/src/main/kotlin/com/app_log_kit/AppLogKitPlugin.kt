package com.app_log_kit

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class AppLogKitPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var applicationContext: Context? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        applicationContext = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "app_log_kit")
        channel?.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        applicationContext = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "installAndroidCollectors") {
            result.notImplemented()
            return
        }

        val context = applicationContext
        if (context == null) {
            result.error("no_context", "Application context is not available.", null)
            return
        }

        AppLogAndroidCollector.install(
            context = context,
            collectNativeCrashes = call.argument<Boolean>("collectNativeCrashes") == true,
            collectProcessExits = call.argument<Boolean>("collectProcessExits") == true,
        )
        result.success(null)
    }
}
