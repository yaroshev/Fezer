package me.fezer.core

import android.content.Context
import me.fezer.auth.SecureSessionStore
import me.fezer.core.service.CompanyJoinRequestRepository
import me.fezer.core.service.CredentialsRepository
import me.fezer.core.service.SupplyRepository
import me.fezer.core.service.SwapRequestRepository
import me.fezer.core.service.ToolBundleRepository
import me.fezer.core.service.ToolRepository
import me.fezer.core.service.ToolSharingRepository

object DataModule {
    lateinit var toolRepository: ToolRepository
        private set
    lateinit var supplyRepository: SupplyRepository
        private set
    lateinit var toolBundleRepository: ToolBundleRepository
        private set
    lateinit var toolSharingRepository: ToolSharingRepository
        private set
    lateinit var swapRequestRepository: SwapRequestRepository
        private set
    lateinit var companyJoinRequestRepository: CompanyJoinRequestRepository
        private set
    lateinit var credentialsRepository: CredentialsRepository
        private set

    fun init(context: Context) {
        val sessionStore = SecureSessionStore(context.applicationContext)
        toolRepository = ToolRepository(sessionStore)
        supplyRepository = SupplyRepository(sessionStore)
        toolBundleRepository = ToolBundleRepository(sessionStore)
        toolSharingRepository = ToolSharingRepository(sessionStore)
        swapRequestRepository = SwapRequestRepository(sessionStore)
        companyJoinRequestRepository = CompanyJoinRequestRepository(sessionStore)
        credentialsRepository = CredentialsRepository(sessionStore)
    }
}
