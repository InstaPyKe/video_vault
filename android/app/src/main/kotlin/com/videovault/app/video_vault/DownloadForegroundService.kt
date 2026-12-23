package com.videovault.app.video_vault

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

class DownloadForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "video_vault_downloads"
        const val CHANNEL_NAME = "Video Downloads"
        const val NOTIFICATION_ID = 9001

        const val ACTION_START_OR_UPDATE = "ACTION_START_OR_UPDATE"
        const val ACTION_COMPLETE = "ACTION_COMPLETE"
        const val ACTION_FAIL = "ACTION_FAIL"
        const val ACTION_CANCEL = "ACTION_CANCEL"

        const val EXTRA_TASK_ID = "task_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_PROGRESS = "progress"
        const val EXTRA_SPEED = "speed"
        const val EXTRA_DOWNLOADED_BYTES = "downloaded_bytes"
        const val EXTRA_TOTAL_BYTES = "total_bytes"
        const val EXTRA_ERROR_MESSAGE = "error_message"

        private val activeTaskIds = mutableSetOf<String>()
        var isServiceRunning = false
            private set
    }

    private var wakeLock: PowerManager.WakeLock? = null
    private lateinit var notificationManager: NotificationManager

    override fun onCreate() {
        super.onCreate()
        isServiceRunning = true
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        createNotificationChannel()
        acquireWakeLock()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) return START_NOT_STICKY

        when (intent.action) {
            ACTION_START_OR_UPDATE -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: "default"
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "Video Download"
                val progress = intent.getIntExtra(EXTRA_PROGRESS, 0)
                val speed = intent.getStringExtra(EXTRA_SPEED) ?: ""

                activeTaskIds.add(taskId)
                val notification = buildProgressNotification(title, progress, speed)

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                        startForeground(
                            NOTIFICATION_ID,
                            notification,
                            ServiceInfo.FOREGROUND_SERVICE_TYPE_DATA_SYNC
                        )
                    } else {
                        startForeground(NOTIFICATION_ID, notification)
                    }
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }

                notificationManager.notify(NOTIFICATION_ID, notification)
            }

            ACTION_COMPLETE -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: ""
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "Video Download"

                activeTaskIds.remove(taskId)

                val completeNotification = buildCompletionNotification(title)
                // Use a separate ID for completed notification so it persists after foreground service stops
                val completionId = taskId.hashCode()
                notificationManager.notify(completionId, completeNotification)

                if (activeTaskIds.isEmpty()) {
                    stopForegroundService()
                }
            }

            ACTION_FAIL -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: ""
                val title = intent.getStringExtra(EXTRA_TITLE) ?: "Video Download"
                val errorMsg = intent.getStringExtra(EXTRA_ERROR_MESSAGE) ?: "Download failed"

                activeTaskIds.remove(taskId)

                val failNotification = buildFailureNotification(title, errorMsg)
                val failId = taskId.hashCode()
                notificationManager.notify(failId, failNotification)

                if (activeTaskIds.isEmpty()) {
                    stopForegroundService()
                }
            }

            ACTION_CANCEL -> {
                val taskId = intent.getStringExtra(EXTRA_TASK_ID) ?: ""
                activeTaskIds.remove(taskId)

                if (activeTaskIds.isEmpty()) {
                    notificationManager.cancel(NOTIFICATION_ID)
                    stopForegroundService()
                }
            }
        }

        return START_NOT_STICKY
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Shows live download progress on top status/navigation bar"
                enableLights(true)
                lightColor = Color.CYAN
                enableVibration(false)
                setShowBadge(true)
            }
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun getOpenAppPendingIntent(): PendingIntent {
        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        } ?: Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }

        return PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
    }

    @Suppress("DEPRECATION")
    private fun buildProgressNotification(title: String, progress: Int, speed: String): Notification {
        val pendingIntent = getOpenAppPendingIntent()

        val contentText = if (speed.isNotEmpty()) {
            "$progress% • $speed"
        } else {
            "$progress%"
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Downloading: $title")
            .setContentText(contentText)
            .setSmallIcon(android.R.drawable.stat_sys_download)
            .setProgress(100, progress, false)
            .setOngoing(true)
            .setAutoCancel(false)
            .setContentIntent(pendingIntent)
            .setOnlyAlertOnce(true)
            .build()
    }

    @Suppress("DEPRECATION")
    private fun buildCompletionNotification(title: String): Notification {
        val pendingIntent = getOpenAppPendingIntent()

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Download Complete")
            .setContentText("$title saved to Downloads")
            .setSmallIcon(android.R.drawable.stat_sys_download_done)
            .setProgress(0, 0, false)
            .setOngoing(false)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    @Suppress("DEPRECATION")
    private fun buildFailureNotification(title: String, error: String): Notification {
        val pendingIntent = getOpenAppPendingIntent()

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("Download Failed: $title")
            .setContentText(error)
            .setSmallIcon(android.R.drawable.stat_notify_error)
            .setProgress(0, 0, false)
            .setOngoing(false)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun acquireWakeLock() {
        if (wakeLock == null) {
            val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = powerManager.newWakeLock(
                PowerManager.PARTIAL_WAKE_LOCK,
                "VideoVault::DownloadWakeLock"
            ).apply {
                setReferenceCounted(false)
                acquire(3 * 60 * 60 * 1000L) // 3 hours timeout safety
            }
        }
    }

    private fun releaseWakeLock() {
        wakeLock?.let {
            if (it.isHeld) {
                it.release()
            }
        }
        wakeLock = null
    }

    private fun stopForegroundService() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onDestroy() {
        isServiceRunning = false
        activeTaskIds.clear()
        releaseWakeLock()
        super.onDestroy()
    }
}
