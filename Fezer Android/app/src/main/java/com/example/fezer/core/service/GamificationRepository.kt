package com.example.fezer.core.service

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.UUID

/**
 * Temporary placeholder repository for gamification scores.
 * Once Supabase gamification endpoints are available, this repository will be updated to pull real scores.
 */
class GamificationRepository(context: Context) {

    private val preferences = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    suspend fun getScore(userId: UUID?): Int = withContext(Dispatchers.IO) {
        if (userId == null) return@withContext 0
        preferences.getInt(scoreKey(userId), DEFAULT_SCORE)
    }

    suspend fun setScore(userId: UUID, score: Int) = withContext(Dispatchers.IO) {
        preferences.edit().putInt(scoreKey(userId), score).apply()
    }

    suspend fun incrementScore(userId: UUID, delta: Int): Int = withContext(Dispatchers.IO) {
        val current = preferences.getInt(scoreKey(userId), DEFAULT_SCORE)
        val updated = (current + delta).coerceAtLeast(0)
        preferences.edit().putInt(scoreKey(userId), updated).apply()
        updated
    }

    private fun scoreKey(userId: UUID): String = "$KEY_PREFIX${userId}"

    private companion object {
        private const val PREFS_NAME = "fezer.gamification"
        private const val KEY_PREFIX = "points."
        private const val DEFAULT_SCORE = 0
    }
}

