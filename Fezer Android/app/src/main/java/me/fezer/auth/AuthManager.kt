package me.fezer.auth

import android.content.Context
import android.net.Uri
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asSharedFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import me.fezer.AppSecrets

/**
 * Android equivalent of iOS `AuthManager.swift`.
 *
 * Responsibilities:
 * - Own auth state for the UI (loading/errors/authenticated user)
 * - Restore/refresh sessions on launch
 * - Drive Supabase login/signup/OAuth flows via [SupabaseService]
 */
object AuthManager {
    private lateinit var sessionStore: SecureSessionStore
    private lateinit var supabase: SupabaseService

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var refreshJob: Job? = null

    private val _state = MutableStateFlow(AuthState())
    val state = _state.asStateFlow()

    private val _oauthRequests = MutableSharedFlow<Uri>(extraBufferCapacity = 1)
    val oauthRequests = _oauthRequests.asSharedFlow()

    fun init(context: Context) {
        sessionStore = SecureSessionStore(context.applicationContext)
        supabase = SupabaseService(
            supabaseUrl = AppSecrets.supabaseUrl,
            anonKey = AppSecrets.supabaseAnonKey,
            sessionStore = sessionStore,
        )
    }

    fun restoreSession() {
        scope.launch {
            _state.value = _state.value.copy(isRestoringSession = true, errorMessage = null)
            try {
                val session = supabase.getValidSessionOrNull()
                if (session == null) {
                    clearAuthState(isRestoringSession = false)
                    return@launch
                }

                val access = session.accessToken
                val userId = session.userId.takeIf { it.isNotBlank() }
                    ?: supabase.fetchAuthUserId(access).also { resolved ->
                        // Backfill missing user id (possible after implicit OAuth callback).
                        sessionStore.save(session.copy(userId = resolved))
                    }

                val user = runCatching { supabase.fetchUserById(userId, access) }.getOrElse {
                    supabase.ensureUserRowExists(access)
                    supabase.fetchUserById(userId, access)
                }

                _state.value = AuthState(
                    currentUser = user,
                    isAuthenticated = true,
                    isLoading = false,
                    errorMessage = null,
                    isRestoringSession = false,
                    isOAuthPending = false,
                )
                scheduleProactiveRefresh()
            } catch (e: Exception) {
                clearAuthState(isRestoringSession = false)
            }
        }
    }

    fun signIn(email: String, password: String) {
        scope.launch {
            _state.value = _state.value.copy(isLoading = true, errorMessage = null)
            try {
                val user = withContext(Dispatchers.IO) { supabase.signIn(email, password) }
                _state.value = _state.value.copy(
                    currentUser = user,
                    isAuthenticated = true,
                    isLoading = false,
                    errorMessage = null,
                    isOAuthPending = false,
                )
                scheduleProactiveRefresh()
            } catch (e: AuthError) {
                _state.value = _state.value.copy(
                    currentUser = null,
                    isAuthenticated = false,
                    isLoading = false,
                    errorMessage = e.message,
                    isOAuthPending = false,
                )
            } catch (e: Exception) {
                _state.value = _state.value.copy(
                    currentUser = null,
                    isAuthenticated = false,
                    isLoading = false,
                    errorMessage = AuthError.InvalidCredentials.message,
                    isOAuthPending = false,
                )
            }
        }
    }

    fun signOut() {
        scope.launch {
            _state.value = _state.value.copy(isLoading = true, errorMessage = null)
            runCatching { withContext(Dispatchers.IO) { supabase.signOut() } }
            refreshJob?.cancel()
            clearAuthState(isRestoringSession = false)
        }
    }

    fun signUp(
        email: String,
        password: String,
        firstName: String?,
        lastName: String?,
        phoneNumber: String?,
    ) {
        scope.launch {
            _state.value = _state.value.copy(isLoading = true, errorMessage = null)
            try {
                withContext(Dispatchers.IO) { supabase.signUp(email, password) }

                // iOS parity: if we got an immediate session, try updating basic profile.
                val session = supabase.getValidSessionOrNull()
                if (session != null) {
                    val userId = session.userId.takeIf { it.isNotBlank() }
                        ?: supabase.fetchAuthUserId(session.accessToken).also { resolved ->
                            sessionStore.save(session.copy(userId = resolved))
                        }

                    runCatching { supabase.ensureUserRowExists(session.accessToken) }
                    runCatching {
                        supabase.updateBasicProfile(
                            accessToken = session.accessToken,
                            userId = userId,
                            firstName = firstName?.trim()?.takeIf { it.isNotBlank() },
                            lastName = lastName?.trim()?.takeIf { it.isNotBlank() },
                            phoneNumber = phoneNumber?.trim()?.takeIf { it.isNotBlank() },
                        )
                    }
                }

                // Always re-run restore to handle email confirmation vs immediate session differences.
                _state.value = _state.value.copy(isLoading = false)
                restoreSession()
            } catch (e: AuthError) {
                _state.value = _state.value.copy(isLoading = false, errorMessage = e.message)
            } catch (e: Exception) {
                _state.value = _state.value.copy(isLoading = false, errorMessage = AuthError.InvalidCredentials.message)
            }
        }
    }

    fun signInWithGoogle() = startOAuth(provider = "google")

    fun signInWithApple() = startOAuth(provider = "apple")

    private fun startOAuth(provider: String) {
        scope.launch {
            _state.value = _state.value.copy(isLoading = true, isOAuthPending = true, errorMessage = null)
            val codeVerifier = Pkce.generateCodeVerifier()
            val codeChallenge = Pkce.codeChallengeS256(codeVerifier)
            // Persist synchronously on IO before opening browser; app may be killed when Custom Tabs opens.
            withContext(Dispatchers.IO) {
                sessionStore.savePendingOAuth(
                    provider = provider,
                    state = "", // Supabase manages state internally; we don't pass or validate it
                    codeVerifier = codeVerifier,
                    createdAtEpochSeconds = System.currentTimeMillis() / 1000L,
                )
            }
            Log.d(TAG, "startOAuth: saved pending OAuth, opening browser")
            val uri = runCatching {
                supabase.buildOAuthAuthorizeUri(
                    provider = provider,
                    redirectUri = "me.fezer://auth-callback",
                    codeChallenge = codeChallenge,
                )
            }.getOrNull()
            if (uri == null) {
                _state.value = _state.value.copy(isLoading = false, isOAuthPending = false, errorMessage = AuthError.Network().message)
                sessionStore.clearPendingOAuth()
                return@launch
            }
            _oauthRequests.tryEmit(uri)
            // Supabase auth codes are valid 5 minutes. Don't clear pending before then, or
            // returning users get "session is invalid" when loadPendingOAuth() returns null.
            scope.launch {
                delay(300_000) // 5 minutes
                if (_state.value.isOAuthPending && !_state.value.isAuthenticated) {
                    _state.value = _state.value.copy(isLoading = false, isOAuthPending = false, errorMessage = AuthError.Network().message)
                    sessionStore.clearPendingOAuth()
                }
            }
        }
    }

    /**
     * Called from [me.fezer.MainActivity] when a deep link is received.
     */
    fun handleOAuthRedirect(uri: Uri) {
        scope.launch {
            Log.d(TAG, "handleOAuthRedirect: uri=$uri host=${uri.host} query=${uri.query}")
            _state.value = _state.value.copy(isLoading = true, errorMessage = null)
            try {
                // Preferred: PKCE flow returns a code in query params.
                val code = uri.getQueryParameter("code")
                val returnedState = uri.getQueryParameter("state")
                val errorParam = uri.getQueryParameter("error")
                Log.d(TAG, "handleOAuthRedirect: code=${code?.take(8)}... state=${returnedState?.take(8)}... error=$errorParam")

                if (!errorParam.isNullOrBlank()) {
                    val desc = uri.getQueryParameter("error_description") ?: errorParam
                    Log.e(TAG, "handleOAuthRedirect: OAuth error from provider: $desc")
                    throw AuthError.Network(desc)
                }

                if (!code.isNullOrBlank()) {
                    val pending = sessionStore.loadPendingOAuth()
                    Log.d(TAG, "handleOAuthRedirect: loadPendingOAuth=${if (pending != null) "OK" else "NULL"}")
                    if (pending == null) throw AuthError.InvalidSession
                    // State is managed by Supabase; we don't validate it (passing our own caused "invalid state" errors)
                    withContext(Dispatchers.IO) {
                        supabase.exchangeCodeForSession(authCode = code, codeVerifier = pending.codeVerifier)
                    }
                    sessionStore.clearPendingOAuth()
                } else {
                    // Fallback: implicit tokens in fragment (legacy).
                    Log.d(TAG, "handleOAuthRedirect: no code in query, trying implicit fragment")
                    supabase.persistSessionFromOAuthCallback(uri) ?: throw AuthError.InvalidSession
                }

                // Complete login by fetching user + ensuring row existence.
                val session = supabase.getValidSessionOrNull()
                Log.d(TAG, "handleOAuthRedirect: getValidSessionOrNull=${if (session != null) "OK" else "NULL"}")
                if (session == null) throw AuthError.InvalidSession

                val userId = session.userId.takeIf { it.isNotBlank() }
                    ?: supabase.fetchAuthUserId(session.accessToken).also { resolved ->
                        sessionStore.save(session.copy(userId = resolved))
                    }

                runCatching { supabase.ensureUserRowExists(session.accessToken) }

                // Sync Google/OAuth metadata (name, avatar) into api.users
                runCatching {
                    val authUser = supabase.fetchAuthUserWithMetadata(session.accessToken)
                    supabase.updateProfileFromOAuthMetadata(
                        accessToken = session.accessToken,
                        userId = userId,
                        authUser = authUser,
                    )
                }

                val user = supabase.fetchUserById(userId, session.accessToken)
                _state.value = _state.value.copy(
                    currentUser = user,
                    isAuthenticated = true,
                    isLoading = false,
                    errorMessage = null,
                    isRestoringSession = false,
                    isOAuthPending = false,
                )
                scheduleProactiveRefresh()
            } catch (e: AuthError) {
                Log.e(TAG, "handleOAuthRedirect: AuthError ${e::class.simpleName}: ${e.message}")
                _state.value = _state.value.copy(isLoading = false, isOAuthPending = false, errorMessage = e.message)
                clearStoredSession()
            } catch (e: Exception) {
                Log.e(TAG, "handleOAuthRedirect: Exception", e)
                _state.value = _state.value.copy(isLoading = false, isOAuthPending = false, errorMessage = AuthError.Network().message)
                clearStoredSession()
            }
        }
    }

    private const val TAG = "FezerAuth"

    fun sendPasswordReset(
        email: String,
        onSuccess: () -> Unit,
        onError: (String) -> Unit,
    ) {
        scope.launch {
            try {
                withContext(Dispatchers.IO) { supabase.sendPasswordReset(email) }
                onSuccess()
            } catch (e: Exception) {
                onError(e.message ?: AuthError.Network().message ?: "Unknown error")
            }
        }
    }

    private fun clearStoredSession() {
        runCatching { sessionStore.clear() }
        runCatching { sessionStore.clearPendingOAuth() }
    }

    /**
     * Keeps the user logged in "every time":
     * - refresh before expiry while app is running
     * - on next launch, [restoreSession] will refresh if already expired
     */
    private fun scheduleProactiveRefresh() {
        refreshJob?.cancel()
        refreshJob = scope.launch {
            val stored = withContext(Dispatchers.IO) { supabase.getCurrentStoredSession() } ?: return@launch
            val now = System.currentTimeMillis() / 1000L
            val secondsUntilRefresh = (stored.expiresAtEpochSeconds - now - 60).coerceAtLeast(5)
            delay(secondsUntilRefresh * 1000)

            // Trigger a refresh + user reload (also fixes server-side revocations).
            restoreSession()
        }
    }

    private fun clearAuthState(isRestoringSession: Boolean) {
        _state.value = AuthState(
            currentUser = null,
            isAuthenticated = false,
            isLoading = false,
            errorMessage = null,
            isRestoringSession = isRestoringSession,
            isOAuthPending = false,
        )
    }
}

