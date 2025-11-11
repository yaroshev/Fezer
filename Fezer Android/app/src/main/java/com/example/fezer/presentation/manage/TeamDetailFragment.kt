package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import androidx.core.os.bundleOf
import androidx.fragment.app.Fragment
import com.example.fezer.R
import com.example.fezer.databinding.FragmentTeamDetailBinding
import java.util.UUID

class TeamDetailFragment : Fragment() {

    private var _binding: FragmentTeamDetailBinding? = null
    private val binding: FragmentTeamDetailBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val teamId: UUID?
        get() = arguments?.getString(ARG_TEAM_ID)?.let { runCatching { UUID.fromString(it) }.getOrNull() }

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentTeamDetailBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        binding.teamDetailTitle.text = getString(R.string.manage_team_detail_placeholder_title)
        binding.teamDetailSubtitle.text = teamId?.let {
            getString(R.string.manage_team_detail_placeholder_id, it.toString())
        } ?: getString(R.string.manage_team_detail_placeholder_missing)
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    companion object {
        private const val ARG_TEAM_ID = "teamId"

        fun newInstance(teamId: UUID): TeamDetailFragment {
            return TeamDetailFragment().apply {
                arguments = bundleOf(ARG_TEAM_ID to teamId.toString())
            }
        }
    }
}


