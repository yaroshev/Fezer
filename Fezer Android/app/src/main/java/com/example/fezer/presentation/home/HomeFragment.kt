package com.example.fezer.presentation.home

import android.os.Bundle
import android.view.View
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
import androidx.navigation.fragment.findNavController
import androidx.recyclerview.widget.LinearLayoutManager
import androidx.recyclerview.widget.RecyclerView
import com.example.fezer.BuildConfig
import com.example.fezer.R
import com.example.fezer.databinding.FragmentHomeBinding
import com.google.android.gms.maps.MapsInitializer
import com.google.android.gms.maps.model.CameraPosition
import com.google.android.gms.maps.model.LatLng
import com.google.android.material.snackbar.Snackbar
import kotlinx.coroutines.launch

class HomeFragment : Fragment(R.layout.fragment_home) {

    private var _binding: FragmentHomeBinding? = null
    private val binding: FragmentHomeBinding
        get() = _binding ?: throw IllegalStateException("Binding accessed after view destroyed")
    private var mapInitialized = false

    private val viewModel: HomeViewModel by viewModels()
    private val assignmentsAdapter = AssignmentAdapter { assignment ->
        Snackbar.make(requireView(), getString(R.string.home_assignment_snackbar, assignment.taskSummary), Snackbar.LENGTH_SHORT).show()
    }
    private lateinit var assignmentsList: RecyclerView
    private lateinit var emptyAssignmentsView: View
    private var showingAssignmentsList = true

    override fun onViewCreated(view: View, savedInstanceState: Bundle?) {
        super.onViewCreated(view, savedInstanceState)
        _binding = FragmentHomeBinding.bind(view)
        if (BuildConfig.GOOGLE_MAPS_API_KEY.isNotBlank()) {
            setupMap(savedInstanceState)
        } else {
            binding.homeMapView.isVisible = false
            binding.mapPlaceholder.isVisible = true
            val onSurface = ContextCompat.getColor(requireContext(), R.color.fezer_on_surface)
            val onSurfaceVariant = ContextCompat.getColor(requireContext(), R.color.fezer_on_surface_variant)
            binding.homeGreeting.setTextColor(onSurface)
            binding.homeSubtitle.setTextColor(onSurfaceVariant)
        }
        setupAssignments()
        observeState()
        binding.createTaskFab.setOnClickListener {
            Snackbar.make(view, R.string.home_create_task_placeholder, Snackbar.LENGTH_SHORT).show()
        }
        binding.createButton.setOnClickListener {
            Snackbar.make(view, R.string.home_create_task_placeholder, Snackbar.LENGTH_SHORT).show()
        }
        binding.settingsButton.setOnClickListener {
            findNavController().navigate(R.id.settingsFragment)
        }
        binding.scoreChip.setOnClickListener {
            findNavController().navigate(R.id.scoreSheetFragment)
        }
        binding.boardChipGroup.setOnCheckedStateChangeListener { group, _ ->
            val message = when (group.checkedChipId) {
                R.id.boardChipProjects -> getString(R.string.home_board_filter_projects_placeholder)
                R.id.boardChipTeams -> getString(R.string.home_board_filter_teams_placeholder)
                else -> getString(R.string.home_board_filter_activity_placeholder)
            }
            Snackbar.make(view, message, Snackbar.LENGTH_SHORT).show()
        }
        viewModel.refresh()
    }

    override fun onDestroyView() {
        if (mapInitialized) {
            _binding?.homeMapView?.onDestroy()
            mapInitialized = false
        }
        super.onDestroyView()
        _binding = null
    }

    override fun onStart() {
        super.onStart()
        if (mapInitialized) {
            _binding?.homeMapView?.onStart()
        }
    }

    override fun onResume() {
        super.onResume()
        if (mapInitialized) {
            _binding?.homeMapView?.onResume()
        }
    }

    override fun onStop() {
        if (mapInitialized) {
            _binding?.homeMapView?.onStop()
        }
        super.onStop()
    }

    override fun onPause() {
        if (mapInitialized) {
            _binding?.homeMapView?.onPause()
        }
        super.onPause()
    }

    override fun onLowMemory() {
        super.onLowMemory()
        if (mapInitialized) {
            _binding?.homeMapView?.onLowMemory()
        }
    }

    override fun onSaveInstanceState(outState: Bundle) {
        super.onSaveInstanceState(outState)
        if (mapInitialized) {
            val mapViewBundle = outState.getBundle(MAP_BUNDLE_KEY) ?: Bundle().also {
                outState.putBundle(MAP_BUNDLE_KEY, it)
            }
            _binding?.homeMapView?.onSaveInstanceState(mapViewBundle)
        }
    }

    private fun setupMap(savedInstanceState: Bundle?) {
        val mapViewBundle = savedInstanceState?.getBundle(MAP_BUNDLE_KEY)
        binding.homeMapView.onCreate(mapViewBundle)
        MapsInitializer.initialize(requireContext())
        mapInitialized = true
        binding.homeMapView.getMapAsync { googleMap ->
            googleMap.uiSettings.isCompassEnabled = false
            googleMap.uiSettings.isMapToolbarEnabled = false
            googleMap.uiSettings.isMyLocationButtonEnabled = false
            val defaultLocation = LatLng(37.773972, -122.431297) // San Francisco placeholder
            val cameraPosition = CameraPosition.Builder()
                .target(defaultLocation)
                .zoom(10f)
                .build()
            googleMap.moveCamera(com.google.android.gms.maps.CameraUpdateFactory.newCameraPosition(cameraPosition))
        }
    }

    private fun setupAssignments() {
        assignmentsList = RecyclerView(requireContext()).apply {
            layoutManager = LinearLayoutManager(requireContext(), LinearLayoutManager.VERTICAL, false)
            adapter = assignmentsAdapter
            isNestedScrollingEnabled = false
        }
        emptyAssignmentsView = buildEmptyAssignmentsView()
        binding.assignmentsCard.setContent(assignmentsList)
        showingAssignmentsList = true
        binding.homeGreeting.text = getString(R.string.home_greeting_default)
        binding.homeSubtitle.text = getString(R.string.home_subtitle_default)
    }

    private fun observeState() {
        viewLifecycleOwner.lifecycleScope.launch {
            viewLifecycleOwner.repeatOnLifecycle(Lifecycle.State.STARTED) {
                viewModel.state.collect { state ->
                    binding.homeProgress.isVisible = state.isLoading
                    binding.homeError.apply {
                        isVisible = state.error != null
                        text = state.error
                    }
                    binding.scoreChip.text = state.score.toString()
                    binding.scoreChip.isEnabled = state.user != null
                    val user = state.user
                    if (user != null) {
                        val firstName = user.firstName ?: user.displayName
                        binding.homeGreeting.text = getString(R.string.home_greeting_format, firstName)
                        binding.homeSubtitle.text = if (state.assignments.isNotEmpty()) {
                            getString(R.string.home_subtitle_active, state.assignments.size)
                        } else {
                            getString(R.string.home_subtitle_default)
                        }
                    } else {
                        binding.homeGreeting.text = getString(R.string.home_greeting_default)
                        binding.homeSubtitle.text = getString(R.string.home_subtitle_default)
                    }
                    if (state.assignments.isNotEmpty()) {
                        if (!showingAssignmentsList) {
                            binding.assignmentsCard.setContent(assignmentsList)
                            showingAssignmentsList = true
                        }
                        assignmentsAdapter.submitList(state.assignments)
                    } else if (!state.isLoading && state.error == null) {
                        assignmentsAdapter.submitList(emptyList())
                        if (showingAssignmentsList) {
                            binding.assignmentsCard.setContent(emptyAssignmentsView)
                            showingAssignmentsList = false
                        }
                    }
                }
            }
        }
    }

    private fun buildEmptyAssignmentsView(): View {
        return LinearLayout(requireContext()).apply {
            orientation = LinearLayout.VERTICAL
            val message = TextView(requireContext()).apply {
                text = getString(R.string.home_assignments_empty)
                TextViewCompat.setTextAppearance(this, com.google.android.material.R.style.TextAppearance_Material3_BodyMedium)
                setTextColor(ContextCompat.getColor(context, R.color.fezer_on_surface_variant))
            }
            addView(message)
        }
    }

    companion object {
        private const val MAP_BUNDLE_KEY = "home_map_bundle"
    }
}

