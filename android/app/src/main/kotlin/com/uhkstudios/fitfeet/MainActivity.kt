package com.uhkstudios.fitfeet

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity (not FlutterActivity) is required by the health
// plugin, otherwise the Health Connect permission screen never opens.
class MainActivity : FlutterFragmentActivity() {

    private val main = Handler(Looper.getMainLooper())
    private lateinit var heartRate: HeartRateStrap
    private var pressureListener: SensorEventListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        heartRate = HeartRateStrap(applicationContext)
        val sensors = getSystemService(Context.SENSOR_SERVICE) as SensorManager

        MethodChannel(messenger, "fitfeet/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasStepCounter" ->
                    result.success(sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) != null)
                "hasBarometer" ->
                    result.success(sensors.getDefaultSensor(Sensor.TYPE_PRESSURE) != null)
                "readStepCounter" -> readStepCounterOnce(sensors, result)
                "updateWidget" -> {
                    @Suppress("UNCHECKED_CAST")
                    val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                    FitFeetWidget.save(applicationContext, args)
                    result.success(true)
                }
                "hrIsSupported" -> result.success(heartRate.isSupported())
                "hrIsEnabled" -> result.success(heartRate.isEnabled())
                "hrStartScan" -> result.success(heartRate.startScan())
                "hrStopScan" -> { heartRate.stopScan(); result.success(true) }
                "hrConnect" -> {
                    val address = call.argument<String>("address")
                    result.success(address != null && heartRate.connect(address))
                }
                "hrDisconnect" -> { heartRate.disconnect(); result.success(true) }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "fitfeet/heartrate").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                heartRate.sink = events
            }
            override fun onCancel(arguments: Any?) {
                heartRate.sink = null
            }
        })

        EventChannel(messenger, "fitfeet/pressure").setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                val sensor = sensors.getDefaultSensor(Sensor.TYPE_PRESSURE)
                if (sensor == null) {
                    events.endOfStream()
                    return
                }
                val l = object : SensorEventListener {
                    override fun onSensorChanged(e: SensorEvent) {
                        events.success(e.values[0].toDouble())
                    }
                    override fun onAccuracyChanged(s: Sensor?, a: Int) {}
                }
                pressureListener = l
                // About one reading per second is plenty for counting floors.
                sensors.registerListener(l, sensor, 1_000_000)
            }
            override fun onCancel(arguments: Any?) {
                pressureListener?.let { sensors.unregisterListener(it) }
                pressureListener = null
            }
        })
    }

    /** Reads the phone's step counter (steps since the phone was switched on). */
    private fun readStepCounterOnce(sensors: SensorManager, result: MethodChannel.Result) {
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (sensor == null) {
            result.success(null)
            return
        }
        var answered = false
        lateinit var listener: SensorEventListener
        val timeout = Runnable {
            if (!answered) {
                answered = true
                sensors.unregisterListener(listener)
                result.success(null)
            }
        }
        listener = object : SensorEventListener {
            override fun onSensorChanged(e: SensorEvent) {
                if (answered) return
                answered = true
                main.removeCallbacks(timeout)
                sensors.unregisterListener(this)
                result.success(e.values[0].toLong())
            }
            override fun onAccuracyChanged(s: Sensor?, a: Int) {}
        }
        try {
            sensors.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
            main.postDelayed(timeout, 4000)
        } catch (e: Exception) {
            answered = true
            result.success(null)
        }
    }

    override fun onDestroy() {
        if (::heartRate.isInitialized) heartRate.disconnect()
        super.onDestroy()
    }
}
