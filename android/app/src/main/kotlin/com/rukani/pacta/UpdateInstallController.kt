package com.rukani.pacta

import android.app.Activity
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

/// 自更新在 Android 原生侧的三件事：校验并唤起系统安装器、发低打扰下载
/// 进度通知、在校验完成后换成可点击安装的高优先级通知。
///
/// 所有能力缺失（无通知权限、无「安装未知应用」授权、没有能处理 APK 的
/// Activity）都以返回值报告，Dart 侧据此回退到 Release 页面。
class UpdateInstallController(private val activity: Activity) {

    companion object {
        const val CHANNEL_NAME = "com.pacta/update_installer"
        const val EXTRA_UPDATE_PATH = "com.pacta.update.path"
        const val EXTRA_UPDATE_SHA256 = "com.pacta.update.sha256"

        private const val PROGRESS_CHANNEL_ID = "pacta_update_progress_v1"
        private const val READY_CHANNEL_ID = "pacta_update_ready_v1"
        private const val PROGRESS_NOTIFICATION_ID = 2300
        private const val READY_NOTIFICATION_ID = 2301
        private const val READY_REQUEST_CODE = 2311

        /// 完成通知点击时带回的待安装包；Activity 冷启动时先暂存在这里。
        @Volatile
        private var pendingPath: String? = null

        @Volatile
        private var pendingSha256: String? = null

        fun acceptPendingInstall(path: String?, sha256: String?) {
            if (path.isNullOrEmpty() || sha256.isNullOrEmpty()) return
            pendingPath = path
            pendingSha256 = sha256
        }

        fun takePendingInstall(): Map<String, Any?>? {
            val path = pendingPath ?: return null
            val sha = pendingSha256 ?: return null
            pendingPath = null
            pendingSha256 = null
            return mapOf("path" to path, "sha256" to sha)
        }
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "takePendingInstall" -> result.success(takePendingInstall())
            "startInstall" -> {
                val arguments = call.arguments as? Map<*, *>
                val path = arguments?.get("path") as? String
                val sha256 = arguments?.get("sha256") as? String
                if (path.isNullOrEmpty() || sha256.isNullOrEmpty()) {
                    result.error("invalid-arguments", "更新安装参数无效。", null)
                } else {
                    result.success(startInstall(path, sha256))
                }
            }
            "notifyProgress" -> {
                val arguments = call.arguments as? Map<*, *>
                result.success(
                    notifyProgress(
                        title = arguments?.get("title") as? String ?: "正在下载更新",
                        body = arguments?.get("body") as? String ?: "",
                        progress = (arguments?.get("progress") as? Number)?.toInt(),
                    ),
                )
            }
            "notifyReady" -> {
                val arguments = call.arguments as? Map<*, *>
                result.success(
                    notifyReady(
                        title = arguments?.get("title") as? String ?: "下载完成",
                        body = arguments?.get("body") as? String ?: "",
                        path = arguments?.get("path") as? String,
                        sha256 = arguments?.get("sha256") as? String,
                    ),
                )
            }
            "clearUpdateNotification" -> {
                NotificationManagerCompat.from(activity).cancel(PROGRESS_NOTIFICATION_ID)
                NotificationManagerCompat.from(activity).cancel(READY_NOTIFICATION_ID)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /// 校验摘要后把 APK 交给系统安装器；任何一步不满足都返回 ok=false。
    private fun startInstall(path: String, expectedSha256: String): Map<String, Any?> {
        val file = File(path)
        if (!file.isFile) return mapOf("ok" to false, "reason" to "missing")
        val actual = sha256Of(file)
        if (actual == null || !actual.equals(expectedSha256.trim().lowercase(), ignoreCase = true)) {
            return mapOf("ok" to false, "reason" to "integrity")
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            if (!activity.packageManager.canRequestPackageInstalls()) {
                return mapOf("ok" to false, "reason" to "permission")
            }
        }
        return try {
            val uri = FileProvider.getUriForFile(
                activity,
                "${activity.packageName}.fileprovider",
                file,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            mapOf("ok" to true)
        } catch (error: Exception) {
            mapOf("ok" to false, "reason" to "no-installer")
        }
    }

    private fun sha256Of(file: File): String? = try {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { stream ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = stream.read(buffer)
                if (read <= 0) break
                digest.update(buffer, 0, read)
            }
        }
        digest.digest().joinToString("") { "%02x".format(it) }
    } catch (error: Exception) {
        null
    }

    /// 低打扰进度通知：同一条通知原地刷新，不重复响铃。
    private fun notifyProgress(title: String, body: String, progress: Int?): Boolean {
        if (!notificationsAllowed()) return false
        ensureChannels()
        val builder = NotificationCompat.Builder(activity, PROGRESS_CHANNEL_ID)
            .setSmallIcon(R.drawable.pacta_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setOnlyAlertOnce(true)
            .setOngoing(progress != null)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(openAppIntent())
        if (progress != null) {
            builder.setProgress(100, progress.coerceIn(0, 100), false)
        } else {
            builder.setProgress(0, 0, true)
        }
        NotificationManagerCompat.from(activity).notify(PROGRESS_NOTIFICATION_ID, builder.build())
        return true
    }

    /// 完成通知：高优先级，点击把用户带回应用并携带待安装包信息。
    private fun notifyReady(title: String, body: String, path: String?, sha256: String?): Boolean {
        if (!notificationsAllowed()) return false
        ensureChannels()
        NotificationManagerCompat.from(activity).cancel(PROGRESS_NOTIFICATION_ID)
        val intent = Intent(activity, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
            if (!path.isNullOrEmpty() && !sha256.isNullOrEmpty()) {
                putExtra(EXTRA_UPDATE_PATH, path)
                putExtra(EXTRA_UPDATE_SHA256, sha256)
            }
        }
        val pending = PendingIntent.getActivity(
            activity,
            READY_REQUEST_CODE,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = NotificationCompat.Builder(activity, READY_CHANNEL_ID)
            .setSmallIcon(R.drawable.pacta_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setContentIntent(pending)
        NotificationManagerCompat.from(activity).notify(READY_NOTIFICATION_ID, builder.build())
        return true
    }

    private fun openAppIntent(): PendingIntent {
        val intent = Intent(activity, MainActivity::class.java).apply {
            action = Intent.ACTION_MAIN
            addCategory(Intent.CATEGORY_LAUNCHER)
        }
        return PendingIntent.getActivity(
            activity,
            READY_REQUEST_CODE + 1,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun notificationsAllowed(): Boolean =
        NotificationManagerCompat.from(activity).areNotificationsEnabled()

    private fun ensureChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = activity.getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(PROGRESS_CHANNEL_ID) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    PROGRESS_CHANNEL_ID,
                    "更新下载",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description = "下载更新时的进度提示，不会重复响铃。"
                    setShowBadge(false)
                },
            )
        }
        if (manager.getNotificationChannel(READY_CHANNEL_ID) == null) {
            manager.createNotificationChannel(
                NotificationChannel(
                    READY_CHANNEL_ID,
                    "更新安装",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "下载完成后提示点击安装。"
                },
            )
        }
    }
}