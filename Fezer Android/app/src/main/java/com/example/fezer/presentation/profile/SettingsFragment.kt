package com.example.fezer.presentation.profile

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.biometric.BiometricManager
import androidx.fragment.app.Fragment
import androidx.fragment.app.activityViewModels
import com.example.fezer.BuildConfig
import com.example.fezer.R
import com.example.fezer.auth.LoginViewModel
import com.example.fezer.core.service.SettingsRepository
import com.example.fezer.databinding.FragmentSettingsBinding
import com.google.android.material.snackbar.Snackbar

class SettingsFragment : Fragment() {

    private var _binding: FragmentSettingsBinding? = null
    private val binding: FragmentSettingsBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val loginViewModel: LoginViewModel by activityViewModels()
    private val settingsRepository by lazy { SettingsRepository(requireContext().applicationContext) }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentSettingsBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        bindVersion()
        setupToggles()
        setupActions()
    }

    private fun bindVersion() {
        binding.versionLabel.text =
            getString(R.string.settings_version_placeholder, BuildConfig.VERSION_NAME)
    }

    private fun setupToggles() = with(binding) {
        notificationsSwitch.isChecked = settingsRepository.notificationsEnabled
        darkModeSwitch.isChecked = settingsRepository.darkModeEnabled
        settingsRepository.darkModeEnabled = darkModeSwitch.isChecked

        biometricSwitch.isChecked = settingsRepository.biometricEnabled
        dataSaverSwitch.isChecked = settingsRepository.dataSaverEnabled

        notificationsSwitch.setOnCheckedChangeListener { _, isChecked ->
            settingsRepository.notificationsEnabled = isChecked
            Snackbar.make(root, if (isChecked) R.string.settings_notifications_enabled else R.string.settings_notifications_disabled, Snackbar.LENGTH_SHORT).show()
        }
        darkModeSwitch.setOnCheckedChangeListener { _, isChecked ->
            settingsRepository.darkModeEnabled = isChecked
            Snackbar.make(root, if (isChecked) R.string.settings_dark_mode_enabled else R.string.settings_dark_mode_disabled, Snackbar.LENGTH_SHORT).show()
        }

        val canUseBiometrics = BiometricManager.from(requireContext())
            .canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG) == BiometricManager.BIOMETRIC_SUCCESS
        biometricSwitch.isEnabled = canUseBiometrics
        biometricSwitch.alpha = if (canUseBiometrics) 1f else 0.5f
        if (!canUseBiometrics) {
            biometricSwitch.isChecked = false
            settingsRepository.biometricEnabled = false
        }
        biometricSwitch.setOnCheckedChangeListener { _, isChecked ->
            settingsRepository.biometricEnabled = isChecked
            Snackbar.make(root, if (isChecked) R.string.settings_biometric_enabled else R.string.settings_biometric_disabled, Snackbar.LENGTH_SHORT).show()
        }

        dataSaverSwitch.setOnCheckedChangeListener { _, isChecked ->
            settingsRepository.dataSaverEnabled = isChecked
            Snackbar.make(root, if (isChecked) R.string.settings_data_saver_enabled else R.string.settings_data_saver_disabled, Snackbar.LENGTH_SHORT).show()
        }
    }

    private fun setupActions() = with(binding) {
        changePasswordButton.setOnClickListener {
            Snackbar.make(root, R.string.settings_change_password_placeholder, Snackbar.LENGTH_SHORT).show()
        }
        signOutButton.setOnClickListener {
            loginViewModel.signOut()
            Snackbar.make(root, R.string.settings_sign_out_confirmed, Snackbar.LENGTH_SHORT).show()
        }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}

