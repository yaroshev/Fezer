package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.widget.TextViewCompat
import androidx.fragment.app.Fragment
import com.example.fezer.R
import com.example.fezer.databinding.FragmentManageAvailabilityBinding

class ManageAvailabilityFragment : Fragment() {

    private var _binding: FragmentManageAvailabilityBinding? = null
    private val binding: FragmentManageAvailabilityBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentManageAvailabilityBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.weekCard.setContent(buildPlaceholderText(R.string.manage_availability_week_placeholder))
        binding.requestsCard.setContent(buildPlaceholderText(R.string.manage_availability_requests_placeholder))
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun buildPlaceholderText(textRes: Int): View {
        return TextView(requireContext()).apply {
            setText(textRes)
            TextViewCompat.setTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
            setTextColor(ContextCompat.getColor(context, R.color.fezer_on_surface_variant))
        }
    }
}

