package com.apexobd.apex_obd_scanner

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.UUID
import java.util.concurrent.Executors

/**
 * Native Android Bluetooth Classic (SPP / RFCOMM) bridge for ELM327 adapters.
 * Avoids legacy third-party Flutter plugins that break AGP 8+ or iOS CocoaPods.
 */
class BluetoothClassicManager(
    private val context: Context,
    messenger: BinaryMessenger
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        private const val METHOD_CHANNEL = "com.apexobd.scanner/bt_classic"
        private const val EVENT_CHANNEL = "com.apexobd.scanner/bt_classic_stream"
        private val SPP_UUID: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    }

    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var eventSink: EventChannel.EventSink? = null
    private var socket: BluetoothSocket? = null
    private var inputStream: InputStream? = null
    private var outputStream: OutputStream? = null
    @Volatile
    private var isReading = false

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    private fun getAdapter(): BluetoothAdapter? {
        val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    @SuppressLint("MissingPermission")
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> {
                val adapter = getAdapter()
                result.success(adapter != null && adapter.isEnabled)
            }
            "getBondedDevices" -> {
                try {
                    val adapter = getAdapter()
                    if (adapter == null) {
                        result.success(emptyList<Map<String, String>>())
                        return
                    }
                    val devices = adapter.bondedDevices.map { device: BluetoothDevice ->
                        mapOf(
                            "name" to (device.name ?: "Unknown Bluetooth Device"),
                            "address" to device.address
                        )
                    }
                    result.success(devices)
                } catch (e: SecurityException) {
                    result.error("PERMISSION_DENIED", "Bluetooth connect permission required", e.message)
                } catch (e: Exception) {
                    result.error("BT_ERROR", e.message, null)
                }
            }
            "connect" -> {
                val address = call.argument<String>("address")
                if (address.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "Device address is required", null)
                    return
                }
                ioExecutor.execute {
                    connectInternal(address, result)
                }
            }
            "write" -> {
                val data = call.argument<String>("data") ?: ""
                ioExecutor.execute {
                    try {
                        val out = outputStream
                            ?: throw IOException("Bluetooth SPP socket is not connected")
                        out.write(data.toByteArray(Charsets.US_ASCII))
                        out.flush()
                        mainHandler.post { result.success(true) }
                    } catch (e: Exception) {
                        mainHandler.post { result.error("WRITE_FAILED", e.message, null) }
                    }
                }
            }
            "disconnect" -> {
                ioExecutor.execute {
                    disconnectInternal()
                    mainHandler.post { result.success(true) }
                }
            }
            else -> result.notImplemented()
        }
    }

    @SuppressLint("MissingPermission")
    private fun connectInternal(address: String, result: MethodChannel.Result) {
        disconnectInternal()
        try {
            val adapter = getAdapter()
                ?: throw IOException("Bluetooth adapter not available")
            if (!adapter.isEnabled) {
                throw IOException("Bluetooth is turned off")
            }
            adapter.cancelDiscovery()
            val device = adapter.getRemoteDevice(address)
            var btSocket: BluetoothSocket? = null
            try {
                btSocket = device.createRfcommSocketToServiceRecord(SPP_UUID)
                btSocket.connect()
            } catch (_: IOException) {
                try { btSocket?.close() } catch (_: Exception) {}
                try {
                    // Fallback 1: Insecure RFCOMM SPP (needed by many ELM327 v1.5/v2.1 adapters)
                    btSocket = device.createInsecureRfcommSocketToServiceRecord(SPP_UUID)
                    btSocket.connect()
                } catch (_: IOException) {
                    try { btSocket?.close() } catch (_: Exception) {}
                    // Fallback 2: Direct RFCOMM Channel 1 reflection (fixes Android 12+ ELM327 clone handshake)
                    val method = device.javaClass.getMethod("createRfcommSocket", Int::class.javaPrimitiveType)
                    btSocket = method.invoke(device, 1) as BluetoothSocket
                    btSocket.connect()
                }
            }

            socket = btSocket
            inputStream = btSocket?.inputStream
            outputStream = btSocket?.outputStream
            startReaderLoop()

            mainHandler.post { result.success(true) }
        } catch (e: SecurityException) {
            mainHandler.post {
                result.error("PERMISSION_DENIED", "Bluetooth permission missing", e.message)
            }
        } catch (e: Exception) {
            disconnectInternal()
            mainHandler.post {
                result.error("CONNECT_FAILED", e.message ?: "Failed to connect SPP socket", null)
            }
        }
    }

    private fun startReaderLoop() {
        isReading = true
        Thread {
            val buffer = ByteArray(1024)
            while (isReading) {
                try {
                    val stream = inputStream ?: break
                    val bytesRead = stream.read(buffer)
                    if (bytesRead > 0) {
                        val chunk = String(buffer, 0, bytesRead, Charsets.US_ASCII)
                        mainHandler.post {
                            eventSink?.success(chunk)
                        }
                    } else if (bytesRead == -1) {
                        break
                    }
                } catch (e: IOException) {
                    if (isReading) {
                        mainHandler.post {
                            eventSink?.error("DISCONNECTED", e.message, null)
                        }
                    }
                    break
                }
            }
            isReading = false
        }.start()
    }

    private fun disconnectInternal() {
        isReading = false
        try { inputStream?.close() } catch (_: Exception) {}
        try { outputStream?.close() } catch (_: Exception) {}
        try { socket?.close() } catch (_: Exception) {}
        inputStream = null
        outputStream = null
        socket = null
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    fun dispose() {
        disconnectInternal()
        ioExecutor.shutdownNow()
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
    }
}

