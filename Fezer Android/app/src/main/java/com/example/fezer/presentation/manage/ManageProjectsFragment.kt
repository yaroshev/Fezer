package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.view.isVisible
import androidx.core.content.ContextCompat
import androidx.core.widget.TextViewCompat
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.example.fezer.R
import com.example.fezer.core.model.Project
import com.example.fezer.databinding.FragmentManageProjectsBinding
import kotlinx.coroutines.launch
import java.time.ZoneId
import java.time.format.DateTimeFormatter

class ManageProjectsFragment : Fragment() {

    private var _binding: FragmentManageProjectsBinding? = null
    private val binding: FragmentManageProjectsBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val viewModel: ManageProjectsViewModel by viewModels()

    private val dateFormatter = DateTimeFormatter.ofPattern("MMM d").withZone(ZoneId.systemDefault())

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentManageProjectsBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        observeState()
        binding.activeProjectsCard.setContent(renderLoadingView())
        binding.recentReportsCard.setContent(renderPlaceholderText(R.string.manage_projects_reports_placeholder))
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.progressBar.isVisible = state.isLoading
                    binding.errorContainer.isVisible = state.error != null
                    binding.errorText.text = state.error

                    if (state.projects.isNotEmpty()) {
                        binding.activeProjectsCard.setContent(renderProjectsList(state.projects))
                    } else if (!state.isLoading && state.error == null) {
                        binding.activeProjectsCard.setContent(renderPlaceholderText(R.string.manage_projects_empty_placeholder))
                    }
                }
            }
        }
    }

    private fun renderProjectsList(projects: List<Project>): View {
        val container = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
        }
        val subset = projects.take(5)
        subset.forEachIndexed { index, project ->
            val item = layoutInflater.inflate(R.layout.view_manage_project_row, container, false)
            item.findViewById<TextView>(R.id.projectName).text = project.name
            item.findViewById<TextView>(R.id.projectLocation).text = project.displayLocation
            item.findViewById<TextView>(R.id.projectMeta).text = getString(
                R.string.manage_projects_meta_format,
                dateFormatter.format(project.createdAt),
                project.statusText
            )
            if (index == subset.lastIndex) {
                item.findViewById<View>(R.id.projectDivider).isVisible = false
            }
            container.addView(item)
        }
        if (projects.size > 5) {
            val moreView = renderPlaceholderText(R.string.manage_projects_more_placeholder)
            container.addView(moreView)
        }
        return container
    }

    private fun renderLoadingView(): View {
        return layoutInflater.inflate(R.layout.view_loading_state, binding.root as ViewGroup, false)
    }

    private fun renderPlaceholderText(textRes: Int): View {
        return TextView(requireContext()).apply {
            setText(textRes)
            TextViewCompat.setTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
            setTextColor(ContextCompat.getColor(context, R.color.fezer_on_surface_variant))
        }
    }
}

