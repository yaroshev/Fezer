package me.fezer.ui.scanner

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import me.fezer.auth.User

class ScannerViewModelFactory(
    private val user: User,
) : ViewModelProvider.Factory {
    @Suppress("UNCHECKED_CAST")
    override fun <T : ViewModel> create(modelClass: Class<T>): T {
        if (modelClass.isAssignableFrom(ScannerViewModel::class.java)) {
            return ScannerViewModel(user) as T
        }
        throw IllegalArgumentException("Unknown ViewModel class")
    }
}
