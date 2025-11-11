package com.example.fezer.navigation

import androidx.lifecycle.ViewModel
import java.util.UUID

class NavigationCoordinatorViewModel : ViewModel() {

    var pendingInviteToken: String? = null
    var pendingTaskId: UUID? = null

    fun clearInviteToken() {
        pendingInviteToken = null
    }

    fun clearTaskId() {
        pendingTaskId = null
    }
}


