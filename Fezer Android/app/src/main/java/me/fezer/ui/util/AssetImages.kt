package me.fezer.ui.util

import android.graphics.BitmapFactory
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.getValue
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * Loads a bitmap from Android APK assets. We use this because the project keeps shared PNGs in the
 * sibling `Fezer Assets/` folder and includes them via Gradle `sourceSets.main.assets.srcDirs(...)`.
 */
@Composable
fun rememberAssetImageBitmap(assetFileName: String): ImageBitmap? {
    val context = LocalContext.current
    var image by remember(assetFileName) { mutableStateOf<ImageBitmap?>(null) }

    LaunchedEffect(assetFileName) {
        image = withContext(Dispatchers.IO) {
            runCatching {
                context.assets.open(assetFileName).use { stream ->
                    BitmapFactory.decodeStream(stream)?.asImageBitmap()
                }
            }.getOrNull()
        }
    }

    return image
}

