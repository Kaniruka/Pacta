package com.rukani.pacta

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * 专注 / 预约准备的常驻进度前台服务。
 *
 * 计时只在主线程 Handler 上推进：每秒唤醒一次本进程刷新同一张通知。
 * 倒计时本身交给系统 Chronometer 渲染（[setUsesChronometer] +
 * [setChronometerCountDown]），标题里不再拼"剩余 MM:SS"：两份倒计时各自
 * 走秒会差一拍，先闪后跳。进度条仍然每秒前进一格，靠
 * [setOnlyAlertOnce] 静默刷新，不会重复响铃。
 *
 * 用户把通知划走（Android 14 起前台通知可被划除）时由 deleteIntent 记下
 * 这次划除：直到下一次阶段切换（预约准备转为专注）或 Dart 端显式重新
 * 同步为止，服务不再每秒把它塞回状态栏。
 */
class FocusTimerForegroundService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var request: FocusTimerRequest? = null
    private var foregroundStarted = false

    /**
     * 已被用户划除的那次登记。
     *
     * 只在"同一阶段、同一结束时刻"下生效：阶段切换与显式重新同步都会带来
     * 新的 [stageKey]，比较自然不相等，于是重新贴回状态栏成为正确行为。
     */
    private var dismissedStage: String? = null

    private val ticker = object : Runnable {
        override fun run() {
            val current = request ?: return
            if (System.currentTimeMillis() >= current.endsAtMs) {
                stopTimer()
                return
            }
            if (current.stageKey != dismissedStage) {
                post(current)
            }
            handler.postDelayed(this, TICK_INTERVAL_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        // 划除广播只更新状态，不参与一次新的计时登记。
        if (intent?.action == ACTION_DISMISSED) {
            dismissedStage = request?.stageKey
            return START_NOT_STICKY
        }
        val incoming = FocusTimerRequest.from(intent) ?: return START_NOT_STICKY
        ensureChannel()
        if (incoming.action == ACTION_STOP) {
            // 冷启动的 STOP（例如登出时服务还没起来）同样走 startForegroundService，
            // 所以必须先进入前台状态再立刻退出，否则系统会判定前台服务超时崩溃。
            if (!foregroundStarted) {
                foregroundStarted = enterForeground(incoming)
            }
            stopTimer()
            return START_NOT_STICKY
        }

        request = incoming
        // 同一阶段被用户手动划除后的 UPDATE（如状态流重放）尊重这次划除，不把它强行塞回状态栏，
        // 也不让进度条在看似静止的通知上卡死；只有阶段切换或显式 START 重新进入时才清除划除标记并重贴。
        if (incoming.action == ACTION_UPDATE &&
            dismissedStage == incoming.stageKey &&
            foregroundStarted) {
            return START_NOT_STICKY
        }
        dismissedStage = null
        foregroundStarted = enterForeground(incoming)
        // 进入前台失败时系统已经在 enterForeground 里收尾：此时再画一张通知或
        // 启动 ticker，只会在通知栏闪一下谁也不会更新的幽灵倒计时。
        if (!foregroundStarted) return START_NOT_STICKY
        // enterForeground 已经贴出首帧，ticker 只负责后续的静默刷新。
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, TICK_INTERVAL_MS)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        request = null
        dismissedStage = null
        // 服务被系统或 stopService 直接销毁时也要撤下通知，否则它永远留在状态栏。
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        foregroundStarted = false
        markRunning(false)
        super.onDestroy()
    }

    private fun enterForeground(incoming: FocusTimerRequest): Boolean {
        val notification = buildNotification(incoming)
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
        } else {
            0
        }
        return try {
            ServiceCompat.startForeground(this, incoming.notificationId, notification, type)
            markRunning(true)
            true
        } catch (error: Exception) {
            // 系统拒绝进入前台状态时，静默结束服务比崩溃更安全；调用方已经收到
            // 自己的回退路径（静态进度通知）。
            markRunning(false)
            stopSelf()
            false
        }
    }

    private fun post(current: FocusTimerRequest) {
        val manager = getSystemService(NotificationManager::class.java) ?: return
        manager.notify(current.notificationId, buildNotification(current))
    }

    private fun stopTimer() {
        handler.removeCallbacksAndMessages(null)
        request = null
        dismissedStage = null
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        foregroundStarted = false
        markRunning(false)
        stopSelf()
    }

    private fun buildNotification(current: FocusTimerRequest): Notification {
        val now = System.currentTimeMillis()
        val maxProgress = if (current.totalSeconds > 0) current.totalSeconds else 1
        // 暂停后恢复的会话把 endsAtMs 整体后移了暂停时长，拿 startedAtMs 相减
        // 会把暂停的时间也算成"专注过"。进度只能按"分母 - 剩余"反推，先算剩余
        // 再夹到 [0, 分母]，通知栏才不会一次跳满。
        val remainingSeconds = ((current.endsAtMs - now) / 1000L).coerceAtLeast(0L)
        val progress = (maxProgress.toLong() - remainingSeconds)
            .coerceIn(0L, maxProgress.toLong())
            .toInt()
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.pacta_notification)
            // 标题固定为阶段名：剩余时间只由系统 Chronometer 表达一次。
            .setContentTitle(stageTitle(current))
            .setContentText(bodyText(current))
            // 实时进度条：每秒前进一格，但只在第一帧提示，之后静默刷新。
            .setProgress(maxProgress, progress, false)
            .setOnlyAlertOnce(true)
            .setUsesChronometer(true)
            .setChronometerCountDown(true)
            .setShowWhen(true)
            .setWhen(current.endsAtMs)
            .setOngoing(true)
            .setSilent(true)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            // 立即显示：默认的 10 秒延迟会让倒计时在通知栏"迟到"，而它正是
            // 用户此刻唯一要看的进度。
            .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
            .setContentIntent(contentIntent(current.payload))
            // 用户划走就尊重这次选择：删除事件记下当前登记，ticker 不再重发。
            .setDeleteIntent(deleteIntent())
            .build()
    }

    /// 阶段标题固定为这两种文案：通知里不再出现任何中圆点拼接。
    private fun stageTitle(current: FocusTimerRequest): String =
        if (current.isPreparing) TITLE_PREPARING else TITLE_FOCUSING

    /**
     * 正文：任务名（模式）加一行静态的预计时刻。
     *
     * 静态时刻只表达"这一段会在几点结束"，与系统 Chronometer 的实时读秒互不
     * 干扰；文案里不用中圆点，并列信息用全角括号与逗号。
     */
    private fun bodyText(current: FocusTimerRequest): String {
        val title = if (current.taskTitle.isBlank()) {
            stageTitle(current)
        } else if (current.modeLabel.isBlank()) {
            current.taskTitle
        } else {
            "${current.taskTitle}（${current.modeLabel}）"
        }
        val hint = expectedHint(current)
        return if (hint.isBlank()) title else "$title，$hint"
    }

    /// 预约准备指向进入专注的时刻，专注会话指向结束时刻。
    ///
    /// 请求里带了账号时区的格式化结果就直接用；没有时按本机时区渲染同一个
    /// 绝对时刻，绝不引入第二套时间口径。
    private fun expectedHint(current: FocusTimerRequest): String {
        val supplied = current.endsAtLabel.trim()
        if (supplied.isNotEmpty()) return supplied
        val clock = SimpleDateFormat("HH:mm", Locale.getDefault()).format(
            Date(current.endsAtMs),
        )
        return if (current.isPreparing) "预计 $clock 进入专注" else "预计 $clock 结束"
    }

    /// 点按通知回到进行中的会话；Dart 侧按 payload 打开同一会话。
    private fun contentIntent(payload: String): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_PAYLOAD, payload)
        }
        // Android 12 起 PendingIntent 必须显式声明可变性；点按只读负载，用不可变。
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(this, CONTENT_REQUEST_CODE, intent, flags)
    }

    /// 划除通知的回执：只回到本服务，不启动 Activity，也不重建任何计时。
    private fun deleteIntent(): PendingIntent {
        val intent = Intent(this, FocusTimerForegroundService::class.java).apply {
            action = ACTION_DISMISSED
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getService(this, DELETE_REQUEST_CODE, intent, flags)
    }

    /// 与 Dart 侧 `pacta_focus_status_v2` 保持同一语义：可见、无声、不震动。
    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "专注状态",
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = "显示正在进行的预约或专注倒计时。"
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private data class FocusTimerRequest(
        val action: String,
        val notificationId: Int,
        val titlePrefix: String,
        val taskTitle: String,
        val modeLabel: String,
        val startedAtMs: Long,
        val endsAtMs: Long,
        val totalSeconds: Int,
        val payload: String,
        val preparing: Boolean,
        val endsAtLabel: String,
    ) {
        /// 一次登记的身份：阶段 + 结束时刻 + 任务。
        ///
        /// 划除标记按它比较，所以"预约准备转专注"和"换了任务"都会自然解除
        /// 划除，而同一阶段的每秒刷新不会把它变回"未划除"。
        val stageKey: String
            get() = "$notificationId|$preparing|$endsAtMs|$taskTitle"

        /// 预约准备阶段由 Dart 侧以标题前缀表达；缺省时按专注处理。
        val isPreparing: Boolean
            get() = preparing || titlePrefix.contains(TITLE_PREPARING)

        companion object {
            fun from(intent: Intent?): FocusTimerRequest? {
                if (intent == null) return null
                val now = System.currentTimeMillis()
                return FocusTimerRequest(
                    action = intent.action ?: ACTION_START,
                    notificationId = intent.getIntExtra(
                        EXTRA_NOTIFICATION_ID,
                        DEFAULT_NOTIFICATION_ID,
                    ),
                    titlePrefix = intent.getStringExtra(EXTRA_TITLE_PREFIX).orEmpty(),
                    taskTitle = intent.getStringExtra(EXTRA_TASK_TITLE).orEmpty(),
                    modeLabel = intent.getStringExtra(EXTRA_MODE_LABEL).orEmpty(),
                    startedAtMs = intent.getLongExtra(EXTRA_STARTED_AT_MS, now),
                    endsAtMs = intent.getLongExtra(EXTRA_ENDS_AT_MS, now),
                    totalSeconds = intent.getIntExtra(EXTRA_TOTAL_SECONDS, 0),
                    payload = intent.getStringExtra(EXTRA_PAYLOAD).orEmpty(),
                    preparing = intent.getBooleanExtra(EXTRA_PREPARING, false),
                    endsAtLabel = intent.getStringExtra(EXTRA_ENDS_AT_LABEL).orEmpty(),
                )
            }
        }
    }

    companion object {
        const val ACTION_START = "START"
        const val ACTION_UPDATE = "UPDATE"
        const val ACTION_STOP = "STOP"

        /// 通知被用户划走时系统回送到本服务的动作。
        const val ACTION_DISMISSED = "DISMISSED"

        const val CHANNEL_ID = "pacta_focus_status_v2"
        const val DEFAULT_NOTIFICATION_ID = 2200

        /// 两个阶段标题：全项目禁中圆点，也不在标题里拼剩余时间。
        const val TITLE_PREPARING = "预约准备中"
        const val TITLE_FOCUSING = "专注进行中"

        const val EXTRA_NOTIFICATION_ID = "notificationId"
        const val EXTRA_TITLE_PREFIX = "titlePrefix"
        const val EXTRA_TASK_TITLE = "taskTitle"
        const val EXTRA_MODE_LABEL = "modeLabel"
        const val EXTRA_STARTED_AT_MS = "startedAtMs"
        const val EXTRA_ENDS_AT_MS = "endsAtMs"
        const val EXTRA_TOTAL_SECONDS = "totalSeconds"

        /// 预约准备阶段为 true；Dart 侧显式给值，标题前缀只作旧调用方的兜底。
        const val EXTRA_PREPARING = "preparing"

        /// 账号时区下的"预计 HH:mm 进入专注 / 结束"文案；空时按本机时区渲染。
        const val EXTRA_ENDS_AT_LABEL = "endsAtLabel"

        /// MainActivity 读取它，把点按事件交回 Dart。
        const val EXTRA_PAYLOAD = "pacta_notification_payload"

        private const val TICK_INTERVAL_MS = 1000L
        private const val CONTENT_REQUEST_CODE = 2200
        private const val DELETE_REQUEST_CODE = 2201

        @Volatile
        private var runningState: Boolean = false

        /// 进程内是否真的有一个前台计时服务在跑。
        ///
        /// 只用于回答"现在停止是不是空操作"：没有服务时绝不能为了发送 STOP 而
        /// 冷启动一个前台服务，否则每次启动应用都会闪一下通知。
        val running: Boolean
            get() = runningState

        /// 生命周期钩子回写运行状态；MainActivity 只读 [running]。
        fun markRunning(value: Boolean) {
            runningState = value
        }
    }
}
