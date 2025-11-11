package com.example.fezer.presentation.ai

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.fragment.app.Fragment
import com.example.fezer.R
import com.example.fezer.databinding.FragmentAiHistoryBinding

class AiSessionHistoryFragment : Fragment() {

    private var _binding: FragmentAiHistoryBinding? = null
    private val binding: FragmentAiHistoryBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentAiHistoryBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.aiHistoryTitle.text = getString(R.string.ai_session_history_placeholder_title)
        binding.aiHistorySubtitle.text = getString(R.string.ai_session_history_placeholder_body)
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}


