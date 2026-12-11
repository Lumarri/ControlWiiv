package com.flufu.control_wiiv

import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.view.Surface
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity(), SensorEventListener {
    private lateinit var sensors: SensorManager
    private var sink: EventChannel.EventSink? = null
    private val accel = doubleArrayOf(0.0, 0.0, 1.0)
    private val gyro = doubleArrayOf(0.0, 0.0, 0.0)
    private var lastEmit = 0L
    private var accelTimestamp = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        sensors = getSystemService(SENSOR_SERVICE) as SensorManager
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "controlwiiv/device")
            .setMethodCallHandler { call, result ->
                val prefs = getSharedPreferences("controller", MODE_PRIVATE)
                when (call.method) {
                    "info" -> result.success(mapOf(
                        "gyro" to (sensors.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null),
                        "accelerometer" to (sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null)))
                    "load" -> result.success(mapOf(
                        "host" to prefs.getString("host", ""),
                        "usb" to prefs.getBoolean("usb", false),
                        "motion" to prefs.getBoolean("motion", true),
                        "gain" to prefs.getFloat("gain", 1f).toDouble(),
                        "deadZone" to prefs.getFloat("deadZone", .12f).toDouble(),
                        "invert" to prefs.getBoolean("invert", false),
                        "haptics" to prefs.getBoolean("haptics", true)))
                    "save" -> {
                        prefs.edit()
                            .putString("host", call.argument<String>("host") ?: "")
                            .putBoolean("usb", call.argument<Boolean>("usb") ?: false)
                            .putBoolean("motion", call.argument<Boolean>("motion") ?: true)
                            .putFloat("gain", (call.argument<Number>("gain") ?: 1).toFloat())
                            .putFloat("deadZone", (call.argument<Number>("deadZone") ?: .12).toFloat())
                            .putBoolean("invert", call.argument<Boolean>("invert") ?: false)
                            .putBoolean("haptics", call.argument<Boolean>("haptics") ?: true)
                            .apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "controlwiiv/motion")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink?) {
                    sink = eventSink
                    startSensors()
                }
                override fun onCancel(arguments: Any?) {
                    sensors.unregisterListener(this@MainActivity)
                    sink = null
                }
            })
    }

    private fun startSensors() {
        sensors.unregisterListener(this)
        if (sink == null) return
        for (kind in listOf(Sensor.TYPE_ACCELEROMETER, Sensor.TYPE_GYROSCOPE)) {
            sensors.getDefaultSensor(kind)?.let { sensors.registerListener(this, it, 16000) }
        }
    }

    override fun onResume() { super.onResume(); if (::sensors.isInitialized) startSensors() }
    override fun onPause() { if (::sensors.isInitialized) sensors.unregisterListener(this); super.onPause() }

    @Suppress("DEPRECATION")
    override fun onSensorChanged(event: SensorEvent) {
        val x = event.values[0].toDouble()
        val y = event.values[1].toDouble()
        val z = event.values[2].toDouble()
        // Rotate the sensor's portrait axes to the actual landscape display.
        val rotated = when (windowManager.defaultDisplay.rotation) {
            Surface.ROTATION_90 -> doubleArrayOf(-y, x, z)
            Surface.ROTATION_180 -> doubleArrayOf(-x, -y, z)
            Surface.ROTATION_270 -> doubleArrayOf(y, -x, z)
            else -> doubleArrayOf(x, y, z)
        }
        if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
            for (i in 0..2) accel[i] = rotated[i] / SensorManager.GRAVITY_EARTH
            accelTimestamp = event.timestamp / 1000
        } else if (event.sensor.type == Sensor.TYPE_GYROSCOPE) {
            for (i in 0..2) gyro[i] = Math.toDegrees(rotated[i])
        }
        // No invented timestamps: DSU motion time only advances on accelerometer data.
        if (event.timestamp - lastEmit >= 15000000 && accelTimestamp != 0L) {
            lastEmit = event.timestamp
            sink?.success(listOf(accel[0], accel[1], accel[2], gyro[0], gyro[1], gyro[2], accelTimestamp))
        }
    }
    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
