package edu.gulmohar.campus

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        reachBehindTheBars()
        turnWithTablets(resources.configuration)
    }

    /**
     * The app asks for the whole screen as well, but only once it runs. Then its
     * first frame would lie a little higher than the launch screen.
     */
    @Suppress("DEPRECATION")
    private fun reachBehindTheBars() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        window.isNavigationBarContrastEnforced = false
        window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
            View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
    }

    // A foldable phone is a tablet once it is opened.
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        turnWithTablets(newConfig)
    }

    /** The manifest keeps the app upright, which is right for a phone. */
    private fun turnWithTablets(screen: Configuration) {
        requestedOrientation =
            if (screen.smallestScreenWidthDp >= 600) ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            else ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
    }
}
