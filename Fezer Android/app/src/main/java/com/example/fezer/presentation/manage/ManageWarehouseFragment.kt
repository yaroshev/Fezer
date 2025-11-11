package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.widget.TextViewCompat
import androidx.core.view.isVisible
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import com.example.fezer.R
import com.example.fezer.core.model.Tool
import com.example.fezer.databinding.FragmentManageWarehouseBinding
import kotlinx.coroutines.launch

class ManageWarehouseFragment : Fragment() {

    private var _binding: FragmentManageWarehouseBinding? = null
    private val binding: FragmentManageWarehouseBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val viewModel: ManageWarehouseViewModel by viewModels()

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentManageWarehouseBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        observeState()
        binding.availableToolsCard.setContent(renderPlaceholderText(R.string.manage_warehouse_available_placeholder))
        binding.checkoutsCard.setContent(renderPlaceholderText(R.string.manage_warehouse_checkouts_placeholder))
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.warehouseProgress.isVisible = state.isLoading
                    binding.warehouseErrorContainer.isVisible = state.error != null
                    binding.warehouseErrorText.text = state.error

                    if (state.availableTools.isNotEmpty()) {
                        binding.availableToolsCard.setContent(renderToolsList(state.availableTools))
                    } else if (!state.isLoading && state.error == null) {
                        binding.availableToolsCard.setContent(renderPlaceholderText(R.string.manage_warehouse_available_placeholder))
                    }
                }
            }
        }
    }

    private fun renderToolsList(tools: List<Tool>): View {
        val container = LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
        }
        val subset = tools.take(5)
        subset.forEachIndexed { index, tool ->
            val item = layoutInflater.inflate(R.layout.view_manage_tool_row, container, false)
            item.findViewById<TextView>(R.id.toolName).text = tool.name
            item.findViewById<TextView>(R.id.toolStatus).text = tool.status.rawValue.replace('-', ' ').replaceFirstChar { it.uppercase() }
            item.findViewById<TextView>(R.id.toolProject).text = tool.displayProjectInfo
            if (index == subset.lastIndex) {
                item.findViewById<View>(R.id.toolDivider).isVisible = false
            }
            container.addView(item)
        }
        if (tools.size > 5) {
            val moreView = renderPlaceholderText(R.string.manage_projects_more_placeholder)
            container.addView(moreView)
        }
        return container
    }

    private fun renderPlaceholderText(textRes: Int): View {
        return TextView(requireContext()).apply {
            setText(textRes)
            TextViewCompat.setTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
            setTextColor(ContextCompat.getColor(context, R.color.fezer_on_surface_variant))
        }
    }
}

