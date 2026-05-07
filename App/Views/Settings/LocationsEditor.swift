import SwiftUI
import SwiftData
import MapKit
import CoreLocation

struct LocationsEditor: View {
    var body: some View {
        LocationsEditorContent()
            .navigationTitle("Locations")
            .toolbar { EditButton() }
    }
}

struct LocationsEditorContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \SavedLocation.name) private var locations: [SavedLocation]
    @State private var addingLocation = false
    @State private var pendingDeleteOffsets: IndexSet?

    /// CLLocationManager allows up to 20 monitored regions per app. Enforce here so the user can't define more
    /// saved locations than the system will actually monitor.
    static let regionLimit = 20

    var body: some View {
        List {
            Section {
                Text("When you arrive at a saved location, the Presence widget swaps to one of that location's prompts.")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }

            Section("Saved locations") {
                if locations.isEmpty {
                    Text("None yet.")
                        .foregroundStyle(.secondary)
                }
                ForEach(locations) { loc in
                    // Closure-form NavigationLink: avoids the iOS bug where value-based links inside a List
                    // sometimes don't render the destination until the user navigates back and forward.
                    NavigationLink {
                        LocationDetail(location: loc)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(loc.name)
                            Text("\(loc.prompts.count) prompt\(loc.prompts.count == 1 ? "" : "s") • \(Int(loc.radiusMeters))m radius")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                }
                .onDelete { offsets in pendingDeleteOffsets = offsets }
            }

            Section {
                Button {
                    addingLocation = true
                } label: {
                    Label("Add location", systemImage: "plus")
                }
                .disabled(locations.count >= Self.regionLimit)

                if locations.count >= Self.regionLimit {
                    Text("iOS limits this app to monitoring 20 regions. Remove one before adding another.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .sheet(isPresented: $addingLocation) {
            AddLocationSheet()
        }
        .alert("Delete location?",
               isPresented: Binding(get: { pendingDeleteOffsets != nil },
                                    set: { if !$0 { pendingDeleteOffsets = nil } }),
               presenting: pendingDeleteOffsets) { offsets in
            Button("Delete", role: .destructive) { performDelete(offsets) }
            Button("Cancel", role: .cancel) { }
        } message: { offsets in
            if let i = offsets.first {
                let count = locations[i].prompts.count
                if count > 0 {
                    Text("Also removes \(count) prompt\(count == 1 ? "" : "s") at this location.")
                } else {
                    Text("This location will stop being monitored.")
                }
            }
        }
    }

    private func performDelete(_ offsets: IndexSet) {
        for i in offsets { context.delete(locations[i]) }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }
}

// MARK: - Shared form fields used by both Add and Edit screens

/// The common controls for naming/locating a saved place. Address geocoding, map pin, "use current location",
/// radius slider. Wraps all the boilerplate so AddLocationSheet and LocationDetail don't duplicate it.
struct LocationFormFields: View {
    @Binding var name: String
    @Binding var pinCoordinate: CLLocationCoordinate2D?
    @Binding var cameraPosition: MapCameraPosition
    @Binding var radius: Double

    @State private var addressDraft: String = ""
    @State private var isSearching: Bool = false
    @StateObject private var locationFetcher = OneShotLocationFetcher()

    var body: some View {
        Group {
            Section("Name") {
                TextField("Gym, Office, Home, …", text: $name)
            }

            Section("Address") {
                HStack {
                    TextField("e.g. 123 Main St, San Francisco, CA", text: $addressDraft)
                        .textInputAutocapitalization(.words)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { Task { await searchAddress() } }
                    if isSearching {
                        ProgressView()
                    } else {
                        Button("Search") { Task { await searchAddress() } }
                            .disabled(addressDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }

            Section("Pin location") {
                MapPicker(cameraPosition: $cameraPosition, pinCoordinate: $pinCoordinate)
                    .frame(height: 240)
                    .listRowInsets(EdgeInsets())
                Button {
                    locationFetcher.requestOnce { coord in
                        pinCoordinate = coord
                        cameraPosition = .region(MKCoordinateRegion(center: coord,
                                                                    latitudinalMeters: 400,
                                                                    longitudinalMeters: 400))
                    }
                } label: {
                    Label("Use current location", systemImage: "location.fill")
                }
            }

            Section("Radius") {
                HStack {
                    Slider(value: $radius, in: 100...2000, step: 50)
                    Text("\(Int(radius))m")
                        .monospacedDigit()
                        .frame(width: 64, alignment: .trailing)
                }
                Text("Bigger radii trigger sooner but bleed into neighboring places. Precision isn't important.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func searchAddress() async {
        let query = addressDraft.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return }
        isSearching = true
        defer { isSearching = false }
        let geocoder = CLGeocoder()
        do {
            let placemarks = try await geocoder.geocodeAddressString(query)
            if let coord = placemarks.first?.location?.coordinate {
                pinCoordinate = coord
                cameraPosition = .region(MKCoordinateRegion(center: coord,
                                                            latitudinalMeters: 400,
                                                            longitudinalMeters: 400))
            }
        } catch {
            // Silent — failed lookups leave the existing pin alone. User can map-tap or try a different query.
        }
    }
}

// MARK: - Add location sheet

private struct AddLocationSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var name: String = ""
    @State private var cameraPosition: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var pinCoordinate: CLLocationCoordinate2D?
    @State private var radius: Double = 500

    var body: some View {
        NavigationStack {
            Form {
                LocationFormFields(name: $name,
                                   pinCoordinate: $pinCoordinate,
                                   cameraPosition: $cameraPosition,
                                   radius: $radius)
            }
            .navigationTitle("New location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && pinCoordinate != nil
    }

    private func save() {
        guard let coord = pinCoordinate else { return }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let loc = SavedLocation(name: trimmed,
                                latitude: coord.latitude,
                                longitude: coord.longitude,
                                radiusMeters: radius)
        context.insert(loc)
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        dismiss()
    }
}

private struct MapPicker: View {
    @Binding var cameraPosition: MapCameraPosition
    @Binding var pinCoordinate: CLLocationCoordinate2D?

    var body: some View {
        MapReader { proxy in
            Map(position: $cameraPosition) {
                if let coord = pinCoordinate {
                    Marker("", coordinate: coord)
                }
            }
            .onTapGesture { screenPoint in
                if let coord = proxy.convert(screenPoint, from: .local) {
                    pinCoordinate = coord
                }
            }
        }
    }
}

// MARK: - Location detail (per-location prompts editor + editable coords)

private struct LocationDetail: View {
    @Environment(\.modelContext) private var context
    @Bindable var location: SavedLocation
    @State private var draft: String = ""

    @State private var pinCoordinate: CLLocationCoordinate2D?
    @State private var cameraPosition: MapCameraPosition = .automatic
    @State private var nameDraft: String = ""
    @State private var radiusDraft: Double = 100
    @State private var didLoadInitialState: Bool = false
    @State private var editingPrompt: LocationPrompt?
    @State private var pendingDeletePromptOffsets: IndexSet?

    var body: some View {
        Form {
            LocationFormFields(name: $nameDraft,
                               pinCoordinate: $pinCoordinate,
                               cameraPosition: $cameraPosition,
                               radius: $radiusDraft)

            Section("Add prompt") {
                TextField("e.g. You came here for a reason. Get to it.", text: $draft, axis: .vertical)
                    .lineLimit(2...4)
                Button {
                    addPrompt()
                } label: {
                    Label("Add prompt", systemImage: "plus")
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }

            Section {
                ForEach(location.prompts.sorted { $0.sortOrder < $1.sortOrder }) { p in
                    Button { editingPrompt = p } label: {
                        Text(p.text)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                }
                .onDelete { offsets in pendingDeletePromptOffsets = offsets }
            } header: {
                HStack {
                    Text("\(location.prompts.count) prompt\(location.prompts.count == 1 ? "" : "s")")
                    Spacer()
                    if location.prompts.count < 3 {
                        Text("Aim for 3–5")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle(location.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .onAppear(perform: loadFromModel)
        .onChange(of: nameDraft) { _, new in commitNameIfChanged(new) }
        .onChange(of: pinCoordinate?.latitude) { _, _ in commitCoordIfChanged() }
        .onChange(of: pinCoordinate?.longitude) { _, _ in commitCoordIfChanged() }
        .onChange(of: radiusDraft) { _, _ in commitRadiusIfChanged() }
        .sheet(item: $editingPrompt) { prompt in
            PromptEditorSheet(prompt: prompt)
        }
        .alert("Delete prompt?",
               isPresented: Binding(get: { pendingDeletePromptOffsets != nil },
                                    set: { if !$0 { pendingDeletePromptOffsets = nil } }),
               presenting: pendingDeletePromptOffsets) { offsets in
            Button("Delete", role: .destructive) { performDeletePrompt(offsets) }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func loadFromModel() {
        guard !didLoadInitialState else { return }
        didLoadInitialState = true
        nameDraft = location.name
        radiusDraft = location.radiusMeters
        let coord = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
        pinCoordinate = coord
        cameraPosition = .region(MKCoordinateRegion(center: coord,
                                                    latitudinalMeters: 400,
                                                    longitudinalMeters: 400))
    }

    private func commitNameIfChanged(_ new: String) {
        let trimmed = new.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed != location.name else { return }
        location.name = trimmed
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func commitCoordIfChanged() {
        guard let coord = pinCoordinate else { return }
        if coord.latitude == location.latitude && coord.longitude == location.longitude { return }
        location.latitude = coord.latitude
        location.longitude = coord.longitude
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func commitRadiusIfChanged() {
        if radiusDraft == location.radiusMeters { return }
        location.radiusMeters = radiusDraft
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func addPrompt() {
        let trimmed = draft.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let next = (location.prompts.map(\.sortOrder).max() ?? -1) + 1
        let p = LocationPrompt(text: trimmed, location: location, sortOrder: next)
        context.insert(p)
        try? context.save()
        draft = ""
        SnapshotRecomputer.recompute(in: context)
    }

    private func performDeletePrompt(_ offsets: IndexSet) {
        let sorted = location.prompts.sorted { $0.sortOrder < $1.sortOrder }
        for i in offsets { context.delete(sorted[i]) }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }
}

// MARK: - One-shot location fetcher

final class OneShotLocationFetcher: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var completion: ((CLLocationCoordinate2D) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func requestOnce(_ completion: @escaping (CLLocationCoordinate2D) -> Void) {
        self.completion = completion
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            self.completion = nil
        default:
            manager.requestLocation()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus == .authorizedWhenInUse || manager.authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if let loc = locations.last {
            completion?(loc.coordinate)
            completion = nil
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        completion = nil
    }
}
