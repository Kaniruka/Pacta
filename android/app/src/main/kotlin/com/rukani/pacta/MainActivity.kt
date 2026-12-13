package com.rukani.pacta

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.CalendarContract
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.InputStream
import java.security.MessageDigest
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "com.pacta/calendar"
    private val sourceDeviceInfoChannelName = "com.pacta/source_device_info"
    private val profileAvatarChannelName = "com.pacta/profile_avatar"
    private val devicePermissionsChannelName = "com.pacta/device_permissions"
    private val focusTimerChannelName = "com.pacta/focus_timer_service"
    private val permissionRequestCode = 4720
    private val avatarPickRequestCode = 4721
    private val calendarExecutor = Executors.newSingleThreadExecutor()
    private var permissionResult: MethodChannel.Result? = null
    private var avatarPickResult: MethodChannel.Result? = null
    private var focusTimerChannel: MethodChannel? = null
    private var updateInstallController: UpdateInstallController? = null

    /// 冷启动时 Dart 侧还没建立 channel，点击负载先留在这里等
    /// `takePendingLaunchPayload` 取走，避免首次点按丢失导航。
    private var pendingFocusTimerPayload: String? = null

    companion object {
        // The client rejects anything above 5 MB before upload; read a byte past
        // it so an oversized selection is reported instead of silently truncated.
        private const val MAX_AVATAR_SELECTION_BYTES = 5 * 1024 * 1024 + 1

        /// 五个 `*_v2` 渠道：旧版 v1 渠道的重要性创建后不可改，只能删除重建。
        ///
        /// 顺序即优先级：`degradedChannels.first` 代表最该修的那一个，所以事件
        /// 渠道放最前、只读的状态渠道放最后，页面给的入口才和实际严重程度一致。
        private val FOCUS_CHANNEL_IDS = listOf(
            "pacta_focus_events_v2",
            "pacta_national_focus_reminders_v2",
            "pacta_daily_open_reminders_v2",
            "pacta_schedule_reminders_v2",
            "pacta_focus_status_v2",
        )

        /// 事件渠道：进入专注 / 专注结束必须能弹出并响铃。
        private const val EVENT_CHANNEL_ID = "pacta_focus_events_v2"

        /// 提醒渠道：国策、每日打开与普通日程提醒。
        private val REMINDER_CHANNEL_IDS = listOf(
            "pacta_national_focus_reminders_v2",
            "pacta_daily_open_reminders_v2",
            "pacta_schedule_reminders_v2",
        )

        /// 前台通道：进程不在前台时可能为空。
        @Volatile
        private var focusTimerChannelRef: MethodChannel? = null

        /// 精确闹钟能力变化的广播由接收器转进来（C2）。
        ///
        /// 接收器可能在 Activity 未创建时收到广播：此时只记下待办，等下一次
        /// Dart 主动询问时一并回传，不让一次静默的能力变化永久丢失。
        @Volatile
        private var pendingExactAlarmPermissionChange: Boolean? = null

        fun deliverExactAlarmPermissionChange(granted: Boolean) {
            val channel = focusTimerChannelRef
            if (channel == null) {
                pendingExactAlarmPermissionChange = granted
                return
            }
            channel.invokeMethod("exactAlarmPermissionChanged", granted)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "permissionStatus" -> result.success(permissionStatus())
                    "requestPermission" -> requestCalendarPermission(result)
                    "listCalendars" -> runCalendarQuery(result) { listCalendars() }
                    "readEvents" -> {
                        val arguments = call.arguments as? Map<*, *>
                        if (arguments == null) {
                            result.error("invalid-arguments", "日历查询参数无效。", null)
                        } else {
                            runCalendarQuery(result) { readEvents(arguments) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            sourceDeviceInfoChannelName,
        ).setMethodCallHandler { call, result ->
            if (call.method == "readHardwareMetadata") {
                result.success(
                    mapOf(
                        "manufacturer" to android.os.Build.BRAND,
                        "model" to android.os.Build.MODEL,
                    ),
                )
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            profileAvatarChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickImage" -> pickSingleImage(result)
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            devicePermissionsChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openNotificationSettings" -> {
                    openNotificationSettings()
                    result.success(null)
                }
                "openAppSettings" -> {
                    openAppSettings()
                    result.success(null)
                }
                "isIgnoringBatteryOptimizations" -> result.success(isIgnoringBatteryOptimizations())
                "openBatteryOptimizationSettings" -> {
                    openBatteryOptimizationSettings()
                    result.success(null)
                }
                "getNotificationChannelHealth" -> result.success(notificationChannelHealth())
                "openNotificationChannelSettings" -> {
                    val arguments = call.arguments as? Map<*, *>
                    val channelId = arguments?.get("channelId") as? String
                    if (channelId.isNullOrBlank()) {
                        result.error("invalid-arguments", "通知渠道参数无效。", null)
                    } else {
                        openNotificationChannelSettings(channelId)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        val focusTimer = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            focusTimerChannelName,
        )
        focusTimer.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> startFocusTimerService(call, result)
                "update" -> startFocusTimerService(call, result)
                "stop" -> stopFocusTimerService(result)
                "takePendingLaunchPayload" -> {
                    // 冷启动的点击只在 Dart 首次问询时交付一次，避免重复导航。
                    val payload = pendingFocusTimerPayload
                    pendingFocusTimerPayload = null
                    result.success(payload)
                }
                "takePendingExactAlarmPermissionChange" -> {
                    // 广播早于通道建立时的一次性回执；没有待办时返回 null。
                    val pending = pendingExactAlarmPermissionChange
                    pendingExactAlarmPermissionChange = null
                    result.success(pending)
                }
                else -> result.notImplemented()
            }
        }
        focusTimerChannel = focusTimer
        focusTimerChannelRef = focusTimer
        val updateController = UpdateInstallController(this)
        updateInstallController = updateController
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UpdateInstallController.CHANNEL_NAME,
        ).setMethodCallHandler { call, result -> updateController.handle(call, result) }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
            window.isStatusBarContrastEnforced = false
        }
        super.onCreate(savedInstanceState)
        // 进程被通知点按拉起时 Dart 尚未运行：先留存负载，等 initialize() 取走。
        val launchPayload = intent?.getStringExtra(FocusTimerForegroundService.EXTRA_PAYLOAD)
        if (!launchPayload.isNullOrEmpty()) {
            pendingFocusTimerPayload = launchPayload
        }
        // 完成通知的点击：暂存待安装包，Dart 恢复时一次性取走。
        UpdateInstallController.acceptPendingInstall(
            intent?.getStringExtra(UpdateInstallController.EXTRA_UPDATE_PATH),
            intent?.getStringExtra(UpdateInstallController.EXTRA_UPDATE_SHA256),
        )
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        UpdateInstallController.acceptPendingInstall(
            intent.getStringExtra(UpdateInstallController.EXTRA_UPDATE_PATH),
            intent.getStringExtra(UpdateInstallController.EXTRA_UPDATE_SHA256),
        )
        val payload = intent.getStringExtra(FocusTimerForegroundService.EXTRA_PAYLOAD)
        if (payload.isNullOrEmpty()) return
        pendingFocusTimerPayload = payload
        val channel = focusTimerChannel ?: return
        // Dart 已在前台时直接推事件；没有接收方时保留负载给下次冷启动读取。
        channel.invokeMethod(
            "notificationTapped",
            payload,
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    if (pendingFocusTimerPayload == payload) pendingFocusTimerPayload = null
                }

                override fun error(code: String, message: String?, details: Any?) = Unit

                override fun notImplemented() = Unit
            },
        )
    }

    /// 启动/更新专注进度前台服务。系统拒绝时报告错误，调用方回退到静态通知。
    private fun startFocusTimerService(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        if (arguments == null) {
            result.error("invalid-arguments", "专注计时参数无效。", null)
            return
        }
        val action = if (call.method == "update") {
            FocusTimerForegroundService.ACTION_UPDATE
        } else {
            FocusTimerForegroundService.ACTION_START
        }
        val intent = Intent(this, FocusTimerForegroundService::class.java).apply {
            this.action = action
            putExtra(
                FocusTimerForegroundService.EXTRA_NOTIFICATION_ID,
                (arguments["notificationId"] as? Number)?.toInt()
                    ?: FocusTimerForegroundService.DEFAULT_NOTIFICATION_ID,
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_TITLE_PREFIX,
                arguments["titlePrefix"] as? String ?: "",
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_TASK_TITLE,
                arguments["taskTitle"] as? String ?: "",
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_MODE_LABEL,
                arguments["modeLabel"] as? String ?: "",
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_STARTED_AT_MS,
                (arguments["startedAtMs"] as? Number)?.toLong() ?: 0L,
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_ENDS_AT_MS,
                (arguments["endsAtMs"] as? Number)?.toLong() ?: 0L,
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_TOTAL_SECONDS,
                (arguments["totalSeconds"] as? Number)?.toInt() ?: 0,
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_PAYLOAD,
                arguments["payload"] as? String ?: "",
            )
            // 阶段与账号时区的"预计 HH:mm"文案都由 Dart 显式给出：Kotlin 侧
            // 不再自己猜阶段，也不用第二套时区口径渲染同一时刻。
            putExtra(
                FocusTimerForegroundService.EXTRA_PREPARING,
                arguments["preparing"] as? Boolean ?: false,
            )
            putExtra(
                FocusTimerForegroundService.EXTRA_ENDS_AT_LABEL,
                arguments["endsAtLabel"] as? String ?: "",
            )
        }
        try {
            ContextCompat.startForegroundService(this, intent)
            result.success(null)
        } catch (error: Exception) {
            result.error(
                "focus-timer-service-failed",
                "无法启动专注计时服务。",
                null,
            )
        }
    }

    /// 停止计时服务。
    ///
    /// 没有服务在跑时直接返回：停止是空操作，不能为了发 STOP 冷启动前台服务，
    /// 否则每次启动应用都会闪一张"剩余 00:00"的通知。
    ///
    /// 有服务在跑时直接 [stopService]：走 startForegroundService(ACTION_STOP)
    /// 会和 ticker 的收尾赛跑，一边在撤通知一边又画一帧"剩余 00:00"。
    /// [FocusTimerForegroundService] 里的 ACTION_STOP 仍然保留，供冷启动的
    /// STOP 安全退出。
    private fun stopFocusTimerService(result: MethodChannel.Result) {
        if (!FocusTimerForegroundService.running) {
            result.success(null)
            return
        }
        try {
            stopService(Intent(this, FocusTimerForegroundService::class.java))
            result.success(null)
        } catch (error: Exception) {
            // 服务刚好自己结束时会抛"not running"：停止本身是幂等的。
            result.success(null)
        }
    }

    /// 五个 `*_v2` 渠道的健康状态。
    ///
    /// 只读：被降级或阻断的渠道放进 `degradedChannels`，页面据此给出直达系统
    /// 设置的入口。未创建的渠道（API < 26、尚未发布过通知）按健康处理，避免
    /// 首次启动就误报。
    private fun notificationChannelHealth(): Map<String, Any> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            return mapOf("healthy" to true, "degradedChannels" to emptyList<String>())
        }
        val manager = getSystemService(NotificationManager::class.java)
            ?: return mapOf("healthy" to true, "degradedChannels" to emptyList<String>())
        val notificationsEnabled = NotificationManagerCompat.from(this).areNotificationsEnabled()
        val degraded = mutableListOf<String>()
        for (channelId in FOCUS_CHANNEL_IDS) {
            val channel = manager.getNotificationChannel(channelId) ?: continue
            val blocked = !notificationsEnabled ||
                channel.importance == NotificationManager.IMPORTANCE_NONE
            val needsHighImportance = channelId == EVENT_CHANNEL_ID ||
                REMINDER_CHANNEL_IDS.contains(channelId)
            val degradedImportance = needsHighImportance &&
                channel.importance < NotificationManager.IMPORTANCE_HIGH
            val secret = channel.lockscreenVisibility == android.app.Notification.VISIBILITY_SECRET
            if (blocked || degradedImportance || secret) degraded.add(channelId)
        }
        return mapOf(
            "healthy" to degraded.isEmpty(),
            "degradedChannels" to degraded,
        )
    }

    /// 直达单个渠道的系统设置页；没有该屏幕的机型回退到应用通知设置。
    private fun openNotificationChannelSettings(channelId: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val intent = Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                .putExtra(Settings.EXTRA_CHANNEL_ID, channelId)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(intent)
                return
            } catch (error: Exception) {
                // 部分定制系统删掉了渠道级设置页，退回应用通知设置。
            }
        }
        openNotificationSettings()
    }

    // Android 13+ uses the system photo picker and older releases use the
    // document picker, so selecting one avatar never needs media-library access.
    private fun pickSingleImage(result: MethodChannel.Result) {
        if (avatarPickResult != null) {
            result.error("avatar-pick-active", "系统图片选择正在进行。", null)
            return
        }
        val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Intent(MediaStore.ACTION_PICK_IMAGES).setType("image/*")
        } else {
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
            }
        }
        if (intent.resolveActivity(packageManager) == null) {
            result.error("avatar-pick-unavailable", "当前设备没有可用的图片选择器。", null)
            return
        }
        avatarPickResult = result
        try {
            startActivityForResult(intent, avatarPickRequestCode)
        } catch (error: Exception) {
            avatarPickResult = null
            result.error("avatar-pick-failed", "系统图片选择器无法打开。", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != avatarPickRequestCode) return
        val pending = avatarPickResult ?: return
        avatarPickResult = null
        if (resultCode != RESULT_OK) {
            pending.success(null)
            return
        }
        val uri: Uri? = data?.data
        if (uri == null) {
            pending.error("avatar-pick-empty", "没有读取到图片。", null)
            return
        }
        try {
            val bytes = contentResolver.openInputStream(uri)?.use(::readLimitedAvatar)
            if (bytes == null || bytes.isEmpty()) {
                pending.error("avatar-pick-empty", "没有读取到图片。", null)
            } else {
                pending.success(bytes)
            }
        } catch (error: Exception) {
            pending.error("avatar-pick-failed", "读取图片失败，请重新选择。", null)
        }
    }

    // Reads at most one byte past the client limit so oversized choices stay
    // detectable without loading an arbitrary file into memory.
    private fun readLimitedAvatar(stream: InputStream): ByteArray {
        val buffer = java.io.ByteArrayOutputStream()
        val chunk = ByteArray(16384)
        while (true) {
            val read = stream.read(chunk)
            if (read <= 0) break
            buffer.write(chunk, 0, read)
            if (buffer.size() > MAX_AVATAR_SELECTION_BYTES) break
        }
        return buffer.toByteArray()
    }

    /// Android may stop presenting a permission dialog after repeated denials,
    /// so the app's own system screens stay reachable.
    private fun openNotificationSettings() {
        val candidates = listOf(
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, packageName),
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName"),
            ),
        )
        openFirstAvailable(candidates)
    }

    private fun openAppSettings() {
        openFirstAvailable(
            listOf(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.parse("package:$packageName"),
                ),
            ),
        )
    }

    /// Android 6.0 起系统会按电池优化限制后台进程；加入白名单后计时与提醒
    /// 更不容易被系统掐断，但这不是业务前置条件。
    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val powerManager = getSystemService(POWER_SERVICE) as? PowerManager
            ?: return false
        return powerManager.isIgnoringBatteryOptimizations(packageName)
    }

    /// 白名单列表页不需要额外权限；设备上没有该屏幕时退到应用详情页，
    /// 用户仍能在这里找到电池设置入口。
    private fun openBatteryOptimizationSettings() {
        val candidates = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            candidates.add(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
        candidates.add(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName"),
            ),
        )
        openFirstAvailable(candidates)
    }

    private fun openFirstAvailable(intents: List<Intent>) {
        for (intent in intents) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(intent)
                return
            } catch (error: Exception) {
                // Try the next system screen; a missing one must not crash.
            }
        }
    }

    private fun permissionStatus(): String =
        if (ActivityCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_CALENDAR,
            ) == PackageManager.PERMISSION_GRANTED
        ) {
            "granted"
        } else {
            "denied"
        }

    private fun requestCalendarPermission(result: MethodChannel.Result) {
        if (permissionStatus() == "granted") {
            result.success("granted")
            return
        }
        if (permissionResult != null) {
            result.error("permission-request-active", "日历权限请求正在进行。", null)
            return
        }
        permissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.READ_CALENDAR),
            permissionRequestCode,
        )
    }

    @Deprecated("Deprecated in Android API")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) return
        val pendingResult = permissionResult ?: return
        permissionResult = null
        pendingResult.success(permissionStatus())
    }

    private fun <T> runCalendarQuery(
        result: MethodChannel.Result,
        query: () -> T,
    ) {
        if (permissionStatus() != "granted") {
            result.error("calendar-permission-denied", "尚未获得读取日历权限。", null)
            return
        }
        calendarExecutor.execute {
            try {
                val value = query()
                runOnUiThread { result.success(value) }
            } catch (error: SecurityException) {
                runOnUiThread {
                    result.error("calendar-permission-denied", "尚未获得读取日历权限。", null)
                }
            } catch (error: Exception) {
                runOnUiThread {
                    result.error("calendar-read-failed", "系统日历暂时无法读取。", null)
                }
            }
        }
    }

    private fun listCalendars(): List<Map<String, Any?>> {
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_DISPLAY_NAME,
            CalendarContract.Calendars.NAME,
            CalendarContract.Calendars.ACCOUNT_NAME,
            CalendarContract.Calendars.ACCOUNT_TYPE,
            CalendarContract.Calendars.OWNER_ACCOUNT,
            CalendarContract.Calendars.CALENDAR_TIME_ZONE,
        )
        val sources = mutableListOf<Map<String, Any?>>()
        val cursor = contentResolver.query(
            CalendarContract.Calendars.CONTENT_URI,
            projection,
            "${CalendarContract.Calendars.VISIBLE} = ?",
            arrayOf("1"),
            "${CalendarContract.Calendars.CALENDAR_DISPLAY_NAME} COLLATE NOCASE",
        ) ?: error("系统日历列表查询未返回结果。")

        cursor.use {
            while (it.moveToNext()) {
                val localId = it.getLong(it.getColumnIndexOrThrow(CalendarContract.Calendars._ID))
                val displayName = it.stringOrNull(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME)
                    ?.takeIf(String::isNotBlank) ?: "未命名日历"
                val internalName = it.stringOrNull(CalendarContract.Calendars.NAME).orEmpty()
                val accountName = it.stringOrNull(CalendarContract.Calendars.ACCOUNT_NAME).orEmpty()
                val accountType = it.stringOrNull(CalendarContract.Calendars.ACCOUNT_TYPE).orEmpty()
                val ownerAccount = it.stringOrNull(CalendarContract.Calendars.OWNER_ACCOUNT).orEmpty()
                val identity = if (accountType.isBlank() && accountName.isBlank() && ownerAccount.isBlank()) {
                    "local|$localId|$internalName"
                } else {
                    listOf(accountType, ownerAccount, accountName, internalName)
                        .joinToString("\u001f")
                }
                sources.add(
                    mapOf(
                        "sourceId" to stableIdentifier(identity),
                        "displayName" to displayName,
                        "timeZoneId" to (it.stringOrNull(CalendarContract.Calendars.CALENDAR_TIME_ZONE)
                            ?: "Etc/UTC"),
                        "localCalendarId" to localId.toString(),
                    ),
                )
            }
        }
        return sources
    }

    private fun readEvents(arguments: Map<*, *>): List<Map<String, Any?>> {
        val calendarIds = (arguments["calendarIds"] as? List<*>)
            ?.mapNotNull { (it as? Number)?.toLong() }
            ?.toSet()
            .orEmpty()
        val begin = (arguments["from"] as? Number)?.toLong() ?: return emptyList()
        val end = (arguments["to"] as? Number)?.toLong() ?: return emptyList()
        if (calendarIds.isEmpty() || end <= begin) return emptyList()

        val sourcesByLocalId = listCalendars().associateBy { it["localCalendarId"] as String }
        val placeholders = calendarIds.joinToString(",") { "?" }
        val instanceUri = CalendarContract.Instances.CONTENT_URI.buildUpon()
            .appendPath(begin.toString())
            .appendPath(end.toString())
            .build()
        val instanceProjection = arrayOf(
            CalendarContract.Instances.EVENT_ID,
            CalendarContract.Instances.BEGIN,
            CalendarContract.Instances.END,
            CalendarContract.Instances.CALENDAR_ID,
        )
        val instanceRows = mutableListOf<InstanceRow>()
        val instanceCursor = contentResolver.query(
            instanceUri,
            instanceProjection,
            "${CalendarContract.Instances.CALENDAR_ID} IN ($placeholders)",
            calendarIds.map(Long::toString).toTypedArray(),
            "${CalendarContract.Instances.BEGIN} ASC",
        ) ?: error("系统日历活动查询未返回结果。")
        instanceCursor.use { cursor ->
            while (cursor.moveToNext()) {
                instanceRows.add(
                    InstanceRow(
                        eventId = cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Instances.EVENT_ID)),
                        startsAt = cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Instances.BEGIN)),
                        endsAt = cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Instances.END)),
                        calendarId = cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Instances.CALENDAR_ID)),
                    ),
                )
            }
        }

        val eventRows = queryEventDetails(instanceRows.map { it.eventId }.toSet())
        val output = mutableListOf<Map<String, Any?>>()
        for (instance in instanceRows) {
            val source = sourcesByLocalId[instance.calendarId.toString()] ?: continue
            val event = eventRows[instance.eventId] ?: continue
            if (event.status == CalendarContract.Events.STATUS_CANCELED ||
                instance.endsAt <= instance.startsAt
            ) {
                continue
            }
            // An exception row names the recurring event it modifies: ORIGINAL_ID is
            // the master row (EventsColumns.ORIGINAL_ID). Device continuity belongs to
            // that master row, otherwise a moved exception looks like a new event.
            val deviceRowId = event.originalId ?: instance.eventId
            val externalId = event.originalSyncId
                ?: event.syncId
                ?: event.uid
                ?: "local:$deviceRowId"
            // A single event's identity is its provider id and device row: moving it
            // must not create a second arrangement. Only a recurring event names an
            // occurrence, and an exception keeps its original instance start.
            // RDATE-only series (no RRULE) still expand into separate occurrences.
            val recurring = !event.recurrenceRule.isNullOrBlank() ||
                !event.recurrenceDates.isNullOrBlank() ||
                event.originalInstanceTime != null
            val occurrenceStart = event.originalInstanceTime ?: instance.startsAt
            val occurrenceId = "$externalId@$occurrenceStart"
            val eventIdentity = "$externalId@$occurrenceStart"
            // Device-local continuation key: the same event row keeps this value
            // before and after a provider sync id appears, so an import can prove
            // continuity on this installation without a cross-device claim.
            val deviceOccurrenceId = if (recurring) {
                "local:$deviceRowId@$occurrenceStart"
            } else {
                "local:$deviceRowId"
            }
            val allDay = event.allDay
            output.add(
                mapOf(
                    "sourceId" to source["sourceId"],
                    "sourceEventId" to externalId,
                    "occurrenceId" to occurrenceId,
                    "eventIdentity" to eventIdentity,
                    "deviceOccurrenceId" to deviceOccurrenceId,
                    "isRecurring" to recurring,
                    "title" to event.title,
                    "startsAt" to instance.startsAt,
                    "endsAt" to instance.endsAt,
                    "allDay" to allDay,
                    "allDayStartDate" to if (allDay) utcDateKey(instance.startsAt) else null,
                    "allDayEndDateExclusive" to if (allDay) utcDateKey(instance.endsAt) else null,
                    "availability" to availabilityName(event.availability),
                    "timeZoneId" to event.timeZoneId.ifBlank {
                        sourcesByLocalId[instance.calendarId.toString()]?.get("timeZoneId") as? String ?: "Etc/UTC"
                    },
                ),
            )
        }
        return output
    }

    private fun queryEventDetails(eventIds: Set<Long>): Map<Long, EventRow> {
        if (eventIds.isEmpty()) return emptyMap()
        val output = mutableMapOf<Long, EventRow>()
        val projection = arrayOf(
            CalendarContract.Events._ID,
            CalendarContract.Events.TITLE,
            CalendarContract.Events.ALL_DAY,
            CalendarContract.Events.AVAILABILITY,
            CalendarContract.Events.EVENT_TIMEZONE,
            CalendarContract.Events._SYNC_ID,
            CalendarContract.Events.ORIGINAL_SYNC_ID,
            CalendarContract.Events.ORIGINAL_INSTANCE_TIME,
            CalendarContract.Events.UID_2445,
            CalendarContract.Events.STATUS,
            CalendarContract.Events.RRULE,
            CalendarContract.Events.RDATE,
            CalendarContract.Events.ORIGINAL_ID,
        )
        for (chunk in eventIds.toList().chunked(400)) {
            val placeholders = chunk.joinToString(",") { "?" }
            val eventCursor = contentResolver.query(
                CalendarContract.Events.CONTENT_URI,
                projection,
                "${CalendarContract.Events._ID} IN ($placeholders)",
                chunk.map(Long::toString).toTypedArray(),
                null,
            ) ?: error("系统日历活动详情查询未返回结果。")
            eventCursor.use { cursor ->
                while (cursor.moveToNext()) {
                    val id = cursor.getLong(cursor.getColumnIndexOrThrow(CalendarContract.Events._ID))
                    output[id] = EventRow(
                        title = cursor.stringOrNull(CalendarContract.Events.TITLE) ?: "",
                        allDay = cursor.getInt(cursor.getColumnIndexOrThrow(CalendarContract.Events.ALL_DAY)) != 0,
                        availability = cursor.intOrNull(CalendarContract.Events.AVAILABILITY),
                        timeZoneId = cursor.stringOrNull(CalendarContract.Events.EVENT_TIMEZONE).orEmpty(),
                        syncId = cursor.stringOrNull(CalendarContract.Events._SYNC_ID),
                        originalSyncId = cursor.stringOrNull(CalendarContract.Events.ORIGINAL_SYNC_ID),
                        originalInstanceTime = cursor.longOrNull(CalendarContract.Events.ORIGINAL_INSTANCE_TIME),
                        uid = cursor.stringOrNull(CalendarContract.Events.UID_2445),
                        status = cursor.intOrNull(CalendarContract.Events.STATUS),
                        recurrenceRule = cursor.stringOrNull(CalendarContract.Events.RRULE),
                        recurrenceDates = cursor.stringOrNull(CalendarContract.Events.RDATE),
                        originalId = cursor.longOrNull(CalendarContract.Events.ORIGINAL_ID),
                    )
                }
            }
        }
        return output
    }

    private fun availabilityName(value: Int?): String = when (value) {
        CalendarContract.Events.AVAILABILITY_FREE -> "free"
        CalendarContract.Events.AVAILABILITY_BUSY -> "busy"
        CalendarContract.Events.AVAILABILITY_TENTATIVE -> "tentative"
        else -> "unknown"
    }

    private fun stableIdentifier(value: String): String {
        val digest = MessageDigest.getInstance("SHA-256").digest(value.toByteArray())
        return digest.joinToString("") { "%02x".format(it) }
    }

    private fun utcDateKey(milliseconds: Long): String {
        val date = java.time.Instant.ofEpochMilli(milliseconds)
            .atZone(java.time.ZoneOffset.UTC)
            .toLocalDate()
        return date.toString()
    }

    override fun onDestroy() {
        // 通道随 Activity 消失：先撤掉静态引用，接收器之后的广播改为留待办。
        focusTimerChannelRef = null
        focusTimerChannel = null
        calendarExecutor.shutdown()
        super.onDestroy()
    }

    private fun Cursor.stringOrNull(column: String): String? {
        val index = getColumnIndex(column)
        return if (index < 0 || isNull(index)) null else getString(index)
    }

    private fun Cursor.longOrNull(column: String): Long? {
        val index = getColumnIndex(column)
        return if (index < 0 || isNull(index)) null else getLong(index)
    }

    private fun Cursor.intOrNull(column: String): Int? {
        val index = getColumnIndex(column)
        return if (index < 0 || isNull(index)) null else getInt(index)
    }

    private data class InstanceRow(
        val eventId: Long,
        val startsAt: Long,
        val endsAt: Long,
        val calendarId: Long,
    )

    private data class EventRow(
        val title: String,
        val allDay: Boolean,
        val availability: Int?,
        val timeZoneId: String,
        val syncId: String?,
        val originalSyncId: String?,
        val originalInstanceTime: Long?,
        val uid: String?,
        val status: Int?,
        val recurrenceRule: String?,
        val recurrenceDates: String?,

        /// Original recurring-event row for an exception row (EventsColumns.ORIGINAL_ID).
        val originalId: Long?,
    )
}