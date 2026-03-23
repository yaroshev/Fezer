import SwiftUI

struct CompanyDetailPlaceholderView: View {
	let companyId: UUID
	var initialCompany: Company? = nil
	/// When true, fetches company from server on appear (like ToolDetailView's autoLoad).
	var autoLoad: Bool = true
	var onUpdate: ((Company) -> Void)?
	var onDelete: (() -> Void)?

	@State private var displayCompany: Company?
	@State private var isEditing = false
	@State private var editedName = ""
	@State private var displayName: String = ""
	@State private var showDeleteConfirm = false
	@State private var isDeleting = false
	@State private var saveError: String?
	@State private var showInviteSheet = false
	@State private var showJoinRequests = false
	@State private var pendingRequestCount = 0
	@State private var selectedImage: UIImage?
	@State private var remoteImage: UIImage?
	@State private var isLoadingRemoteImage = false
	@State private var showingImageSource = false
	@State private var showingImagePicker = false
	@State private var imagePickerSourceType: UIImagePickerController.SourceType = .photoLibrary
	@State private var isUploadingImage = false
	@State private var isLoading = true
	@Environment(\.dismiss) private var dismiss

	init(company: Company, onUpdate: ((Company) -> Void)? = nil, onDelete: (() -> Void)? = nil) {
		self.companyId = company.id
		self.initialCompany = company
		self.autoLoad = false  // Use passed company; parent refetches on update (like tools with initialTool)
		self.onUpdate = onUpdate
		self.onDelete = onDelete
		_displayCompany = State(initialValue: company)
		_isLoading = State(initialValue: false)
	}

	init(companyId: UUID, initialCompany: Company? = nil, autoLoad: Bool = true, onUpdate: ((Company) -> Void)? = nil, onDelete: (() -> Void)? = nil) {
		self.companyId = companyId
		self.initialCompany = initialCompany
		self.autoLoad = autoLoad
		self.onUpdate = onUpdate
		self.onDelete = onDelete
		_displayCompany = State(initialValue: initialCompany)
		_isLoading = State(initialValue: initialCompany == nil)
	}

	var body: some View {
		Group {
			if isLoading {
				ProgressView()
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			} else if let company = displayCompany {
				detailContent(company)
			} else {
				ContentUnavailableView("Company Not Found", systemImage: "building.2", description: Text("This company may have been deleted."))
			}
		}
		.task {
			if let preloaded = initialCompany, displayCompany == nil {
				displayCompany = preloaded
				syncEditorFields(from: preloaded)
				isLoading = false
			}
			if let c = displayCompany {
				if editedName.isEmpty { syncEditorFields(from: c) }
			}
			// Always refetch so we get fresh imageUrl from DB when re-entering (fetchCompany now uses companies table directly).
			await loadCompanySilently()
			await loadPendingRequestCount()
		}
		.task(id: displayCompany?.imageUrl) {
			await loadRemoteCompanyImageIfNeeded()
		}
		.onChange(of: selectedImage) { _, newImage in
			guard let newImage else { return }
			Task { await uploadCompanyImage(newImage) }
		}
		.onAppear {
			if let c = displayCompany {
				editedName = c.name
				displayName = c.name
			}
		}
		.confirmationDialog("Delete Company?", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
			Button("Delete", role: .destructive) {
				Task { await deleteCompany() }
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("This cannot be undone. All members will be removed.")
		}
		.alert("Save Failed", isPresented: Binding(
			get: { saveError != nil },
			set: { if !$0 { saveError = nil } }
		)) {
			Button("OK", role: .cancel) { saveError = nil }
		} message: {
			if let msg = saveError { Text(msg) }
		}
	}

	@ViewBuilder
	private func detailContent(_ company: Company) -> some View {
		ScrollView {
			VStack(spacing: 16) {
				SectionCard {
					VStack(alignment: .leading, spacing: 12) {
						HStack(spacing: 14) {
							companyAvatarView
							VStack(alignment: .leading, spacing: 4) {
								if isEditing {
									TextField("Company name", text: $editedName)
										.font(.title2.weight(.bold))
								} else {
									Text(displayName)
										.font(.title2.weight(.bold))
								}
								OrgStatLabel(icon: "person.2", text: "\(displayCompany?.memberCount ?? 0) members")
							}
							Spacer()
						}
					}
				}
				.padding(.horizontal, 16)

			HStack(spacing: 10) {
				Button { showInviteSheet = true } label: {
					Label("Invite", systemImage: "person.badge.plus")
						.font(.subheadline.weight(.medium))
						.frame(maxWidth: .infinity)
						.frame(height: 44)
						.background(Color.accentColor)
						.foregroundStyle(.white)
						.clipShape(RoundedRectangle(cornerRadius: 10))
				}

				NavigationLink {
					JoinRequestsView(company: company)
				} label: {
					HStack(spacing: 4) {
						Label("Requests", systemImage: "person.badge.clock")
						if pendingRequestCount > 0 {
							Text("\(pendingRequestCount)")
								.font(.caption2.weight(.bold))
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.red)
								.foregroundStyle(.white)
								.clipShape(Capsule())
						}
					}
					.font(.subheadline.weight(.medium))
					.frame(maxWidth: .infinity)
					.frame(height: 44)
					.background(Color(.tertiarySystemBackground))
					.clipShape(RoundedRectangle(cornerRadius: 10))
				}
			}
			.padding(.horizontal, 16)

			NavigationLink {
				PositionsListView(company: company) {
					Task { await loadCompanySilently() }
				}
			} label: {
				SectionCard {
					HStack(spacing: 14) {
						OrgEntityIcon(systemName: "rectangle.3.group", tint: .indigo, size: 44)
						VStack(alignment: .leading, spacing: 4) {
							Text("Positions")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
							Text("Hierarchy & permissions")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.vertical, 4)
				}
			}
			.padding(.horizontal, 16)
			.buttonStyle(.plain)

			NavigationLink {
				CompanyMembersView(company: company) {
					Task { await loadCompanySilently() }
				}
			} label: {
				SectionCard {
					HStack(spacing: 14) {
						OrgEntityIcon(systemName: "person.2", tint: .blue, size: 44)
						VStack(alignment: .leading, spacing: 4) {
							Text("Members")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
							Text("\(displayCompany?.memberCount ?? 0) member\((displayCompany?.memberCount ?? 0) == 1 ? "" : "s")")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.vertical, 4)
				}
			}
			.padding(.horizontal, 16)
			.buttonStyle(.plain)
			}
			.padding(.vertical, 20)
		}
		.background(Color(.systemGroupedBackground))
		.navigationTitle(isEditing ? "Edit Company" : (displayCompany?.name ?? displayName))
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				if isEditing {
					Button("Save") {
						Task { await saveChanges() }
					}
				} else {
					Menu {
						Button { isEditing = true; editedName = displayName } label: {
							Label("Edit", systemImage: "pencil")
						}
						Divider()
						Button(role: .destructive) { showDeleteConfirm = true } label: {
							Label("Delete", systemImage: "trash")
						}
					} label: {
						Image(systemName: "ellipsis.circle")
					}
				}
			}
		}
		.sheet(isPresented: $showInviteSheet) {
			CompanyInviteSheet(company: company)
		}
		.sheet(isPresented: $showingImagePicker) {
			ProfileImagePicker(selectedImage: $selectedImage, sourceType: imagePickerSourceType)
		}
		.confirmationDialog("Company Photo", isPresented: $showingImageSource) {
			Button("Camera") {
				imagePickerSourceType = .camera
				showingImagePicker = true
			}
			Button("Photo Library") {
				imagePickerSourceType = .photoLibrary
				showingImagePicker = true
			}
			if displayCompany?.imageUrl != nil || selectedImage != nil {
				Button("Remove Photo", role: .destructive) {
					Task { await removeCompanyImage() }
				}
			}
			Button("Cancel", role: .cancel) {}
		}
	}

	private func syncEditorFields(from c: Company) {
		editedName = c.name
		displayName = c.name
	}

	private func loadCompanySilently() async {
		let showSpinner = displayCompany == nil
		if showSpinner { isLoading = true }
		do {
			if let fetched = try await CompanySupabaseService.shared.fetchCompany(id: companyId) {
				displayCompany = fetched
				if !isEditing { syncEditorFields(from: fetched) }
				onUpdate?(fetched)
			}
		} catch {
			if showSpinner { saveError = "Failed to load company: \(error.localizedDescription)" }
		}
		if showSpinner { isLoading = false }
	}

	private var companyAvatarView: some View {
		Button { showingImageSource = true } label: {
			ZStack(alignment: .bottomTrailing) {
				Group {
					if let selectedImage {
						Image(uiImage: selectedImage)
							.resizable()
							.aspectRatio(contentMode: .fill)
					} else if let remoteImage {
						Image(uiImage: remoteImage)
							.resizable()
							.aspectRatio(contentMode: .fill)
					} else if isLoadingRemoteImage {
						companyIconPlaceholder
							.overlay(ProgressView().controlSize(.small))
					} else if let c = displayCompany {
						CompanyAvatarView(company: c, size: 56)
					} else {
						companyIconPlaceholder
					}
				}
				.frame(width: 56, height: 56)
				.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

				if isUploadingImage {
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.fill(.black.opacity(0.45))
						.frame(width: 56, height: 56)
						.overlay(ProgressView().tint(.white).controlSize(.small))
				}

				Image(systemName: "camera.fill")
					.font(.system(size: 10, weight: .semibold))
					.foregroundStyle(.white)
					.padding(4)
					.background(Circle().fill(Color.accentColor))
					.offset(x: 2, y: 2)
			}
		}
		.buttonStyle(.plain)
	}

	private var companyIconPlaceholder: some View {
		RoundedRectangle(cornerRadius: 14, style: .continuous)
			.fill(Color.blue.opacity(0.12))
			.overlay {
				Image(systemName: "building.2")
					.font(.system(size: 24, weight: .medium))
					.foregroundStyle(.blue)
			}
	}

	private func loadRemoteCompanyImageIfNeeded() async {
		guard selectedImage == nil else { return }
		guard let urlString = displayCompany?.imageUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
		      !urlString.isEmpty else {
			isLoadingRemoteImage = false
			remoteImage = nil
			return
		}
		remoteImage = nil
		isLoadingRemoteImage = true
		defer { isLoadingRemoteImage = false }
		let img = await CompanySupabaseService.shared.loadCompanyImage(from: urlString)
		remoteImage = img
	}

	private func uploadCompanyImage(_ image: UIImage) async {
		guard var c = displayCompany else { return }
		isUploadingImage = true
		defer { isUploadingImage = false }
		do {
			let url = try await CompanySupabaseService.shared.uploadCompanyImage(image, for: c.id)
			c.imageUrl = url + "?t=\(Int(Date().timeIntervalSince1970))"
			displayCompany = c
			remoteImage = image
			onUpdate?(c)
		} catch {
			saveError = "Failed to upload image: \(error.localizedDescription)"
			selectedImage = nil
		}
	}

	private func removeCompanyImage() async {
		guard var c = displayCompany else { return }
		isUploadingImage = true
		defer { isUploadingImage = false }
		do {
			try await CompanySupabaseService.shared.deleteCompanyImage(for: c.id)
			selectedImage = nil
			remoteImage = nil
			c.imageUrl = nil
			displayCompany = c
			onUpdate?(c)
		} catch {
			saveError = "Failed to remove image: \(error.localizedDescription)"
		}
	}

	private func saveChanges() async {
		guard var c = displayCompany else { return }
		let trimmed = editedName.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty, trimmed != displayName else {
			isEditing = false
			return
		}
		c.name = trimmed
		c.updatedAt = Date()
		do {
			try await CompanySupabaseService.shared.updateCompany(c)
			displayCompany = c
			displayName = trimmed
			isEditing = false
			onUpdate?(c)
		} catch {
			let msg = error.localizedDescription
			saveError = (msg.contains("duplicate") || msg.contains("companies_name_key"))
				? "A company with this name already exists."
				: msg
		}
	}

	private func loadPendingRequestCount() async {
		let requests = (try? await CompanyJoinRequestService.shared.fetchPendingRequests(for: companyId)) ?? []
		pendingRequestCount = requests.count
	}

	private func deleteCompany() async {
		isDeleting = true
		do {
			try await CompanySupabaseService.shared.deleteCompany(id: companyId)
			dismiss()
			onDelete?()
		} catch {}
		isDeleting = false
	}
}
