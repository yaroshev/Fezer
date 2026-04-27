package me.fezer.core.util

import me.fezer.AppSecrets

/**
 * Resolves tool/supply image URL to a full Supabase storage URL.
 * Handles both full URLs (passed through) and relative paths (prepended with photos bucket base).
 *
 * Uses object/authenticated path (not public) because the photos bucket is typically private.
 * Coil's ImageLoader adds Bearer token via CoilSetup; public path returns 403 for private buckets.
 * User avatars use public/avatars bucket which is public, so they work without this.
 */
fun resolveToolImageUrl(url: String?): String? =
    url?.trim()?.takeIf { it.isNotEmpty() }?.let { u ->
        if (u.startsWith("http")) {
            // Full URL: use authenticated path so Coil's auth header works for private buckets
            u.replace("/object/public/", "/object/authenticated/")
        } else {
            "${AppSecrets.supabaseUrl.trimEnd('/')}/storage/v1/object/authenticated/photos/$u"
        }
    }
