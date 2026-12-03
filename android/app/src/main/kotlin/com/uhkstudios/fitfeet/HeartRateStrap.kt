package com.uhkstudios.fitfeet

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import io.flutter.plugin.common.EventChannel
import java.util.UUID

/**
 * Talks to Bluetooth heart-rate straps and armbands using the standard
 * Bluetooth "Heart Rate" service, which Polar, Wahoo, Garmin HRM, Coospo,
 * Magene and most other straps support. Written directly against Android's
 * Bluetooth API so the app needs no paid third-party Bluetooth library.
 */
@SuppressLint("MissingPermission")
class HeartRateStrap(private val context: Context) {

    companion object {
        val HR_SERVICE: UUID = UUID.fromString("0000180d-0000-1000-8000-00805f9b34fb")
        val HR_MEASUREMENT: UUID = UUID.fromString("00002a37-0000-1000-8000-00805f9b34fb")
        val CCC_DESCRIPTOR: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")
        val BATTERY_SERVICE: UUID = UUID.fromString("0000180f-0000-1000-8000-00805f9b34fb")
        val BATTERY_LEVEL: UUID = UUID.fromString("00002a19-0000-1000-8000-00805f9b34fb")
    }

    var sink: EventChannel.EventSink? = null
    private val main = Handler(Looper.getMainLooper())
    private val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
    private val adapter: BluetoothAdapter? get() = manager?.adapter
    private var gatt: BluetoothGatt? = null
    private var scanning = false
    private var wantConnected = false
    private var lastAddress: String? = null

    fun isSupported() = adapter != null &&
        context.packageManager.hasSystemFeature("android.hardware.bluetooth_le")

    fun isEnabled() = adapter?.isEnabled == true

    private fun send(event: Map<String, Any?>) {
        main.post { sink?.success(event) }
    }

    private val scanCallback = object : ScanCallback() {
        override fun onScanResult(callbackType: Int, result: ScanResult) {
            var name: String? = null
            try { name = result.device.name } catch (_: SecurityException) {}
            if (name.isNullOrBlank()) name = result.scanRecord?.deviceName
            if (name.isNullOrBlank()) name = "Heart-rate sensor"
            send(mapOf("type" to "device", "name" to name, "address" to result.device.address, "rssi" to result.rssi))
        }

        override fun onScanFailed(errorCode: Int) {
            scanning = false
            send(mapOf("type" to "scanError", "code" to errorCode))
        }
    }

    fun startScan(): Boolean {
        val scanner = adapter?.bluetoothLeScanner ?: return false
        if (scanning) return true
        return try {
            val filter = ScanFilter.Builder().setServiceUuid(ParcelUuid(HR_SERVICE)).build()
            val settings = ScanSettings.Builder().setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY).build()
            scanner.startScan(listOf(filter), settings, scanCallback)
            scanning = true
            // Stop by itself after 20 seconds to save battery.
            main.postDelayed({ stopScan() }, 20_000)
            true
        } catch (e: Exception) {
            false
        }
    }

    fun stopScan() {
        if (!scanning) return
        scanning = false
        try { adapter?.bluetoothLeScanner?.stopScan(scanCallback) } catch (_: Exception) {}
        send(mapOf("type" to "scanStopped"))
    }

    fun connect(address: String): Boolean {
        stopScan()
        disconnectGatt()
        var device: BluetoothDevice? = null
        try { device = adapter?.getRemoteDevice(address) } catch (_: Exception) {}
        if (device == null) return false
        wantConnected = true
        lastAddress = address
        send(mapOf("type" to "state", "state" to "connecting", "address" to address))
        gatt = device.connectGatt(context, false, gattCallback, BluetoothDevice.TRANSPORT_LE)
        return gatt != null
    }

    fun disconnect() {
        wantConnected = false
        lastAddress = null
        disconnectGatt()
        send(mapOf("type" to "state", "state" to "disconnected"))
    }

    private fun disconnectGatt() {
        try {
            gatt?.disconnect()
            gatt?.close()
        } catch (_: Exception) {}
        gatt = null
    }

    private val gattCallback = object : BluetoothGattCallback() {
        override fun onConnectionStateChange(g: BluetoothGatt, status: Int, newState: Int) {
            if (newState == BluetoothProfile.STATE_CONNECTED) {
                send(mapOf("type" to "state", "state" to "connected", "address" to g.device.address))
                main.post { g.discoverServices() }
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                try { g.close() } catch (_: Exception) {}
                if (gatt == g) gatt = null
                val address = lastAddress
                if (wantConnected && address != null) {
                    // Strap dropped out (sweat, distance). Try again shortly.
                    send(mapOf("type" to "state", "state" to "reconnecting", "address" to address))
                    main.postDelayed({ if (wantConnected && gatt == null) connect(address) }, 2500)
                } else {
                    send(mapOf("type" to "state", "state" to "disconnected"))
                }
            }
        }

        override fun onServicesDiscovered(g: BluetoothGatt, status: Int) {
            val ch = g.getService(HR_SERVICE)?.getCharacteristic(HR_MEASUREMENT)
            if (ch == null) {
                send(mapOf("type" to "error", "message" to "This device has no heart-rate service"))
                return
            }
            g.setCharacteristicNotification(ch, true)
            val desc = ch.getDescriptor(CCC_DESCRIPTOR) ?: return
            if (Build.VERSION.SDK_INT >= 33) {
                g.writeDescriptor(desc, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE)
            } else {
                @Suppress("DEPRECATION")
                desc.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                @Suppress("DEPRECATION")
                g.writeDescriptor(desc)
            }
        }

        override fun onDescriptorWrite(g: BluetoothGatt, d: BluetoothGattDescriptor, status: Int) {
            // After notifications are on, ask for the battery level once.
            val battery = g.getService(BATTERY_SERVICE)?.getCharacteristic(BATTERY_LEVEL) ?: return
            @Suppress("DEPRECATION")
            g.readCharacteristic(battery)
        }

        // Android 13+
        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) {
            handle(c.uuid, value)
        }

        // Android 12 and lower
        @Deprecated("Deprecated in Java")
        override fun onCharacteristicChanged(g: BluetoothGatt, c: BluetoothGattCharacteristic) {
            if (Build.VERSION.SDK_INT < 33) {
                @Suppress("DEPRECATION")
                handle(c.uuid, c.value ?: return)
            }
        }

        override fun onCharacteristicRead(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray, status: Int) {
            if (c.uuid == BATTERY_LEVEL && value.isNotEmpty()) {
                send(mapOf("type" to "battery", "level" to (value[0].toInt() and 0xFF)))
            }
        }

        @Deprecated("Deprecated in Java")
        override fun onCharacteristicRead(g: BluetoothGatt, c: BluetoothGattCharacteristic, status: Int) {
            if (Build.VERSION.SDK_INT < 33 && c.uuid == BATTERY_LEVEL) {
                @Suppress("DEPRECATION")
                val v = c.value ?: return
                if (v.isNotEmpty()) send(mapOf("type" to "battery", "level" to (v[0].toInt() and 0xFF)))
            }
        }
    }

    private fun handle(uuid: UUID, value: ByteArray) {
        if (uuid != HR_MEASUREMENT || value.size < 2) return
        val flags = value[0].toInt()
        val bpm = if (flags and 0x01 != 0 && value.size >= 3) {
            (value[1].toInt() and 0xFF) or ((value[2].toInt() and 0xFF) shl 8)
        } else {
            value[1].toInt() and 0xFF
        }
        if (bpm in 25..250) send(mapOf("type" to "hr", "bpm" to bpm))
    }
}
