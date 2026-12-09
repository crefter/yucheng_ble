package com.crefter.yuchengplugin.yucheng_ble.service

import com.yucheng.ycbtsdk.YCBTClient
import com.crefter.yuchengplugin.yucheng_ble.YuchengBackgroundSleep
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Log
import androidx.annotation.RequiresApi
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import com.crefter.yuchengplugin.yucheng_ble.YuchengCore
import com.crefter.yuchengplugin.yucheng_ble.YuchengDiagnostics
import com.crefter.yuchengplugin.yucheng_ble.YuchengHealthDataConverter
import com.crefter.yuchengplugin.yucheng_ble.YuchengHealthSportData
import com.crefter.yuchengplugin.yucheng_ble.YuchengSleepData
import com.crefter.yuchengplugin.yucheng_ble.YuchengSleepDataConverter
import com.crefter.yuchengplugin.yucheng_ble.YuchengSportDataConverter
import com.crefter.yuchengplugin.yucheng_ble.data.remote.ApiClient
import com.crefter.yuchengplugin.yucheng_ble.data.remote.YuchengApiConfig
import com.crefter.yuchengplugin.yucheng_ble.data.remote.YuchengInternetChecker
import com.crefter.yuchengplugin.yucheng_ble.data.remote.YuchengRepository
import com.crefter.yuchengplugin.yucheng_ble.entity.StartEndTimestamp
import com.crefter.yuchengplugin.yucheng_ble.entity.YuchengFlavor
import com.google.gson.Gson
import com.google.gson.GsonBuilder
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.FlowPreview
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.time.Duration.Companion.minutes

class YuchengBleService : Service() {
    private val scope = CoroutineScope(Dispatchers.IO + SupervisorJob())
    private var gson: Gson? = null
    private var job: Job? = null
    private var delayInMinutes: Int = DEFAULT_DELAY

    override fun onCreate() {
        super.onCreate()
        isRunning.value = true
        Log.e(YUCH_TAG, "Service: onCreate: begin!")
        gson = GsonBuilder().create()
        YuchengCore.init(applicationContext)
        YuchengDiagnostics.summary("background_started")
    }

    @OptIn(FlowPreview::class)
    @RequiresApi(Build.VERSION_CODES.O)
    private suspend fun readData() {
        YuchengDiagnostics.summary("background_read_requested")
        val isConnected = YuchengCore.isConnected()
        if (!isConnected) {
            Log.i(YUCH_TAG, "Service: Not connected, try reconnect!")
            try {
                YuchengCore.reconnect(null, 30)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                YuchengDiagnostics.summary("background_read_skipped", "reason=reconnect_failed")
                return
            }
        }
        val flavorString = YuchengCore.storage?.readFlavor() ?: return
        val flavor = YuchengFlavor.fromString(flavorString)
        Log.i(YUCH_TAG, "readData: flavor = $flavor")
        val tokenStorage = YuchengCore.tokenStorage ?: return
        val token = tokenStorage.getToken(flavor)
        if (token == null) {
            YuchengDiagnostics.summary("background_read_skipped", "reason=missing_auth")
            if (tokenIsNullCount >= MAX_TOKEN_IS_NULL_COUNT) {
                Log.e(YUCH_TAG, "Service: read data: token is null max count reached, stop service!")
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return
            }
            tokenIsNullCount++
            return
        }
        tokenIsNullCount = 0
        val config = YuchengApiConfig.fromFlavor(flavor)
        val repo = YuchengRepository(ApiClient.forHistoryRead(tokenStorage, config, flavor, token.access), config)
        val host = YuchengBackgroundSleep.begin
        val address = YuchengCore.connectedAddress()
        val transport = YCBTClient.getGatt()
        val sink = address?.let { host?.invoke(config.sleepBaseUrl, it, token.access) }
        Log.i(YUCH_TAG, "Service: After reconnect::")
        Log.i(YUCH_TAG, "Service: Check internet connection")
        val hasInternet = YuchengInternetChecker.hasInternet(ApiClient.getClientForCheckInternet())
        Log.e(YUCH_TAG, "Service: internet connection is $hasInternet")
        if (!hasInternet && host == null) {
            YuchengDiagnostics.summary("background_read_skipped", "reason=no_network")
            return
        }
        val startEnd = StartEndTimestamp.service()
        Log.i(YUCH_TAG, "startEnd timestamp for service = $startEnd")
        val sleepData = if (host != null && sink == null) null else try {
            YuchengCore.getSleepData(
                true, startTimestamp = startEnd.start, startEnd.end,
                YuchengSleepDataConverter(gson!!), readOnlyBackground = true
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            YuchengDiagnostics.summary("background_read_failed", "category=sleep")
            null
        }
        if (sink != null && !sleepData.isNullOrEmpty() && transport != null &&
            transport === YCBTClient.getGatt() && address != null && YuchengCore.isConnectedTo(address)) {
            try {
                sink(YuchengRepository.sleepBody(sleepData, Build.ID))
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                YuchengDiagnostics.summary("background_stage_failed", "category=sleep_store")
            }
        }
        if (!hasInternet) return
        val healthData = try {
            YuchengCore.getHealthSportData(
                true, startEnd.start, startEnd.end,
                YuchengSportDataConverter(gson!!), YuchengHealthDataConverter(gson!!), readOnlyBackground = true
            )
        } catch (e: CancellationException) {
            throw e
        } catch (e: Exception) {
            YuchengDiagnostics.summary("background_read_failed", "category=health_sport")
            null
        }
        sendDataToServer(repo, if (host == null) sleepData else null, healthData)
        Log.i(YUCH_TAG, "READ DATA FROM SERVICE!!!")
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private suspend fun sendDataToServer(
        repo: YuchengRepository,
        sleepData: List<YuchengSleepData>?,
        healthData: YuchengHealthSportData?
    ) {
        Log.i(YUCH_TAG, "sendDataToServer")
        val id = Build.ID

        // Null means the read failed; successful empty reads still reach the backend.
        if (sleepData != null) {
            try {
                repo.saveSleep(sleepData, id)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.e(YUCH_TAG, "Sleep upload failed")
            }
        }
        if (healthData != null) {
            try {
                repo.saveHealth(healthData, id)
            } catch (e: CancellationException) {
                throw e
            } catch (e: Exception) {
                Log.e(YUCH_TAG, "Health upload failed")
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == "STOP_SERVICE") {
            Log.e(YUCH_TAG, "SERVICE STOP!")
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }

        try {
            Log.e(YUCH_TAG, "Service: onStartCommand: Try start notification")
            startForegroundService()
            Log.e(YUCH_TAG, "Service: onStartCommand: Success!")
        } catch (e: Exception) {
            Log.e(YUCH_TAG, "Service: onStartCommand: Error: $e")
        }
        if (job?.isActive != true) {
            job = scope.launch {
                while (isActive) {
                    delayInMinutes = YuchengCore.storage?.readDelay() ?: DEFAULT_DELAY
                    Log.e(
                        YUCH_TAG,
                        "Service: onStartCommand: Service delay in minutes = $delayInMinutes"
                    )
                    delay(delayInMinutes.minutes)
                    readData()
                }
            }
        }

        return START_STICKY
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun startForegroundService() {
        val channelId = "sleepring_ble_service"

        val manager = this.getSystemService(NotificationManager::class.java)

        val channel = NotificationChannel(
            channelId,
            "Sleepring BLE",
            NotificationManager.IMPORTANCE_LOW
        )

        manager.createNotificationChannel(channel)

        val intent = packageManager.getLaunchIntentForPackage(packageName)

        val pendingIntent = PendingIntent.getActivity(
            this,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val notification = NotificationCompat.Builder(this, channelId)
            .setContentTitle("Sleeptery")
            .setContentText("Следим за твоим сном...")
            .setOngoing(true)
            .setSmallIcon(applicationInfo.icon)
            .setContentIntent(pendingIntent)
            .setAutoCancel(false)
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            Log.e(YUCH_TAG, "Service: ServiceCompat.startForeground")
            ServiceCompat.startForeground(
                this,
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
            )
        } else {
            Log.e(YUCH_TAG, "Service: startForeground")
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    override fun onBind(p0: Intent?): IBinder? {
        return null
    }

    override fun onDestroy() {
        isRunning.value = false
        YuchengDiagnostics.summary("background_stopped")
        job?.cancel()
        super.onDestroy()
    }

    companion object {
        fun stopService(context: Context) {
            Log.e(YUCH_TAG, "Service stop!!!")
            val intent = Intent(context, YuchengBleService::class.java)
            intent.action = "STOP_SERVICE"
            context.startService(intent)
        }

        fun startService(context: Context) {
            Log.e(YUCH_TAG, "Start service!!! Context = $context")
            val intent = Intent(context, YuchengBleService::class.java)
            ContextCompat.startForegroundService(context, intent)
        }

        suspend fun restartService(context: Context) {
            if (!isRunning.value) {
                startService(context)
            } else {
                Log.e(YUCH_TAG, "startService: Service has ran yet, restart!!!")
                stopService(context)
                isRunning.first {
                    !it
                }
                startService(context)
            }
        }

        var isRunning = MutableStateFlow(false)
        private const val MAX_TOKEN_IS_NULL_COUNT = 3
        @Volatile
        private var tokenIsNullCount = 0
        private const val NOTIFICATION_ID = 3040
        private const val DEFAULT_DELAY = 1
        private const val YUCH_TAG = "YUCH_API SERVICE"
    }
}
