package me.fezer

/**
 * Mirrors iOS `AppSecrets.swift` but uses BuildConfig fields populated from `local.properties`
 * or environment variables at build time.
 */
object AppSecrets {
    val supabaseUrl: String = BuildConfig.SUPABASE_URL.trim()
    val supabaseAnonKey: String = BuildConfig.SUPABASE_ANON_KEY.trim()
}

