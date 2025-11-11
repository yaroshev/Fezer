package com.example.fezer.presentation.manage

import android.os.Bundle
import android.view.LayoutInflater
import android.view.View
import android.view.ViewGroup
import android.widget.TextView
import androidx.core.content.ContextCompat
import androidx.core.os.bundleOf
import androidx.core.view.isVisible
import androidx.core.widget.TextViewCompat
import androidx.fragment.app.Fragment
import androidx.fragment.app.viewModels
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.lifecycleScope
import androidx.lifecycle.repeatOnLifecycle
import androidx.navigation.fragment.findNavController
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.example.fezer.R
import com.example.fezer.databinding.FragmentManagePeopleBinding
import kotlinx.coroutines.launch

class ManagePeopleFragment : Fragment() {

    private var _binding: FragmentManagePeopleBinding? = null
    private val binding: FragmentManagePeopleBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")

    private val viewModel: ManagePeopleViewModel by viewModels()

    private lateinit var teamAdapter: TeamAdapter
    private lateinit var teamRecyclerView: RecyclerView
    private lateinit var emptyTeamsView: View
    private var showingTeamsList = true

    override fun onCreateView(
        inflater: LayoutInflater,
        container: ViewGroup?,
        savedInstanceState: Bundle?
    ): View {
        _binding = FragmentManagePeopleBinding.inflate(inflater, container, false)
        return binding.root
    }

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        setupTeamsCard()
        binding.inviteCard.setContent(renderPlaceholderText(R.string.manage_people_invites_placeholder))
        observeState()
    }

    override fun onDestroyView() {
        super.onDestroyView()
        _binding = null
    }

    private fun setupTeamsCard() {
        teamAdapter = TeamAdapter { team ->
            val args = bundleOf("teamId" to team.id.toString())
            findNavController().navigate(R.id.teamDetailFragment, args)
        }
        teamRecyclerView = RecyclerView(requireContext()).apply {
            layoutManager = LinearLayoutManager(requireContext(), LinearLayoutManager.VERTICAL, false)
            adapter = teamAdapter
            isNestedScrollingEnabled = false
        }
        emptyTeamsView = renderPlaceholderText(R.string.manage_people_team_placeholder)
        binding.teamCard.setContent(teamRecyclerView)
        showingTeamsList = true
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.peopleProgress.isVisible = state.isLoading
                    binding.peopleErrorContainer.isVisible = state.error != null
                    binding.peopleErrorText.text = state.error

                    if (state.teams.isNotEmpty()) {
                        if (!showingTeamsList) {
                            binding.teamCard.setContent(teamRecyclerView)
                            showingTeamsList = true
                        }
                        teamAdapter.submitList(state.teams)
                    } else if (!state.isLoading && state.error == null) {
                        teamAdapter.submitList(emptyList())
                        if (showingTeamsList) {
                            binding.teamCard.setContent(emptyTeamsView)
                            showingTeamsList = false
                        }
                    }
                }
            }
        }
    }

    private fun renderPlaceholderText(textRes: Int): View {
        return TextView(requireContext()).apply {
            setText(textRes)
            TextViewCompat.setTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
            setTextColor(ContextCompat.getColor(context, R.color.fezer_on_surface_variant))
        }
    }
}

