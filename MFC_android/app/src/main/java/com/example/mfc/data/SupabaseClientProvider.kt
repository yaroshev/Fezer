package com.example.mfc.data

import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.storage.Storage
import io.github.jan.supabase.serializer.KotlinXSerializer
import kotlinx.serialization.json.Json

object SupabaseClientProvider {

    private const val SUPABASE_URL = "https://bpnwodgubpmhhkpoygip.supabase.co"
    private const val SUPABASE_ANON_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJwbndvZGd1YnBtaGhrcG95Z2lwIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDcyNjc4NDgsImV4cCI6MjA2Mjg0Mzg0OH0.5Qobz9DDYdZifml0saDu8aEMgXwTP8sAczotl1JrKpQ"

    val client: SupabaseClient by lazy {
        createSupabaseClient(
            supabaseUrl = SUPABASE_URL,
            supabaseKey = SUPABASE_ANON_KEY,
            json = KotlinXSerializer(Json { ignoreUnknownKeys = true })
        ) {
            install(Auth)
            install(Postgrest)
            install(Storage)
        }
    }
} 