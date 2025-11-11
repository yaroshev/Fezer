package com.example.fezer.presentation.home

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import com.example.fezer.databinding.BottomsheetScoreBinding
import com.google.android.material.bottomsheet.BottomSheetDialogFragment

class ScoreSheetFragment : BottomSheetDialogFragment() {

    private var _binding: BottomsheetScoreBinding? = null
    private val binding: BottomsheetScoreBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = BottomsheetScoreBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.scoreSheetTitle.text = binding.root.context.getString(
            com.example.fezer.R.string.home_score_sheet_placeholder_title
        )
        binding.scoreSheetSubtitle.text = binding.root.context.getString(
            com.example.fezer.R.string.home_score_sheet_placeholder_body
        )
        binding.scoreSheetDismissButton.setOnClickListener { dismissAllowingStateLoss() }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }
}


