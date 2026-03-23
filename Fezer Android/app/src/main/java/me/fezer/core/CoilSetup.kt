package me.fezer.core

import android.content.Context
import coil.ImageLoader
import me.fezer.AppSecrets
import me.fezer.auth.SecureSessionStore
import okhttp3.OkHttpClient
import java.util.concurrent.TimeUnit

/**
 * Creates a Coil ImageLoader that adds auth headers for Supabase storage URLs.
 * Required because Supabase storage buckets often use RLS policies that need Bearer token.
 */
fun createFezerImageLoader(context: Context): ImageLoader {
    val sessionStore = SecureSessionStore(context.applicationContext)
    val okHttpClient = OkHttpClient.Builder()
        .connectTimeout(30, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .addInterceptor { chain ->
            val request = chain.request()
            val url = request.url.toString()
            val session = sessionStore.load()
            val token = session?.accessToken
            val newRequest = if (
                token != null &&
                url.contains("supabase") &&
                url.contains("/storage/")
            ) {
                request.newBuilder()
                    .addHeader("Authorization", "Bearer $token")
                    .addHeader("apikey", AppSecrets.supabaseAnonKey)
                    .build()
            } else {
                request
            }
            chain.proceed(newRequest)
        }
        .build()

    return ImageLoader.Builder(context)
        .okHttpClient { okHttpClient }
        .crossfade(true)
        .build()
}
