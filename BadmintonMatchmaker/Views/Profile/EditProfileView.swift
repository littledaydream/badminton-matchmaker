import SwiftUI
import PhotosUI

struct EditProfileView: View {
    @Environment(AuthViewModel.self) private var authVM
    @Environment(\.dismiss) private var dismiss

    @State private var displayName: String = ""
    @State private var skillLevel: SkillLevel = .beginner1
    @State private var showLevelPicker = false
    @State private var showLevelGuide = false
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var avatarImage: UIImage?
    @State private var isUploadingAvatar = false
    @State private var avatarError: String?

    var body: some View {
        Form {
            // 頭像
            Section("頭像") {
                HStack {
                    Spacer()
                    VStack(spacing: 8) {
                        PhotosPicker(selection: $selectedPhoto, matching: .images) {
                            if isUploadingAvatar {
                                ProgressView()
                                    .frame(width: 80, height: 80)
                            } else if let avatarImage {
                                Image(uiImage: avatarImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 80, height: 80)
                                    .clipShape(Circle())
                            } else {
                                ZStack {
                                    Circle()
                                        .fill(LinearGradient(colors: [.green, .mint], startPoint: .topLeading, endPoint: .bottomTrailing))
                                        .frame(width: 80, height: 80)
                                    Text(String(displayName.prefix(1)))
                                        .font(.title)
                                        .fontWeight(.bold)
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        Text("點擊更換頭像")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if let avatarError {
                            Text(avatarError)
                                .font(.caption2)
                                .foregroundStyle(.red)
                        }
                    }
                    Spacer()
                }
                .padding(.vertical, 8)
            }
            .onChange(of: selectedPhoto) { _, newItem in
                Task { await loadAndUploadPhoto(newItem) }
            }

            Section("基本資料") {
                HStack {
                    Text("顯示名稱")
                        .foregroundStyle(.secondary)
                    TextField("輸入名稱", text: $displayName)
                        .multilineTextAlignment(.trailing)
                }
            }

            // 技術等級（用 sheet 選擇避免 Picker bug）
            Section {
                Button {
                    showLevelPicker = true
                } label: {
                    HStack {
                        Text("技術等級")
                            .foregroundStyle(.primary)
                        Spacer()
                        Text("\(skillLevel.icon) \(skillLevel.shortLabel)")
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }

                // 目前選擇的等級資訊
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(skillLevel.icon)
                            .font(.title2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(skillLevel.rawValue)
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Text(skillLevel.stageName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(skillLevel.levelDescription)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.top, 2)
                }
                .padding(.vertical, 4)

                Button {
                    showLevelGuide = true
                } label: {
                    Label("查看完整分級說明", systemImage: "info.circle")
                        .font(.subheadline)
                }
            } header: {
                Text("羽球程度（台灣羽推會分級）")
            }

            // 預覽
            Section("預覽") {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [.green, .mint],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 56, height: 56)

                        Text(String(displayName.prefix(1)))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(displayName.isEmpty ? "球友" : displayName)
                            .font(.headline)
                        HStack(spacing: 4) {
                            Text(skillLevel.icon)
                            Text(skillLevel.shortLabel)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text("·")
                                .foregroundStyle(.secondary)
                            Text(skillLevel.stageName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("編輯個人資料")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("儲存") {
                    saveProfile()
                    dismiss()
                }
                .fontWeight(.semibold)
                .disabled(displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .onAppear {
            if let user = authVM.currentUser {
                displayName = user.displayName
                skillLevel = user.skillLevel
            }
        }
        .sheet(isPresented: $showLevelPicker) {
            SkillLevelPickerView(selectedLevel: $skillLevel)
        }
        .sheet(isPresented: $showLevelGuide) {
            SkillLevelGuideView()
        }
    }

    private func saveProfile() {
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return }
        authVM.updateProfile(displayName: trimmedName, skillLevel: skillLevel)
    }

    private func loadAndUploadPhoto(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        avatarError = nil
        isUploadingAvatar = true

        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  let uiImage = UIImage(data: data) else {
                avatarError = "無法讀取圖片"
                isUploadingAvatar = false
                return
            }

            avatarImage = uiImage

            guard let uid = authVM.currentUser?.id else {
                avatarError = "請先登入"
                isUploadingAvatar = false
                return
            }

            let url = try await StorageManager.shared.uploadAvatar(image: uiImage, uid: uid)
            authVM.currentUser?.avatarURL = url
        } catch {
            avatarError = error.localizedDescription
        }

        isUploadingAvatar = false
    }
}

// MARK: - 等級選擇器（Sheet）

struct SkillLevelPickerView: View {
    @Binding var selectedLevel: SkillLevel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(SkillLevel.groupedLevels, id: \.stage) { group in
                    Section(group.stage) {
                        ForEach(group.levels) { level in
                            Button {
                                selectedLevel = level
                                dismiss()
                            } label: {
                                HStack(spacing: 10) {
                                    Text(level.icon)
                                        .font(.title3)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(level.rawValue)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                            .foregroundStyle(.primary)
                                        Text(level.levelDescription)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if selectedLevel == level {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("選擇技術等級")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
        }
    }
}

// MARK: - 分級說明完整表

struct SkillLevelGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(SkillLevel.groupedLevels, id: \.stage) { group in
                    Section(group.stage) {
                        ForEach(group.levels) { level in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    Text(level.icon)
                                        .font(.title3)
                                    Text(level.rawValue)
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                }
                                Text(level.levelDescription)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section {
                    Text("分級制度參考自台灣羽球推廣協會")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("台灣羽球程度分級")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("關閉") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    NavigationStack {
        EditProfileView()
    }
    .environment(AuthViewModel())
}
