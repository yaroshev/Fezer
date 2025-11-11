package com.example.fezer.presentation.ai

import android.os.Bundle
import android.view.View
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import androidx.core.content.getSystemService
import androidx.core.widget.addTextChangedListener
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.recyclerview.widget.LinearLayoutManager
import com.example.fezer.R
import com.example.fezer.databinding.FragmentAiBinding
import com.google.android.material.chip.Chip
import com.google.android.material.snackbar.Snackbar
import kotlinx.coroutines.launch

class AiFragment : Fragment(R.layout.fragment_ai) {

    private var _binding: FragmentAiBinding? = null
    private val binding: FragmentAiBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val viewModel: AiChatViewModel by viewModels()
    private val adapter = AiChatAdapter()

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        _binding = FragmentAiBinding.bind(view)
        setupRecyclerView()
        setupQuickActions()
        setupInput()
        observeState()
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun setupRecyclerView() = with(binding.messagesList) {
        layoutManager = LinearLayoutManager(requireContext()).apply {
            stackFromEnd = true
        }
        adapter = this@AiFragment.adapter
    }

    private fun setupQuickActions() = with(binding) {
        quickActionsChipGroup.setOnCheckedStateChangeListener { group, _ ->
            val checkedId = group.checkedChipId
            if (checkedId != View.NO_ID) {
                val chip = group.findViewById<Chip>(checkedId)
                val prompt = chip?.text?.toString()
                if (!prompt.isNullOrBlank()) {
                    dispatchQuickAction(prompt)
                }
                group.clearCheck()
            }
        }
    }

    private fun setupInput() = with(binding) {
        sendButton.isEnabled = false
        messageInput.addTextChangedListener { text ->
            sendButton.isEnabled = !text.isNullOrBlank() && !viewModel.state.value.isSending
        }
        sendButton.setOnClickListener {
            dispatchMessage()
        }
        messageInput.setOnEditorActionListener { _, actionId, _ ->
            if (actionId == EditorInfo.IME_ACTION_SEND) {
                dispatchMessage()
                true
            } else {
                false
            }
        }
    }

    private fun dispatchQuickAction(prompt: String) {
        viewModel.sendMessage(prompt)
        binding.messageInput.setText("")
        hideKeyboard()
    }

    private fun dispatchMessage() {
        val text = binding.messageInput.text?.toString().orEmpty()
        if (text.isBlank()) return
        viewModel.sendMessage(text)
        binding.messageInput.setText("")
        hideKeyboard()
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.aiLoadingIndicator.visibility = if (state.isSending) View.VISIBLE else View.GONE
                    binding.sendButton.isEnabled = !state.isSending && !binding.messageInput.text.isNullOrBlank()
                    adapter.submitList(state.messages) {
                        binding.messagesList.post {
                            binding.messagesList.scrollToPosition(adapter.itemCount - 1)
                        }
                    }
                    if (state.error != null) {
                        Snackbar.make(binding.root, state.error, Snackbar.LENGTH_LONG)
                            .setAction(R.string.dismiss) { viewModel.clearError() }
                            .show()
                    }
                }
            }
        }
    }

    private fun hideKeyboard() {
        val imm = requireContext().getSystemService<InputMethodManager>()
        imm?.hideSoftInputFromWindow(binding.messageInput.windowToken, 0)
    }
}

