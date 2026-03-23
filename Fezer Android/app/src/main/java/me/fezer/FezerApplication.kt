package me.fezer

import android.app.Application
import android.util.Log
import coil.Coil
import me.fezer.auth.AuthManager
import me.fezer.core.DataModule
import me.fezer.core.createFezerImageLoader

class FezerApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            Log.e("Fezer", "Uncaught exception on ${thread.name}", throwable)
            Thread.getDefaultUncaughtExceptionHandler()?.uncaughtException(thread, throwable)
        }
        AuthManager.init(this)
        DataModule.init(this)
        Coil.setImageLoader(createFezerImageLoader(this))
    }
}

