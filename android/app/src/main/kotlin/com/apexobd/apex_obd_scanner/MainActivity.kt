package com.apexobd.apex_obd_scanner

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var btClassicManager: BluetoothClassicManager? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        btClassicManager = BluetoothClassicManager(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onDestroy() {
        btClassicManager?.dispose()
        super.onDestroy()
    }
}

