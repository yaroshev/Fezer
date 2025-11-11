package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.View
import androidx.fragment.app.Fragment
import androidx.navigation.fragment.findNavController
import com.example.fezer.R
import com.example.fezer.databinding.FragmentManageBinding

class ManageFragment : Fragment(R.layout.fragment_manage) {

    private var _binding: FragmentManageBinding? = null
    private val binding: FragmentManageBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        _binding = FragmentManageBinding.bind(view)
        setupClicks()
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun setupClicks() = with(binding) {
        availabilityButton.setOnClickListener {
            findNavController().navigate(R.id.manageAvailabilityFragment)
        }
        projectsButton.setOnClickListener {
            findNavController().navigate(R.id.manageProjectsFragment)
        }
        warehouseButton.setOnClickListener {
            findNavController().navigate(R.id.manageWarehouseFragment)
        }
        peopleButton.setOnClickListener {
            findNavController().navigate(R.id.managePeopleFragment)
        }
    }
}

