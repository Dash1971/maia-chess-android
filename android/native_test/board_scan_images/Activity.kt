package android.app
import android.content.res.AssetManager
import java.io.File
class Activity(val cacheDir: File, val assets: AssetManager) {
    fun runOnUiThread(action: Runnable) = action.run()
}
