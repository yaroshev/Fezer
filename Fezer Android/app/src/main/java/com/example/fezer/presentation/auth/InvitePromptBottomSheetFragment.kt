package com.example.fezer.presentation.auth

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import com.example.fezer.databinding.BottomsheetInvitePromptBinding
import com.google.android.material.bottomsheet.BottomSheetDialogFragment

class InvitePromptBottomSheetFragment : BottomSheetDialogFragment() {

    private var _binding: BottomsheetInvitePromptBinding? = null
    private val binding: BottomsheetInvitePromptBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val inviteToken: String?
        get() = arguments?.getString(ARG_INVITE_TOKEN)

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = BottomsheetInvitePromptBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        val context = binding.root.context
        binding.invitePromptTitle.text = context.getString(
            com.example.fezer.R.string.invite_prompt_placeholder_title
        )
        binding.invitePromptSubtitle.text = inviteToken?.let {
            context.getString(com.example.fezer.R.string.invite_prompt_placeholder_body, it)
        } ?: context.getString(com.example.fezer.R.string.invite_prompt_placeholder_missing)

        binding.invitePromptDismissButton.setOnClickListener { dismissAllowingStateLoss() }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    companion object {
        private const val ARG_INVITE_TOKEN = "inviteToken"

        fun newInstance(inviteToken: String): InvitePromptBottomSheetFragment {
            return InvitePromptBottomSheetFragment().apply {
                arguments = Bundle().apply { putString(ARG_INVITE_TOKEN, inviteToken) }
            }
        }
    }
}


