package com.app_log_kit

import android.app.ActivityManager
import android.app.ApplicationExitInfo
import android.content.Context
import android.os.Build
import android.os.Process
import android.util.Log
import io.flutter.util.PathUtils
import java.io.File
import java.io.FileOutputStream
import java.io.PrintWriter
import java.io.StringWriter
import java.util.UUID
import kotlin.system.exitProcess

internal object AppLogAndroidCollector {
    private const val MAX_FILES = 200
    private const val EMERGENCY_BUFFER_SIZE = 128 * 1024

    @Volatile
    private var installed = false

    @Volatile
    private var emergencyBuffer: ByteArray? = ByteArray(EMERGENCY_BUFFER_SIZE)

    fun install(
        context: Context,
        collectNativeCrashes: Boolean,
        collectProcessExits: Boolean,
    ) {
        val appContext = context.applicationContext

        if (collectNativeCrashes && !installed) {
            installed = true
            installUncaughtExceptionHandler(appContext)
        }

        if (collectProcessExits) {
            collectProcessExitReasons(appContext)
        }
    }

    private fun installUncaughtExceptionHandler(context: Context) {
        val previousHandler = Thread.getDefaultUncaughtExceptionHandler()

        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            emergencyBuffer = null
            try {
                writeThrowable(context, thread, throwable)
            } catch (_: Throwable) {
                // Crash collection must never replace the original crash.
            } finally {
                if (previousHandler != null) {
                    previousHandler.uncaughtException(thread, throwable)
                } else {
                    Process.killProcess(Process.myPid())
                    exitProcess(10)
                }
            }
        }
    }

    private fun writeThrowable(context: Context, thread: Thread, throwable: Throwable) {
        val now = System.currentTimeMillis()
        val id = "android_crash_${now}_${UUID.randomUUID()}"
        val file = File(logDirectory(context), "$id.json")
        val stack = stackTraceToString(throwable)
        val message = throwable.message ?: ""

        val json = buildString {
            append("{\n")
            appendJsonField("id", id, comma = true)
            appendJsonField("level", "fatal", comma = true)
            appendJsonField("message", throwable.javaClass.name, comma = true)
            appendJsonField("timestamp", isoTimestamp(now), comma = true)
            appendJsonField("tag", "android_crash", comma = true)
            appendJsonField("error", message, comma = true)
            appendJsonField("stackTrace", stack, comma = true)
            append("\"extra\":{")
            appendJsonPair("type", "android_uncaught_exception", comma = true)
            appendJsonPair("thread", thread.name, comma = true)
            appendJsonPair("threadId", thread.id, comma = true)
            appendJsonPair("exceptionClass", throwable.javaClass.name, comma = true)
            appendJsonPair("processId", Process.myPid(), comma = true)
            appendJsonPair("isOutOfMemoryError", throwable is OutOfMemoryError, comma = false)
            append("},\n")
            appendAppInfo(context)
            append(",\n")
            appendDeviceInfo()
            append("\n}")
        }

        writeText(file, json)
        enforceRetention(context)
    }

    private fun collectProcessExitReasons(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return

        try {
            val activityManager = context.getSystemService(ActivityManager::class.java)
            val exits = activityManager.getHistoricalProcessExitReasons(
                context.packageName,
                0,
                10,
            )

            for (exit in exits) {
                if (!isInterestingExit(exit.reason)) continue
                writeProcessExit(context, exit)
            }
            enforceRetention(context)
        } catch (_: Throwable) {
            // Some OEM builds may restrict exit reason access.
        }
    }

    private fun writeProcessExit(context: Context, exit: ApplicationExitInfo) {
        val id = "android_exit_${exit.timestamp}_${exit.pid}_${exit.reason}"
        val file = File(logDirectory(context), "$id.json")
        if (file.exists()) return
        val reasonInfo = reasonInfo(exit.reason)

        val traceText = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            try {
                exit.traceInputStream?.bufferedReader()?.use { it.readText() }
            } catch (_: Throwable) {
                null
            }
        } else {
            null
        }

        val json = buildString {
            append("{\n")
            appendJsonField("id", id, comma = true)
            appendJsonField("level", "fatal", comma = true)
            appendJsonField("message", reasonInfo.text, comma = true)
            appendJsonField("timestamp", isoTimestamp(exit.timestamp), comma = true)
            appendJsonField("tag", "android_process_exit", comma = true)
            appendJsonField("error", reasonInfo.text, comma = true)
            appendJsonField("stackTrace", traceText ?: "", comma = true)
            append("\"extra\":{")
            appendJsonPair("type", "android_process_exit", comma = true)
            appendJsonPair("reason", exit.reason, comma = true)
            appendJsonPair("reasonText", reasonInfo.text, comma = true)
            appendJsonPair("reasonConstant", reasonInfo.constant, comma = true)
            appendJsonPair("reasonMeaningZh", reasonInfo.meaningZh, comma = true)
            appendJsonPair("reasonMeaningEn", reasonInfo.meaningEn, comma = true)
            appendJsonPair("status", exit.status, comma = true)
            appendJsonPair("importance", exit.importance, comma = true)
            appendJsonPair("processName", exit.processName ?: "", comma = true)
            appendJsonPair("processId", exit.pid, comma = false)
            append("},\n")
            appendAppInfo(context)
            append(",\n")
            appendDeviceInfo()
            append("\n}")
        }

        writeText(file, json)
    }

    private fun isInterestingExit(reason: Int): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        return reason == ApplicationExitInfo.REASON_CRASH ||
            reason == ApplicationExitInfo.REASON_CRASH_NATIVE ||
            reason == ApplicationExitInfo.REASON_ANR ||
            reason == ApplicationExitInfo.REASON_LOW_MEMORY ||
            reason == ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE
    }

    private fun reasonInfo(reason: Int): ExitReasonInfo {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return ExitReasonInfo(
                text = "unknown",
                constant = "UNKNOWN",
                meaningZh = "未知原因",
                meaningEn = "Unknown reason",
            )
        }

        return when (reason) {
            ApplicationExitInfo.REASON_UNKNOWN -> ExitReasonInfo(
                text = "android_unknown",
                constant = "REASON_UNKNOWN",
                meaningZh = "未知原因",
                meaningEn = "Unknown reason",
            )
            ApplicationExitInfo.REASON_EXIT_SELF -> ExitReasonInfo(
                text = "android_exit_self",
                constant = "REASON_EXIT_SELF",
                meaningZh = "应用主动退出，例如 System.exit()",
                meaningEn = "The app exited itself, for example System.exit().",
            )
            ApplicationExitInfo.REASON_SIGNALED -> ExitReasonInfo(
                text = "android_signaled",
                constant = "REASON_SIGNALED",
                meaningZh = "进程被系统 signal 结束，例如 SIGKILL",
                meaningEn = "The process was terminated by an OS signal such as SIGKILL.",
            )
            ApplicationExitInfo.REASON_LOW_MEMORY -> ExitReasonInfo(
                text = "android_low_memory",
                constant = "REASON_LOW_MEMORY",
                meaningZh = "系统低内存杀进程",
                meaningEn = "The system killed the process because of low memory.",
            )
            ApplicationExitInfo.REASON_CRASH -> ExitReasonInfo(
                text = "android_crash",
                constant = "REASON_CRASH",
                meaningZh = "Java/Kotlin 未捕获异常导致进程崩溃",
                meaningEn = "The process crashed because of an uncaught Java/Kotlin exception.",
            )
            ApplicationExitInfo.REASON_CRASH_NATIVE -> ExitReasonInfo(
                text = "android_native_crash",
                constant = "REASON_CRASH_NATIVE",
                meaningZh = "Native/NDK 崩溃导致进程退出",
                meaningEn = "The process crashed because of a native/NDK crash.",
            )
            ApplicationExitInfo.REASON_ANR -> ExitReasonInfo(
                text = "android_anr",
                constant = "REASON_ANR",
                meaningZh = "ANR 无响应导致进程被杀",
                meaningEn = "The process was killed because of an ANR.",
            )
            ApplicationExitInfo.REASON_INITIALIZATION_FAILURE -> ExitReasonInfo(
                text = "android_initialization_failure",
                constant = "REASON_INITIALIZATION_FAILURE",
                meaningZh = "应用初始化失败",
                meaningEn = "The app failed during initialization.",
            )
            ApplicationExitInfo.REASON_PERMISSION_CHANGE -> ExitReasonInfo(
                text = "android_permission_change",
                constant = "REASON_PERMISSION_CHANGE",
                meaningZh = "权限变化导致进程被杀",
                meaningEn = "The process was killed because of a permission change.",
            )
            ApplicationExitInfo.REASON_EXCESSIVE_RESOURCE_USAGE -> ExitReasonInfo(
                text = "android_excessive_resource_usage",
                constant = "REASON_EXCESSIVE_RESOURCE_USAGE",
                meaningZh = "资源使用过量导致进程被杀",
                meaningEn = "The process was killed because of excessive resource usage.",
            )
            ApplicationExitInfo.REASON_USER_REQUESTED -> ExitReasonInfo(
                text = "android_user_requested",
                constant = "REASON_USER_REQUESTED",
                meaningZh = "用户主动结束应用，例如强行停止或从任务列表移除",
                meaningEn = "The user requested the app to be stopped, such as force stop or task removal.",
            )
            ApplicationExitInfo.REASON_USER_STOPPED -> ExitReasonInfo(
                text = "android_user_stopped",
                constant = "REASON_USER_STOPPED",
                meaningZh = "多用户场景下用户被停止",
                meaningEn = "The user associated with the app was stopped.",
            )
            ApplicationExitInfo.REASON_DEPENDENCY_DIED -> ExitReasonInfo(
                text = "android_dependency_died",
                constant = "REASON_DEPENDENCY_DIED",
                meaningZh = "依赖进程死亡导致退出，例如稳定 ContentProvider 依赖断开",
                meaningEn = "A dependency process died, such as a stable ContentProvider dependency.",
            )
            ApplicationExitInfo.REASON_OTHER -> ExitReasonInfo(
                text = "android_other",
                constant = "REASON_OTHER",
                meaningZh = "其他系统原因",
                meaningEn = "Other system reason.",
            )
            14 -> ExitReasonInfo(
                text = "android_freezer",
                constant = "REASON_FREEZER",
                meaningZh = "App Freezer 导致进程被杀",
                meaningEn = "The process was killed by the App Freezer.",
            )
            15 -> ExitReasonInfo(
                text = "android_package_state_change",
                constant = "REASON_PACKAGE_STATE_CHANGE",
                meaningZh = "包或组件状态变化导致进程被杀",
                meaningEn = "The process was killed because package or component state changed.",
            )
            16 -> ExitReasonInfo(
                text = "android_package_updated",
                constant = "REASON_PACKAGE_UPDATED",
                meaningZh = "应用更新导致进程被杀",
                meaningEn = "The process was killed because the package was updated.",
            )
            else -> ExitReasonInfo(
                text = "android_process_exit",
                constant = "REASON_$reason",
                meaningZh = "未识别的进程退出原因",
                meaningEn = "Unrecognized process exit reason.",
            )
        }
    }

    private fun logDirectory(context: Context): File {
        val root = File(PathUtils.getDataDirectory(context))
        val dir = File(root, "app_logs")
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir
    }

    private fun enforceRetention(context: Context) {
        val files = logDirectory(context)
            .listFiles { file -> file.isFile && file.name.endsWith(".json") }
            ?.toList()
            ?: return

        if (files.size <= MAX_FILES) return

        files.sortedByDescending { it.lastModified() }
            .drop(MAX_FILES)
            .forEach { file ->
                try {
                    file.delete()
                } catch (_: Throwable) {
                }
            }
    }

    private fun writeText(file: File, text: String) {
        FileOutputStream(file).use { output ->
            output.write(text.toByteArray(Charsets.UTF_8))
            output.fd.sync()
        }
    }

    private fun stackTraceToString(throwable: Throwable): String {
        return try {
            val writer = StringWriter()
            throwable.printStackTrace(PrintWriter(writer))
            writer.toString()
        } catch (_: Throwable) {
            Log.getStackTraceString(throwable)
        }
    }

    private fun isoTimestamp(millis: Long): String {
        return java.time.Instant.ofEpochMilli(millis).toString()
    }

    private fun StringBuilder.appendAppInfo(context: Context) {
        append("\"app\":{")
        appendJsonPair("packageName", context.packageName, comma = true)

        try {
            val packageInfo = context.packageManager.getPackageInfo(context.packageName, 0)
            val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                packageInfo.longVersionCode
            } else {
                @Suppress("DEPRECATION")
                packageInfo.versionCode.toLong()
            }

            appendJsonPair("versionName", packageInfo.versionName ?: "", comma = true)
            appendJsonPair("versionCode", versionCode, comma = false)
        } catch (_: Throwable) {
            appendJsonPair("versionName", "", comma = true)
            appendJsonPair("versionCode", 0, comma = false)
        }

        append("}")
    }

    private fun StringBuilder.appendDeviceInfo() {
        append("\"device\":{")
        appendJsonPair("platform", "android", comma = true)
        appendJsonPair("manufacturer", Build.MANUFACTURER, comma = true)
        appendJsonPair("brand", Build.BRAND, comma = true)
        appendJsonPair("model", Build.MODEL, comma = true)
        appendJsonPair("device", Build.DEVICE, comma = true)
        appendJsonPair("sdkInt", Build.VERSION.SDK_INT, comma = true)
        appendJsonPair("release", Build.VERSION.RELEASE, comma = true)
        append("\"supportedAbis\":[")
        Build.SUPPORTED_ABIS.forEachIndexed { index, abi ->
            if (index > 0) append(",")
            append("\"").append(jsonEscape(abi)).append("\"")
        }
        append("]}")
    }

    private fun StringBuilder.appendJsonField(
        name: String,
        value: String,
        comma: Boolean,
    ) {
        append("\"").append(jsonEscape(name)).append("\":")
        append("\"").append(jsonEscape(value)).append("\"")
        if (comma) append(",")
        append("\n")
    }

    private fun StringBuilder.appendJsonPair(
        name: String,
        value: String,
        comma: Boolean,
    ) {
        append("\"").append(jsonEscape(name)).append("\":")
        append("\"").append(jsonEscape(value)).append("\"")
        if (comma) append(",")
    }

    private fun StringBuilder.appendJsonPair(
        name: String,
        value: Long,
        comma: Boolean,
    ) {
        append("\"").append(jsonEscape(name)).append("\":").append(value)
        if (comma) append(",")
    }

    private fun StringBuilder.appendJsonPair(
        name: String,
        value: Int,
        comma: Boolean,
    ) {
        append("\"").append(jsonEscape(name)).append("\":").append(value)
        if (comma) append(",")
    }

    private fun StringBuilder.appendJsonPair(
        name: String,
        value: Boolean,
        comma: Boolean,
    ) {
        append("\"").append(jsonEscape(name)).append("\":").append(value)
        if (comma) append(",")
    }

    private fun jsonEscape(value: String): String {
        val builder = StringBuilder(value.length + 16)
        for (char in value) {
            when (char) {
                '\\' -> builder.append("\\\\")
                '"' -> builder.append("\\\"")
                '\b' -> builder.append("\\b")
                '\u000C' -> builder.append("\\f")
                '\n' -> builder.append("\\n")
                '\r' -> builder.append("\\r")
                '\t' -> builder.append("\\t")
                else -> {
                    if (char.code < 0x20) {
                        builder.append("\\u")
                        builder.append(char.code.toString(16).padStart(4, '0'))
                    } else {
                        builder.append(char)
                    }
                }
            }
        }
        return builder.toString()
    }
}

private data class ExitReasonInfo(
    val text: String,
    val constant: String,
    val meaningZh: String,
    val meaningEn: String,
)
