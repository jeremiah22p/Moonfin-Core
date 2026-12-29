package org.moonfin.androidtv

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Hands a downloaded update to Android's own installer. That asks before it
 * installs, sends the viewer to allow this app the first time, and refuses an
 * APK that isn't signed with the key this one is.
 */
class AppUpdateInstaller(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL = "moonfin/app_update"
        private const val APK = "application/vnd.android.package-archive"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "install") {
            result.notImplemented()
            return
        }
        val uri = (call.arguments as? String)?.let { DownloadFileProvider.uriFor(activity, it) }
        if (uri == null) {
            result.error("bad_file", "The update isn't where the installer can read it", null)
            return
        }
        try {
            activity.startActivity(
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, APK)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
            )
            result.success(null)
        } catch (e: ActivityNotFoundException) {
            result.error("no_installer", e.message, null)
        }
    }
}
