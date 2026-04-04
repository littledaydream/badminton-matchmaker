import SwiftUI
import MapKit
import CoreLocation

struct MapExploreView: View {
    @Environment(MatchViewModel.self) private var matchVM
    @Environment(AuthViewModel.self) private var authVM

    @State private var selectedMatchID: String?
    @State private var selectedGym: Gym?
    @State private var showCreateMatch = false
    @State private var showCreateMatchForGym = false
    @State private var showNavigationOptions = false
    @State private var navigationGym: Gym?
    @State private var showLocationDeniedAlert = false
    @State private var mapPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 25.0330, longitude: 121.5654),
            span: MKCoordinateSpan(latitudeDelta: 0.15, longitudeDelta: 0.15)
        )
    )

    @StateObject private var locationManager = LocationManager()

    /// 成本控制服務
    private let remoteConfig = RemoteConfigService.shared
    private let placesService = PlacesService.shared
    private let favoriteService = FavoriteGymService.shared

    /// 所有球館（排除有揪團的，避免重疊）
    private var gymsWithoutMatch: [Gym] {
        let matchGymIDs = Set(matchVM.mapAnnotations.map(\.gym.id))
        return GymDataProvider.shared.gyms.filter { !matchGymIDs.contains($0.id) }
    }

    var body: some View {
        @Bindable var vm = matchVM

        NavigationStack {
            if !remoteConfig.isMapSearchEnabled {
                MaintenanceView(message: remoteConfig.maintenanceMessage)
            } else {
                ZStack(alignment: .bottom) {
                    // 地圖本體
                    Map(position: $mapPosition) {
                        // 使用者位置
                        UserAnnotation()

                        // 揪團標記（綠色/橘色）
                        ForEach(matchVM.mapAnnotations) { match in
                            Annotation(match.gym.name, coordinate: match.gym.coordinate) {
                                MatchMapPin(match: match, isSelected: selectedMatchID == match.id)
                                    .onTapGesture {
                                        withAnimation(.spring(duration: 0.3)) {
                                            selectedMatchID = match.id
                                            selectedGym = nil
                                        }
                                    }
                            }
                        }

                        // 所有球館標記（灰色小圓點）
                        ForEach(gymsWithoutMatch) { gym in
                            let isFav = favoriteService.isFavorite(gym)
                            Annotation(gym.name, coordinate: gym.coordinate) {
                                GymMapPin(
                                    isFavorite: isFav,
                                    isSelected: selectedGym?.id == gym.id
                                )
                                .onTapGesture {
                                    withAnimation(.spring(duration: 0.3)) {
                                        selectedGym = gym
                                        selectedMatchID = nil
                                    }
                                }
                            }
                        }
                    }
                    .mapStyle(.standard(pointsOfInterest: .including([.fitnessCenter])))
                    .mapControls {
                        MapCompass()
                        MapScaleView()
                    }
                    .ignoresSafeArea(edges: .top)
                    .onMapCameraChange(frequency: .onEnd) { context in
                        placesService.onMapIdle(at: context.region.center)
                    }

                    // 右下角按鈕群組
                    VStack(spacing: 10) {
                        Spacer()
                        HStack {
                            Spacer()
                            VStack(spacing: 10) {
                                // 定位按鈕
                                Button {
                                    locateUser()
                                } label: {
                                    Image(systemName: "location.fill")
                                        .font(.body)
                                        .foregroundStyle(.blue)
                                        .padding(12)
                                        .background(.regularMaterial)
                                        .clipShape(Circle())
                                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                                }
                            }
                            .padding(.trailing, 16)
                            .padding(.bottom, selectedMatchID != nil || selectedGym != nil ? 140 : 16)
                        }
                    }

                    // 左上角 API 用量指示器
                    VStack {
                        HStack {
                            APIUsageBadge(
                                current: remoteConfig.todayAPICallCount,
                                limit: remoteConfig.dailyAPICallLimit
                            )
                            Spacer()
                        }
                        .padding(.horizontal)
                        Spacer()
                    }

                    // 底部預覽卡片：揪團
                    if let matchID = selectedMatchID,
                       let match = matchVM.matches.first(where: { $0.id == matchID }) {
                        HStack(alignment: .top, spacing: 8) {
                            NavigationLink(value: match.id) {
                                MatchPreviewCard(match: match)
                            }
                            VStack(spacing: 8) {
                                FavoriteButton(gym: match.gym)
                                // 導航按鈕
                                NavigationButton {
                                    navigationGym = match.gym
                                    showNavigationOptions = true
                                }
                            }
                        }
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }

                    // 底部預覽卡片：球館（無揪團）
                    if let gym = selectedGym {
                        GymPreviewCard(
                            gym: gym,
                            userLocation: locationManager.lastLocation,
                            onNavigate: {
                                navigationGym = gym
                                showNavigationOptions = true
                            },
                            onCreateMatch: {
                                if authVM.requireAuth() {
                                    showCreateMatchForGym = true
                                }
                            }
                        )
                        .padding(.horizontal)
                        .padding(.bottom, 8)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .navigationTitle("探索")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            if authVM.requireAuth() {
                                showCreateMatch = true
                            }
                        } label: {
                            Image(systemName: "plus.circle.fill")
                                .font(.title3)
                        }
                    }
                }
                .navigationDestination(for: String.self) { matchID in
                    if let match = matchVM.matches.first(where: { $0.id == matchID }) {
                        MatchDetailView(match: match)
                    }
                }
                .sheet(isPresented: $showCreateMatch) {
                    CreateMatchView()
                }
                .sheet(isPresented: $showCreateMatchForGym) {
                    if let gym = selectedGym {
                        CreateMatchView(preselectedGym: gym)
                    }
                }
                .searchable(text: $vm.searchText, prompt: "搜尋場地或球友")
                .confirmationDialog("選擇導航方式", isPresented: $showNavigationOptions) {
                    if let gym = navigationGym {
                        Button("Apple 地圖") {
                            openAppleMaps(gym: gym)
                        }
                        Button("Google 地圖") {
                            openGoogleMaps(gym: gym)
                        }
                        Button("取消", role: .cancel) {}
                    }
                }
                .alert("定位權限已關閉", isPresented: $showLocationDeniedAlert) {
                    Button("前往設定") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    Button("取消", role: .cancel) {}
                } message: {
                    Text("請前往「設定 → 隱私權與安全性 → 定位服務 → 羽你相遇」，將定位設為「使用 App 期間」。")
                }
                .task {
                    locationManager.requestPermission()
                }
                .onAppear {
                    // 如果已有位置快取，直接置中
                    if let loc = locationManager.lastLocation {
                        mapPosition = .region(MKCoordinateRegion(
                            center: loc,
                            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
                        ))
                    }
                }
                .onChange(of: locationManager.lastLocation) { _, newLocation in
                    // 位置更新時（首次取得或定位按鈕觸發），自動置中地圖
                    guard let loc = newLocation else { return }
                    centerMapOnUser(loc)
                }
            }
        }
    }

    // MARK: - 定位

    private func locateUser() {
        // 每次點擊都強制取得最新位置（不沿用舊快取）
        locationManager.requestFreshLocation {
            showLocationDeniedAlert = true
        }
    }

    private func centerMapOnUser(_ coordinate: CLLocationCoordinate2D) {
        withAnimation {
            mapPosition = .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
            ))
        }
    }

    // MARK: - 導航

    private func openAppleMaps(gym: Gym) {
        // 用地址導航，Apple Maps 會自己精確定位
        let addr = gym.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let url = URL(string: "http://maps.apple.com/?daddr=\(addr)") {
            UIApplication.shared.open(url)
        }
    }

    private func openGoogleMaps(gym: Gym) {
        // 用地址導航，Google Maps 會自己精確定位
        let addr = gym.address.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        let googleURL = "comgooglemaps://?daddr=\(addr)&directionsmode=driving"
        let webURL = "https://www.google.com/maps/dir/?api=1&destination=\(addr)"

        if let url = URL(string: googleURL), UIApplication.shared.canOpenURL(url) {
            UIApplication.shared.open(url)
        } else if let url = URL(string: webURL) {
            UIApplication.shared.open(url)
        }
    }
}

// MARK: - CLLocationCoordinate2D Equatable（供 onChange 使用）

extension CLLocationCoordinate2D: @retroactive Equatable {
    public static func == (lhs: CLLocationCoordinate2D, rhs: CLLocationCoordinate2D) -> Bool {
        lhs.latitude == rhs.latitude && lhs.longitude == rhs.longitude
    }
}

// MARK: - 位置管理

class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var lastLocation: CLLocationCoordinate2D?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    /// App 啟動時呼叫：決定是否請求授權或開始定位
    func requestPermission() {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        case .notDetermined:
            // 尚未決定：先請求授權，授權後由 locationManagerDidChangeAuthorization 啟動定位
            manager.requestWhenInUseAuthorization()
        default:
            break
        }
    }

    /// 定位按鈕點擊時呼叫：強制取得最新位置（不使用快取）
    func requestFreshLocation(onDenied: (() -> Void)? = nil) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            onDenied?()
        @unknown default:
            break
        }
    }

    // iOS 14+ 授權狀態改變時呼叫
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.startUpdatingLocation()
        default:
            break
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last {
            DispatchQueue.main.async {
                self.lastLocation = loc.coordinate
            }
            manager.stopUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        print("⚠️ [Location] 定位失敗：\(error.localizedDescription)")
    }
}

// MARK: - 球館地圖標記（小圓點）

struct GymMapPin: View {
    var isFavorite: Bool = false
    var isSelected: Bool = false

    var body: some View {
        ZStack {
            Circle()
                .fill(isFavorite ? .pink : Color(.systemGray3))
                .frame(width: isSelected ? 36 : 24, height: isSelected ? 36 : 24)

            Image(systemName: isFavorite ? "heart.fill" : "figure.badminton")
                .font(isSelected ? .caption : .system(size: 10))
                .foregroundStyle(.white)
        }
        .shadow(radius: 2)
        .animation(.spring(duration: 0.3), value: isSelected)
    }
}

// MARK: - 導航按鈕

struct NavigationButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                .font(.body)
                .foregroundStyle(.blue)
                .padding(10)
                .background(.regularMaterial)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 球館預覽卡片（含距離 + 導航）

struct GymPreviewCard: View {
    let gym: Gym
    let userLocation: CLLocationCoordinate2D?
    let onNavigate: () -> Void
    let onCreateMatch: () -> Void

    private var distanceText: String? {
        guard let userLoc = userLocation else { return nil }
        let userCL = CLLocation(latitude: userLoc.latitude, longitude: userLoc.longitude)
        let gymCL = CLLocation(latitude: gym.latitude, longitude: gym.longitude)
        let dist = userCL.distance(from: gymCL)
        if dist < 1000 {
            return "\(Int(dist))m"
        } else {
            return String(format: "%.1fkm", dist / 1000)
        }
    }

    var body: some View {
        HStack(spacing: 14) {
            // Gym icon
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.blue.opacity(0.12))
                    .frame(width: 56, height: 56)
                Image(systemName: "figure.badminton")
                    .font(.title2)
                    .foregroundStyle(.blue)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(gym.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)

                Text(gym.address)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                HStack(spacing: 12) {
                    if let dist = distanceText {
                        Label(dist, systemImage: "location")
                            .font(.caption2)
                            .foregroundStyle(.blue)
                    }
                    Text("目前沒有揪團活動")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            Spacer()

            VStack(spacing: 6) {
                // 導航
                Button(action: onNavigate) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.body)
                        .foregroundStyle(.blue)
                        .padding(8)
                        .background(Color.blue.opacity(0.12))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)

                // 開團
                Button(action: onCreateMatch) {
                    Text("開團")
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.green)
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
}

// MARK: - Match Map Pin

struct MatchMapPin: View {
    let match: Match
    var isSelected: Bool = false

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(match.status == .full ? .orange : .green)
                    .frame(width: isSelected ? 44 : 36, height: isSelected ? 44 : 36)

                Image(systemName: "figure.badminton")
                    .font(isSelected ? .body : .caption)
                    .foregroundStyle(.white)
            }
            .shadow(radius: 3)

            if isSelected {
                Text(match.formattedPrice)
                    .font(.caption2)
                    .fontWeight(.bold)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.ultraThinMaterial)
                    .clipShape(Capsule())
            }
        }
        .animation(.spring(duration: 0.3), value: isSelected)
    }
}

// MARK: - Match Preview Card

struct MatchPreviewCard: View {
    let match: Match

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.green.opacity(0.15))
                    .frame(width: 56, height: 56)
                Image(systemName: "building.2")
                    .font(.title2)
                    .foregroundStyle(.green)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(match.gym.name)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)

                HStack(spacing: 12) {
                    Label(match.formattedDate, systemImage: "calendar")
                    Label(match.formattedTimeRange, systemImage: "clock")
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 12) {
                    Label(match.formattedPrice, systemImage: "dollarsign.circle")
                    Label("\(match.totalPlayerCount)/\(match.maxPlayers) 人", systemImage: "person.2")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding()
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
}

// MARK: - 收藏按鈕

struct FavoriteButton: View {
    let gym: Gym
    private let favoriteService = FavoriteGymService.shared

    var body: some View {
        Button {
            withAnimation(.spring(duration: 0.3)) {
                favoriteService.toggleFavorite(gym)
            }
        } label: {
            Image(systemName: favoriteService.isFavorite(gym) ? "heart.fill" : "heart")
                .font(.title3)
                .foregroundStyle(favoriteService.isFavorite(gym) ? .red : .secondary)
                .padding(10)
                .background(.regularMaterial)
                .clipShape(Circle())
                .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact(flexibility: .soft), trigger: favoriteService.isFavorite(gym))
    }
}

#Preview {
    MapExploreView()
        .environment(MatchViewModel())
        .environment(AuthViewModel())
}
