@file:Suppress("UNUSED_PARAMETER")
package android.app
import android.content.Intent
import android.content.ContentResolver
import android.content.res.AssetManager
import android.net.Uri
import java.io.File
class Activity(val cacheDir: File, val assets: AssetManager) {
    companion object { const val RESULT_OK = -1 }
    val contentResolver = ContentResolver()
    val packageName = "test.mobile.maia"
    val launched = mutableListOf<Intent>()
    var failPhotoPicker = false
    fun runOnUiThread(action: Runnable) = action.run()
    fun startActivityForResult(intent: Intent, request: Int) {
        launched.add(intent)
        if (failPhotoPicker && intent.action == "photo-picker") throw IllegalStateException("unavailable")
    }
    fun revokeUriPermission(uri: Uri, flags: Int) {}
}
