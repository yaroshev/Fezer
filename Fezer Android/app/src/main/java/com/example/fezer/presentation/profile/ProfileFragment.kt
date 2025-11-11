package com.example.fezer.presentation.profile

import android.os.Bundle
import android.view.View
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.view.isVisible
import androidx.fragment.app.Fragment
import androidx.fragment.app.activityViewModels
import androidx.fragment.app.viewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.fragment.findNavController
import com.example.fezer.R
import com.example.fezer.auth.LoginViewModel
import com.example.fezer.core.model.FezerUser
import com.example.fezer.databinding.FragmentProfileBinding
import coil.load
import com.google.android.material.snackbar.Snackbar
import kotlinx.coroutines.launch
import java.time.format.DateTimeFormatter

class ProfileFragment : Fragment(R.layout.fragment_profile) {

    private var _binding: FragmentProfileBinding? = null
    private val binding: FragmentProfileBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val viewModel: ProfileViewModel by viewModels()
    private val loginViewModel: LoginViewModel by activityViewModels()
    private val dateFormatter = DateTimeFormatter.ofPattern("MMM d, yyyy")

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        _binding = FragmentProfileBinding.bind(view)
        setupListeners()
        observeState()
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun setupListeners() = with(binding) {
        editProfileButton.setOnClickListener {
            Snackbar.make(root, R.string.profile_edit_placeholder, Snackbar.LENGTH_SHORT).show()
        }
        signOutButton.setOnClickListener {
            loginViewModel.signOut()
        }
        openSettingsButton.setOnClickListener {
            findNavController().navigate(R.id.settingsFragment)
        }
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.profileProgress.isVisible = state.isLoading
                    binding.profileErrorView.isVisible = state.error != null
                    binding.profileErrorView.text = state.error
                    binding.profileScrollView.isVisible = state.user != null
                    val user = state.user
                    if (user != null) {
                        bindUser(user)
                    }
                }
            }
        }
    }

    private fun bindUser(user: FezerUser) = with(binding) {
        nameView.text = user.displayName
        emailView.text = user.email
        roleView.text = user.role.rawValue.replace('_', ' ').replaceFirstChar { it.uppercase() }

        avatarView.load(user.fullAvatarUrl) {
            placeholder(R.drawable.bg_avatar_placeholder)
            error(R.drawable.bg_avatar_placeholder)
            crossfade(true)
        }

        contactCard.setContent(buildInfoList(
            listOf(
                InfoRow(getString(R.string.profile_contact_email_label), user.email),
                InfoRow(
                    getString(R.string.profile_contact_phone_label),
                    user.phoneNumber ?: getString(R.string.profile_contact_phone_placeholder)
                )
            )
        ))

        val professionalRows = mutableListOf<InfoRow>()
        professionalRows += InfoRow(
            getString(R.string.profile_professional_department_label),
            valueOrPlaceholder(user.department)
        )
        professionalRows += InfoRow(
            getString(R.string.profile_professional_position_label),
            valueOrPlaceholder(user.position)
        )
        professionalRows += InfoRow(
            getString(R.string.profile_professional_company_label),
            valueOrPlaceholder(user.companyName)
        )
        professionalRows += InfoRow(
            getString(R.string.profile_professional_start_label),
            user.startDate?.let { dateFormatter.format(it) } ?: getString(R.string.profile_value_placeholder)
        )
        professionalCard.setContent(buildInfoList(professionalRows))

        credentialsCard.setContent(buildInfoList(
            listOf(InfoRow(null, getString(R.string.profile_credentials_placeholder)))
        ))
    }

    private data class InfoRow(val label: String?, val value: String)

    private fun buildInfoList(rows: List<InfoRow>): View {
        val container = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
        }
        rows.forEachIndexed { index, row ->
            val item = layoutInflater.inflate(R.layout.view_profile_row, container, false)
            val labelView = item.findViewById<TextView>(R.id.rowLabel)
            val valueView = item.findViewById<TextView>(R.id.rowValue)
            labelView.isVisible = !row.label.isNullOrBlank()
            labelView.text = row.label
            valueView.text = row.value
            if (index == rows.lastIndex) {
                item.findViewById<View>(R.id.rowDivider).isVisible = false
            }
            container.addView(item)
        }
        return container
    }

    private fun valueOrPlaceholder(value: String?): String {
        val trimmed = value?.trim()
        return if (!trimmed.isNullOrEmpty()) trimmed else getString(R.string.profile_value_placeholder)
    }
}

