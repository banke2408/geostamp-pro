package app.geostamp.geostamp_pro

import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "geostamp/privacy").setMethodCallHandler { call, result ->
            if (call.method == "protect") {
                val secure = WindowManager.LayoutParams.FLAG_SECURE
                if (call.arguments == true) window.addFlags(secure) else window.clearFlags(secure)
                result.success(null)
            } else result.notImplemented()
        }
    }
}
