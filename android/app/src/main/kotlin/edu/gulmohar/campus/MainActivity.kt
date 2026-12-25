package edu.gulmohar.campus

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        turnWithTablets(resources.configuration)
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
