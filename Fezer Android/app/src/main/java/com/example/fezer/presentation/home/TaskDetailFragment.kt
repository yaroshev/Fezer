package com.example.fezer.presentation.home

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.core.os.bundleOf
import androidx.fragment.app.Fragment
import com.example.fezer.R
import com.example.fezer.databinding.FragmentTaskDetailBinding
import java.util.UUID

class TaskDetailFragment : Fragment() {

    private var _binding: FragmentTaskDetailBinding? = null
    private val binding: FragmentTaskDetailBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val taskId: UUID?
        get() = arguments?.getString(ARG_TASK_ID)?.let { runCatching { UUID.fromString(it) }.getOrNull() }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentTaskDetailBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.taskDetailTitle.text = getString(R.string.home_task_detail_placeholder_title)
        binding.taskDetailSubtitle.text = taskId?.let {
            getString(R.string.home_task_detail_placeholder_id, it.toString())
        } ?: getString(R.string.home_task_detail_placeholder_missing)
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    companion object {
        private const val ARG_TASK_ID = "taskId"

        fun newInstance(taskId: UUID): TaskDetailFragment {
            return TaskDetailFragment().apply {
                arguments = bundleOf(ARG_TASK_ID to taskId.toString())
            }
        }
    }
}


