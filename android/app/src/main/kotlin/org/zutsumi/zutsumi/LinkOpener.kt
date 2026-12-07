// SPDX-License-Identifier: GPL-3.0-or-later

package org.zutsumi.zutsumi

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Hands a web link to the phone's browser, such as a link to a video
 * on how an exercise is done, written in its description. Zutsumi itself
 * never goes online (it has no INTERNET permission): the browser opens
 * the page. Only `http` and `https` links are passed on.
 *
 * Methods:
 * - `open(url)`: true if an app took the link, false if none could.
 */
class LinkOpener(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        /** The channel name. It must match the Dart side. */
        const val CHANNEL_NAME = "org.zutsumi.zutsumi/links"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> result.success(open(call.arguments as? String))
            else -> result.notImplemented()
        }
    }

    private fun open(url: String?): Boolean {
        val uri = url?.let { Uri.parse(it) } ?: return false
        if (uri.scheme != "http" && uri.scheme != "https") {
            return false
        }
        return try {
            // Only an app that says it opens web links (a browser) may
            // take it, not any app that claims the address.
            val intent = Intent(Intent.ACTION_VIEW, uri)
                .addCategory(Intent.CATEGORY_BROWSABLE)
            activity.startActivity(intent)
            true
        } catch (error: ActivityNotFoundException) {
            false
        }
    }
}
