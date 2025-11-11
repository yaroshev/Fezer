package com.example.fezer.presentation.auth

import android.os.Bundle
import android.view.View
import androidx.core.view.isVisible
import androidx.core.widget.addTextChangedListener
import androidx.fragment.app.Fragment
import androidx.fragment.app.activityViewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.example.fezer.R
import com.example.fezer.auth.LoginViewModel
import com.example.fezer.databinding.FragmentWelcomeBinding
import kotlinx.coroutines.launch

class WelcomeFragment : Fragment(R.layout.fragment_welcome) {

    private var _binding: FragmentWelcomeBinding? = null
    private val binding: FragmentWelcomeBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val loginViewModel: LoginViewModel by activityViewModels()

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        _binding = FragmentWelcomeBinding.bind(view)

        binding.emailInput.addTextChangedListener { editable ->
            loginViewModel.updateEmail(editable?.toString().orEmpty())
        }
        binding.passwordInput.addTextChangedListener { editable ->
            loginViewModel.updatePassword(editable?.toString().orEmpty())
        }
        binding.loginButton.setOnClickListener {
            loginViewModel.signIn()
        }

        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                loginViewModel.state.collect { state ->
                    binding.progressBar.isVisible = state.isLoading
                    binding.loginButton.isEnabled = !state.isLoading
                    binding.errorText.isVisible = state.error != null
                    binding.errorText.text = state.error.orEmpty()

                    // Navigation handled by MainActivity observing the shared auth state
                }
            }
        }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}

