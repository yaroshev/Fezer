package com.example.fezer.auth

import android.content.Context
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.gotrue.Auth
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.storage.Storage

class SupabaseClientManager private constructor(context: Context) {
    val client: SupabaseClient

    init {
        // Mirror iOS production config for now
        val supabaseUrl = "https://bpnwodgubpmhhkpoygip.supabase.co"
        val supabaseKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDcyNjc4NDgsImV4cCI6MjA2Mjg0Mzg0OH0.5Qobz9DDYdZifml0saDu8aEMgXwTP8sAczotl1JrKpQ"

        client = createSupabaseClient(supabaseUrl, supabaseKey) {
            install(Auth)
            install(Postgrest)
            install(Storage)
        }
    }

    companion object {
        @Volatile
        private var INSTANCE: SupabaseClientManager? = null

        fun getInstance(context: Context): SupabaseClientManager {
            return INSTANCE ?: synchronized(this) {
                INSTANCE ?: SupabaseClientManager(context.applicationContext).also { INSTANCE = it }
            }
        }
    }
}

