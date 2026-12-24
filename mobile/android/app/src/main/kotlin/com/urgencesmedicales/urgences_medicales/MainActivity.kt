package com.urgencesmedicales.urgences_medicales

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.min

class MainActivity : FlutterFragmentActivity() {
  private val eventChannelName = "najd_alerte/privacy_sensor"
  private val methodChannelName = "najd_alerte/privacy_sensor_info"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)

    val sensorManager = getSystemService(Context.SENSOR_SERVICE) as SensorManager
    val handler = PrivacySensorStreamHandler(sensorManager)

    EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
      .setStreamHandler(handler)

    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "getInfo" -> result.success(handler.getSensorInfo())
          else -> result.notImplemented()
        }
      }
  }
}

private class PrivacySensorStreamHandler(
  private val sensorManager: SensorManager,
) : EventChannel.StreamHandler, SensorEventListener {

  private var eventSink: EventChannel.EventSink? = null
  private val proximitySensor: Sensor? = sensorManager.getDefaultSensor(Sensor.TYPE_PROXIMITY)

  private var proximityNear = false
  private var lastEmittedNear: Boolean? = null

  fun getSensorInfo(): Map<String, Any> {
    val name = proximitySensor?.name ?: "Aucun capteur de proximité détecté"
    return mapOf(
      "available" to (proximitySensor != null),
      "hasProximity" to (proximitySensor != null),
      "hasAccelerometer" to false,
      "summary" to name,
    )
  }

  override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
    eventSink = events
    proximityNear = false
    lastEmittedNear = null

    proximitySensor?.let {
      sensorManager.registerListener(this, it, SensorManager.SENSOR_DELAY_FASTEST)
    }
    emitIfChanged(force = true)
  }

  override fun onCancel(arguments: Any?) {
    sensorManager.unregisterListener(this)
    eventSink = null
  }

  override fun onSensorChanged(event: SensorEvent?) {
    if (event == null || event.sensor.type != Sensor.TYPE_PROXIMITY) return
    val distance = event.values.firstOrNull() ?: return
    val maxRange = proximitySensor?.maximumRange ?: 5.0f
    val threshold = min(maxRange, 4.5f).coerceAtLeast(0.5f)
    proximityNear = distance < threshold
    emitIfChanged()
  }

  override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
    // Rien à faire.
  }

  private fun emitIfChanged(force: Boolean = false) {
    if (!force && proximityNear == lastEmittedNear) return
    lastEmittedNear = proximityNear

    eventSink?.success(
      mapOf(
        "masked" to proximityNear,
        "proximityNear" to proximityNear,
        "tiltMasked" to false,
        "summary" to (proximitySensor?.name ?: "Capteur de proximité indisponible"),
      ),
    )
  }
}
