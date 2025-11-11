package com.example.fezer.presentation.home

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.core.os.bundleOf
import androidx.fragment.app.Fragment
import com.example.fezer.R
import com.example.fezer.databinding.FragmentProjectDetailBinding
import java.util.UUID

class ProjectDetailFragment : Fragment() {

    private var _binding: FragmentProjectDetailBinding? = null
    private val binding: FragmentProjectDetailBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val projectId: UUID?
        get() = arguments?.getString(ARG_PROJECT_ID)?.let { runCatching { UUID.fromString(it) }.getOrNull() }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentProjectDetailBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.projectDetailTitle.text = getString(R.string.home_project_detail_placeholder_title)
        binding.projectDetailSubtitle.text = projectId?.let {
            getString(R.string.home_project_detail_placeholder_id, it.toString())
        } ?: getString(R.string.home_project_detail_placeholder_missing)
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    companion object {
        private const val ARG_PROJECT_ID = "projectId"

        fun newInstance(projectId: UUID): ProjectDetailFragment {
            return ProjectDetailFragment().apply {
                arguments = bundleOf(ARG_PROJECT_ID to projectId.toString())
            }
        }
    }
}


