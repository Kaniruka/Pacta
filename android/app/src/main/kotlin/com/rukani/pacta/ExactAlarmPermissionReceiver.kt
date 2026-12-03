package com.rukani.pacta

import android.app.AlarmManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * 精确闹钟能力变更的接收器（C2）。
 *
 * Android 14+ 默认收回 SCHEDULE_EXACT_ALARM；Pacta 不走 Google Play，声明了
 * USE_EXACT_ALARM 之后默认拥有该能力，但用户仍可在系统设置里改写它。系统在
 * 该能力被授予时发出 SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED，这里把它
 * 转成一次通道事件，由 [MainActivity] 推给 Dart。
 *
 * 接收器不自己排程：单条提醒的时区、账号与偏移都只有 Dart 侧完整知道，这里
 * 只负责把"能力变了"及时送达，Dart 收到后统一重排全部提醒。
 */
class ExactAlarmPermissionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action != ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED) return
        val granted = runCatching {
            val alarmManager = context.getSystemService(AlarmManager::class.java)
            alarmManager?.canScheduleExactAlarms() ?: false
        }.getOrDefault(false)
        MainActivity.deliverExactAlarmPermissionChange(granted)
    }

    companion object {
        /// 系统在精确闹钟能力被授予（或收回后重新授予）时发出的动作。
        ///
        /// 常量自 API 31 起可用；先按平台常量取，取不到时用同一字面量兜底，
        /// 这样接收器在旧 SDK 上编译与运行都不会因为常量缺失而炸掉。
        val ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED: String =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                AlarmManager.ACTION_SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED
            } else {
                "android.app.action.SCHEDULE_EXACT_ALARM_PERMISSION_STATE_CHANGED"
            }
    }
}
