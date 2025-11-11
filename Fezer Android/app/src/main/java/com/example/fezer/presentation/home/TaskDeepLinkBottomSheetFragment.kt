package com.example.fezer.presentation.home

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import com.example.fezer.R
import com.example.fezer.databinding.BottomsheetTaskLoaderBinding
import com.google.android.material.bottomsheet.BottomSheetDialogFragment
import java.util.UUID

class TaskDeepLinkBottomSheetFragment : BottomSheetDialogFragment() {

    private var _binding: BottomsheetTaskLoaderBinding? = null
    private val binding: BottomsheetTaskLoaderBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val taskId: UUID?
        get() = arguments?.getString(ARG_TASK_ID)?.let { runCatching { UUID.fromString(it) }.getOrNull() }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = BottomsheetTaskLoaderBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        val context = binding.root.context
        binding.taskLoaderTitle.text = context.getString(R.string.home_task_loader_placeholder_title)
        binding.taskLoaderSubtitle.text = taskId?.let {
            context.getString(R.string.home_task_loader_placeholder_body, it.toString())
        } ?: context.getString(R.string.home_task_loader_placeholder_missing)

        binding.taskLoaderDismissButton.setOnClickListener { dismissAllowingStateLoss() }
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    companion object {
        private const val ARG_TASK_ID = "taskId"

        fun newInstance(taskId: UUID): TaskDeepLinkBottomSheetFragment {
            return TaskDeepLinkBottomSheetFragment().apply {
                arguments = Bundle().apply { putString(ARG_TASK_ID, taskId.toString()) }
            }
        }
    }
}


