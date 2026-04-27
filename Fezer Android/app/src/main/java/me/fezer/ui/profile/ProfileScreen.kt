package me.fezer.ui.profile

import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Business
import androidx.compose.material.icons.filled.CalendarToday
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.Phone
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Tag
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.AddCircle
import androidx.compose.material.icons.filled.PictureAsPdf
import androidx.compose.material.icons.filled.Work
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.material3.pulltorefresh.PullToRefreshBox
import androidx.compose.material3.pulltorefresh.rememberPullToRefreshState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import me.fezer.auth.AuthManager
import me.fezer.auth.User
import me.fezer.core.DataModule
import me.fezer.core.model.Credential
import me.fezer.ui.profile.loadCredentialThumbnail
import me.fezer.ui.profile.openCredentialInExternalApp

@Composable
fun ProfileScreen(
    user: User?,
    currentUserId: String?,
    onSettingsClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    var isRefreshing by remember { mutableStateOf(false) }
    val pullRefreshState = rememberPullToRefreshState()
    val scope = rememberCoroutineScope()

    val refresh: () -> Unit = {
        scope.launch {
            isRefreshing = true
            AuthManager.restoreSession()
            delay(1500) // Allow time for session restore + user fetch
            isRefreshing = false
        }
    }

    Scaffold(
        modifier = modifier,
        containerColor = ProfileDesign.pageBackground(),
        topBar = {
            TopAppBar(
                title = {
                    Text(
                        text = "Profile",
                        style = MaterialTheme.typography.headlineLarge,
                        fontWeight = FontWeight.SemiBold,
                    )
                },
                actions = {
                    if (user != null) {
                        IconButton(onClick = onSettingsClick) {
                            Icon(
                                imageVector = Icons.Default.Settings,
                                contentDescription = "Settings",
                            )
                        }
                    }
                },
                colors = TopAppBarDefaults.topAppBarColors(
                    containerColor = ProfileDesign.pageBackground(),
                    titleContentColor = MaterialTheme.colorScheme.onBackground,
                    actionIconContentColor = MaterialTheme.colorScheme.onSurface,
                ),
                scrollBehavior = null,
            )
        },
    ) { paddingValues ->
        PullToRefreshBox(
            isRefreshing = isRefreshing,
            onRefresh = refresh,
            state = pullRefreshState,
            modifier = Modifier
                .fillMaxSize()
                .padding(paddingValues),
        ) {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .navigationBarsPadding()
                    .padding(bottom = 32.dp),
            ) {
                if (user != null) {
                    ProfileHeaderSection(user = user)
                    ProfileSection(title = "Personal Information") {
                        ProfileRow(icon = Icons.Default.Person, title = "First Name", value = user.firstName)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.Person, title = "Last Name", value = user.lastName)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.CalendarToday, title = "Date of Birth", value = user.dateOfBirth)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.Description, title = "Bio", value = user.bio, multiline = true)
                    }
                    ProfileSection(title = "Contact Information") {
                        ProfileRow(icon = Icons.Default.Phone, title = "Phone", value = user.phoneNumber)
                    }
                    ProfileSection(title = "Professional Information") {
                        ProfileRow(icon = Icons.Default.Business, title = "Company", value = user.companyName)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.Tag, title = "Department", value = user.department)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.Work, title = "Position", value = user.position)
                        HorizontalDivider(modifier = Modifier.padding(start = 54.dp))
                        ProfileRow(icon = Icons.Default.CalendarToday, title = "Start Date", value = user.startDate)
                    }
                    CredentialsSection(
                        userId = user.id,
                        isOwnProfile = currentUserId == user.id,
                        refreshTrigger = isRefreshing,
                    )
                } else {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .padding(32.dp),
                        contentAlignment = Alignment.Center,
                    ) {
                        CircularProgressIndicator()
                    }
                }

                Spacer(modifier = Modifier.height(24.dp))

                OutlinedButton(
                    onClick = { AuthManager.signOut() },
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(horizontal = 20.dp),
                ) {
                    Text("Sign out")
                }
            }
        }
    }
}

@Composable
private fun ProfileHeaderSection(user: User) {
    val roleColor = when (user.role) {
        me.fezer.auth.UserRole.DEVELOPER -> MaterialTheme.colorScheme.tertiary
        me.fezer.auth.UserRole.USER -> MaterialTheme.colorScheme.primary
    }

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(top = 12.dp),
        shape = ProfileDesign.cornerShape,
        colors = CardDefaults.cardColors(containerColor = ProfileDesign.cardBackground()),
        border = androidx.compose.foundation.BorderStroke(
            width = 1.dp,
            color = ProfileDesign.cardBorderColor(),
        ),
        elevation = CardDefaults.cardElevation(defaultElevation = if (androidx.compose.foundation.isSystemInDarkTheme()) 0.dp else 2.dp),
    ) {
        Row(
            modifier = Modifier.padding(20.dp),
            verticalAlignment = Alignment.Top,
            horizontalArrangement = Arrangement.spacedBy(20.dp),
        ) {
            ProfileAvatar(url = user.fullAvatarUrl)
            Column(modifier = Modifier.weight(1f)) {
                Text(
                    text = user.displayName,
                    style = MaterialTheme.typography.titleMedium,
                    fontWeight = FontWeight.SemiBold,
                    color = MaterialTheme.colorScheme.onSurface,
                )
                Spacer(modifier = Modifier.height(6.dp))
                Text(
                    text = user.role.displayName(),
                    style = MaterialTheme.typography.labelMedium,
                    fontWeight = FontWeight.Medium,
                    color = roleColor,
                    modifier = Modifier
                        .clip(RoundedCornerShape(12.dp))
                        .background(roleColor.copy(alpha = 0.15f))
                        .padding(horizontal = 8.dp, vertical = 3.dp),
                )
                user.companyName?.takeIf { it.isNotBlank() }?.let { company ->
                    Spacer(modifier = Modifier.height(6.dp))
                    Text(
                        text = company,
                        style = MaterialTheme.typography.bodyMedium,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                Spacer(modifier = Modifier.height(2.dp))
                Text(
                    text = user.email,
                    style = MaterialTheme.typography.labelSmall,
                    color = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.8f),
                )
            }
        }
    }
}

@Composable
private fun ProfileAvatar(url: String?) {
    val size = 72.dp
    val corner = 20.dp
    Box(
        modifier = Modifier
            .size(size)
            .clip(RoundedCornerShape(corner))
            .border(
                width = 1.dp,
                color = MaterialTheme.colorScheme.onSurface.copy(alpha = 0.08f),
                shape = RoundedCornerShape(corner),
            )
            .background(MaterialTheme.colorScheme.surfaceVariant),
    ) {
        if (url != null) {
            coil.compose.AsyncImage(
                model = url,
                contentDescription = "Avatar",
                modifier = Modifier
                    .fillMaxSize()
                    .clip(RoundedCornerShape(corner)),
                contentScale = ContentScale.Crop,
            )
        }
    }
}

@Composable
private fun ProfileSection(
    title: String,
    content: @Composable () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(top = 24.dp),
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.labelLarge,
            fontWeight = FontWeight.SemiBold,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = 4.dp, vertical = 0.dp),
        )
        Spacer(modifier = Modifier.height(8.dp))
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = ProfileDesign.cornerShape,
            colors = CardDefaults.cardColors(containerColor = ProfileDesign.cardBackground()),
            border = androidx.compose.foundation.BorderStroke(
                width = 1.dp,
                color = ProfileDesign.cardBorderColor(),
            ),
            elevation = CardDefaults.cardElevation(defaultElevation = if (androidx.compose.foundation.isSystemInDarkTheme()) 0.dp else 2.dp),
        ) {
            content()
        }
    }
}

@Composable
private fun CredentialsSection(
    userId: String,
    isOwnProfile: Boolean,
    refreshTrigger: Boolean,
) {
    var credentials by remember { mutableStateOf<List<Credential>>(emptyList()) }
    var isLoading by remember { mutableStateOf(true) }

    LaunchedEffect(userId, refreshTrigger) {
        if (!refreshTrigger) {
            isLoading = true
            credentials = DataModule.credentialsRepository.fetchUserCredentials(userId).getOrElse { emptyList() }
            isLoading = false
        }
    }

    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 20.dp)
            .padding(top = 24.dp),
    ) {
        // Header: matches iOS — subheadline semibold secondary, plus.circle.fill for add
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.SpaceBetween,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = "Credentials",
                style = MaterialTheme.typography.bodyMedium,
                fontWeight = FontWeight.SemiBold,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                modifier = Modifier.padding(horizontal = 4.dp),
            )
            if (isOwnProfile) {
                IconButton(
                    onClick = { /* TODO: Add credential */ },
                    modifier = Modifier.size(32.dp),
                ) {
                    Icon(
                        imageVector = Icons.Default.AddCircle,
                        contentDescription = "Add document",
                        tint = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.size(24.dp),
                    )
                }
            }
        }
        Spacer(modifier = Modifier.height(12.dp))

        // Content: card container matching other profile sections
        Card(
            modifier = Modifier.fillMaxWidth(),
            shape = ProfileDesign.cornerShape,
            colors = CardDefaults.cardColors(containerColor = ProfileDesign.cardBackground()),
            border = androidx.compose.foundation.BorderStroke(
                width = 1.dp,
                color = ProfileDesign.cardBorderColor(),
            ),
            elevation = CardDefaults.cardElevation(defaultElevation = if (androidx.compose.foundation.isSystemInDarkTheme()) 0.dp else 2.dp),
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .height(140.dp),
            ) {
                when {
                    isLoading -> {
                        Box(
                            modifier = Modifier.fillMaxSize(),
                            contentAlignment = Alignment.Center,
                        ) {
                            CircularProgressIndicator(modifier = Modifier.size(24.dp))
                        }
                    }
                    credentials.none() -> {
                        Column(
                            modifier = Modifier
                                .fillMaxSize()
                                .padding(16.dp),
                            horizontalAlignment = Alignment.CenterHorizontally,
                            verticalArrangement = Arrangement.Center,
                        ) {
                            Icon(
                                imageVector = Icons.Default.Description,
                                contentDescription = null,
                                modifier = Modifier.size(28.dp),
                                tint = MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f),
                            )
                            Spacer(modifier = Modifier.height(8.dp))
                            Text(
                                text = if (isOwnProfile) "Add your first document" else "No documents available",
                                style = MaterialTheme.typography.bodyMedium,
                                color = MaterialTheme.colorScheme.onSurfaceVariant,
                            )
                            if (isOwnProfile) {
                                Spacer(modifier = Modifier.height(4.dp))
                                Text(
                                    text = "Add Document",
                                    style = MaterialTheme.typography.bodyMedium,
                                    color = MaterialTheme.colorScheme.primary,
                                    modifier = Modifier.clickable { /* TODO */ },
                                )
                            }
                        }
                    }
                    else -> {
                        val context = LocalContext.current
                        val scope = rememberCoroutineScope()
                        Row(
                            modifier = Modifier
                                .fillMaxSize()
                                .horizontalScroll(rememberScrollState())
                                .padding(horizontal = 16.dp, vertical = 12.dp),
                            horizontalArrangement = Arrangement.spacedBy(16.dp),
                            verticalAlignment = Alignment.Top,
                        ) {
                            credentials.forEach { credential ->
                                DocumentCard(
                                    credential = credential,
                                    isReadOnly = !isOwnProfile,
                                    onTap = {
                                        scope.launch {
                                            openCredentialInExternalApp(credential, context)
                                        }
                                    },
                                )
                            }
                            if (isOwnProfile) {
                                AddDocumentCard(onClick = { /* TODO */ })
                            }
                        }
                    }
                }
            }
        }
    }
}

/**
 * Document card — matches iOS DocumentCardView.
 * 140dp width, 90dp preview area, loads thumbnail for images/PDFs, status indicator when expiry exists.
 */
@Composable
private fun DocumentCard(
    credential: Credential,
    isReadOnly: Boolean,
    onTap: () -> Unit,
) {
    val previewBackground = MaterialTheme.colorScheme.surfaceVariant
    val statusColor = androidx.compose.ui.graphics.Color(credential.statusColor.toInt())
    var thumbnail by remember { mutableStateOf<android.graphics.Bitmap?>(null) }
    var isLoadingThumbnail by remember { mutableStateOf(credential.isImageFile || credential.isPdfFile) }

    LaunchedEffect(credential.id) {
        if (credential.isImageFile || credential.isPdfFile) {
            isLoadingThumbnail = true
            thumbnail = loadCredentialThumbnail(credential)
            isLoadingThumbnail = false
        }
    }

    Column(
        modifier = Modifier
            .width(140.dp)
            .clickable(onClick = onTap),
    ) {
        // Preview area: 90dp height, 10dp radius, gray background (iOS systemGray6)
        Box(
            modifier = Modifier
                .width(140.dp)
                .height(90.dp)
                .clip(RoundedCornerShape(10.dp))
                .background(previewBackground),
        ) {
            when {
                isLoadingThumbnail -> {
                    Box(
                        modifier = Modifier.fillMaxSize(),
                        contentAlignment = Alignment.Center,
                    ) {
                        CircularProgressIndicator(modifier = Modifier.size(20.dp))
                    }
                }
                thumbnail != null -> {
                    Image(
                        bitmap = thumbnail!!.asImageBitmap(),
                        contentDescription = credential.title,
                        modifier = Modifier
                            .fillMaxSize()
                            .clip(RoundedCornerShape(10.dp)),
                        contentScale = ContentScale.Crop,
                    )
                }
                else -> {
                    Icon(
                        imageVector = if (credential.isPdfFile) Icons.Default.PictureAsPdf else Icons.Default.Description,
                        contentDescription = null,
                        modifier = Modifier
                            .size(24.dp)
                            .align(Alignment.Center),
                        tint = MaterialTheme.colorScheme.primary,
                    )
                }
            }
            // Status indicator when expiry exists (iOS: 8pt circle, top-right)
            if (credential.expiryDate != null) {
                Box(
                    modifier = Modifier
                        .align(Alignment.TopEnd)
                        .padding(4.dp)
                        .size(8.dp)
                        .clip(CircleShape)
                        .background(statusColor),
                )
            }
        }
        Spacer(modifier = Modifier.height(8.dp))
        Text(
            text = credential.title,
            style = MaterialTheme.typography.bodyMedium,
            fontWeight = FontWeight.Medium,
            color = MaterialTheme.colorScheme.onSurface,
            maxLines = 1,
        )
        credential.issuingOrganization?.takeIf { it.isNotBlank() }?.let { org ->
            Text(
                text = org,
                style = MaterialTheme.typography.labelSmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
                maxLines = 1,
            )
        }
    }
}

/**
 * Add document card — matches iOS AddDocumentButton.
 * 140dp width, gray preview box with plus icon, "Add" label.
 */
@Composable
private fun AddDocumentCard(onClick: () -> Unit) {
    Column(
        modifier = Modifier
            .width(140.dp)
            .clickable(onClick = onClick),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            modifier = Modifier
                .width(140.dp)
                .height(90.dp)
                .clip(RoundedCornerShape(8.dp))
                .background(MaterialTheme.colorScheme.surfaceVariant),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = Icons.Default.Add,
                contentDescription = "Add",
                modifier = Modifier.size(24.dp),
                tint = MaterialTheme.colorScheme.primary,
            )
        }
        Spacer(modifier = Modifier.height(8.dp))
        Text(
            text = "Add",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.primary,
        )
    }
}

@Composable
private fun ProfileRow(
    icon: ImageVector,
    title: String,
    value: String?,
    multiline: Boolean = false,
) {
    val displayValue = value?.trim()?.takeIf { it.isNotBlank() } ?: "—"
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = 18.dp, vertical = 14.dp),
        verticalAlignment = if (multiline) Alignment.Top else Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            modifier = Modifier.size(22.dp),
            tint = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        Text(
            text = title,
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.width(100.dp),
        )
        Text(
            text = displayValue,
            style = MaterialTheme.typography.bodyMedium,
            color = if (displayValue == "—") MaterialTheme.colorScheme.onSurfaceVariant.copy(alpha = 0.6f) else MaterialTheme.colorScheme.onSurface,
            modifier = Modifier.weight(1f),
        )
    }
}
