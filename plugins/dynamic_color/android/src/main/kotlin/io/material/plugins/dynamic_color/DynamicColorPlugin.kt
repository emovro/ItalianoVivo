package io.material.plugins.dynamic_color

import android.os.Build
import com.google.android.material.color.DynamicColors
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * The wallpaper's colors, where the phone has them: the tones 40 and 80 of its
 * primary palette, which seed the app's light and dark themes.
 */
class DynamicColorPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
  private lateinit var channel: MethodChannel
  private lateinit var binding: FlutterPlugin.FlutterPluginBinding

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    this.binding = binding
    channel = MethodChannel(binding.binaryMessenger, "io.material.plugins/dynamic_color")
    channel.setMethodCallHandler(this)
  }

  override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
    if (call.method != "getSystemSeeds") {
      result.notImplemented()
      return
    }
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || !DynamicColors.isDynamicColorAvailable()) {
      result.success(null)
      return
    }
    val resources = binding.applicationContext.resources
    result.success(
      intArrayOf(
        resources.getColor(android.R.color.system_accent1_600, null),
        resources.getColor(android.R.color.system_accent1_200, null),
      ),
    )
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
  }
}
