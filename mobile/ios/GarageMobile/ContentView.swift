import SwiftUI
import UniformTypeIdentifiers

private struct SharedGarage: Codable {
    var format = "save-garage-vehicles"
    var version = 1
    var vehicles: [SharedVehicle]
}

private struct SharedVehicle: Codable, Identifiable {
    var id: String { model + ":" + (plate ?? "") + ":" + (label ?? "") }
    var model: String
    var spec: String?
    var preset: String
    var name: [String]
    var plate: String
    var words: [String]
    var rows: [SharedVehicleRow]
    var label: String?
    var note: String?
}

private struct SharedVehicleRow: Codable {
    var item: String
    var slot: String
    var equipped: Bool
    var quantity: Int

    init(from decoder: Decoder) throws {
        var values = try decoder.unkeyedContainer()
        item = try values.decode(String.self)
        slot = try values.decode(String.self)
        equipped = try values.decode(Bool.self)
        quantity = try values.decode(Int.self)
        guard values.isAtEnd else {
            throw DecodingError.dataCorruptedError(in: values, debugDescription: "A vehicle row must contain exactly four values.")
        }
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.unkeyedContainer()
        try values.encode(item)
        try values.encode(slot)
        try values.encode(equipped)
        try values.encode(quantity)
    }
}

struct ContentView: View {
    @State private var vehicles: [SharedVehicle] = []
    @State private var showingImporter = false
    @State private var selectedVehicle: Int?
    @State private var exportedURL: URL?
    @State private var status = "Import a .sgvehicle.json file exported by Save Garage."
    @State private var showingShare = false

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var stateURL: URL { documentsURL.appendingPathComponent("garage-mobile-state.json") }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Garage Mobile").font(.largeTitle.bold())
                        Text("Vehicle share manager").foregroundStyle(.secondary)
                        Label("Works with Save Garage vehicle share files", systemImage: "car.side")
                            .font(.subheadline)
                    }.padding(.vertical, 8)
                }

                Section("Your garage · \(vehicles.count)/40") {
                    if vehicles.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("No shared vehicles", systemImage: "car.garage").font(.headline)
                            Text("Import a .sgvehicle.json garage file to view and organize its cars.")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }.padding(.vertical, 8)
                    } else {
                        ForEach(vehicles.indices, id: \.self) { index in
                            Button {
                                selectedVehicle = index
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "car.side.fill")
                                        .font(.title2).frame(width: 34)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(vehicles[index].label?.isEmpty == false ? vehicles[index].label! : "Vehicle \(index + 1)")
                                            .font(.headline).foregroundStyle(.primary)
                                        Text("Model \(vehicles[index].model.uppercased()) · \(vehicles[index].rows.count) part rows")
                                            .font(.caption).foregroundStyle(.secondary)
                                        if let note = vehicles[index].note, !note.isEmpty {
                                            Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }
                            }
                        }
                        .onDelete(perform: deleteVehicles)
                    }
                }

                Section("Import and export") {
                    Button { showingImporter = true } label: {
                        Label("Import vehicle garage", systemImage: "square.and.arrow.down")
                    }
                    .disabled(vehicles.count >= 40)
                    Button(action: exportGarage) {
                        Label("Export .sgvehicle.json", systemImage: "square.and.arrow.up")
                    }
                    .disabled(vehicles.isEmpty)
                    if let exportedURL {
                        ShareLink(item: exportedURL) {
                            Label("Share exported garage file", systemImage: "square.and.arrow.up.on.square")
                        }
                    }
                }

                Section("Status") {
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                    Text("This app edits vehicle-share files. It does not decrypt, open, or rewrite a console save directly.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Credits and licence") {
                    Text("Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage)")
                    Text("Garage Mobile is modified and unofficial. NotHGM does not make, check, or support this version.")
                    Text("GPL-3.0. Keep the repository LICENSE and NOTICE with distributions.")
                }
            }
            .navigationTitle("Garage")
            .toolbar { EditButton() }
            .fileImporter(isPresented: $showingImporter,
                          allowedContentTypes: [.json, .data],
                          allowsMultipleSelection: false,
                          onCompletion: importGarage)
            .sheet(item: Binding(
                get: { selectedVehicle.map { VehicleSelection(index: $0) } },
                set: { selectedVehicle = $0?.index }
            )) { selection in
                VehicleEditor(vehicle: vehicles[selection.index]) { label, note in
                    guard vehicles.indices.contains(selection.index) else { return }
                    vehicles[selection.index].label = label
                    vehicles[selection.index].note = note
                    persist()
                }
            }
            .onAppear(perform: loadState)
        }
    }

    private func importGarage(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            status = "Import failed: \(error.localizedDescription)"
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            do {
                let data = try Data(contentsOf: url)
                let imported = try decodeAndValidate(data)
                guard vehicles.count + imported.vehicles.count <= 40 else {
                    throw GarageFileError.invalid("A garage can contain at most 40 vehicles.")
                }
                vehicles.append(contentsOf: imported.vehicles)
                persist()
                status = "Imported \(imported.vehicles.count) vehicle(s) successfully."
            } catch {
                status = "Could not import: \(error.localizedDescription)"
            }
        }
    }

    private func decodeAndValidate(_ data: Data) throws -> SharedGarage {
        guard data.count <= 1_000_000 else { throw GarageFileError.invalid("File is larger than 1 MB.") }
        let raw = try JSONSerialization.jsonObject(with: data)
        guard let root = raw as? [String: Any],
              Set(root.keys) == Set(["format", "version", "vehicles"]),
              root["format"] as? String == "save-garage-vehicles",
              (root["version"] as? NSNumber)?.intValue == 1,
              let entries = root["vehicles"] as? [[String: Any]],
              !entries.isEmpty, entries.count <= 40 else {
            throw GarageFileError.invalid("This is not a supported Save Garage vehicle file.")
        }
        let allowed = Set(["model", "spec", "preset", "name", "plate", "words", "rows", "label", "note"])
        for entry in entries {
            guard Set(entry.keys).isSubset(of: allowed),
                  let model = entry["model"] as? String, isHash(model),
                  let preset = entry["preset"] as? String, isHash(preset),
                  let name = entry["name"] as? [String], name.count == 2, name.allSatisfy(isHash),
                  let plate = entry["plate"] as? String, plate.count == 8,
                  let words = entry["words"] as? [String], words.count <= 1024, words.allSatisfy(isHash),
                  let rows = entry["rows"] as? [[Any]], rows.count <= 256 else {
                throw GarageFileError.invalid("A vehicle entry has missing or invalid fields.")
            }
            if let spec = entry["spec"] as? String, spec != "police" {
                throw GarageFileError.invalid("Unsupported vehicle specification.")
            }
            for row in rows {
                guard row.count == 4, let item = row[0] as? String, isHash(item),
                      let slot = row[1] as? String, isHash(slot),
                      row[2] is NSNumber, let quantity = row[3] as? Int, quantity > 0 else {
                    throw GarageFileError.invalid("A vehicle contains an invalid parts row.")
                }
            }
            for key in ["label", "note"] {
                if let value = entry[key] as? String {
                    guard value.count <= 100, !value.contains("<"), !value.contains(">"),
                          value.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else {
                        throw GarageFileError.invalid("Vehicle labels and notes must be plain text of at most 100 characters.")
                    }
                }
            }
        }
        let decoded = try JSONDecoder().decode(SharedGarage.self, from: data)
        return decoded
    }

    private func isHash(_ value: String) -> Bool {
        value.range(of: "^[0-9a-fA-F]{8}$", options: .regularExpression) != nil
    }

    private func exportGarage() {
        do {
            var output = SharedGarage(vehicles: vehicles)
            output.format = "save-garage-vehicles"
            output.version = 1
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(output)
            _ = try decodeAndValidate(data)
            let url = documentsURL.appendingPathComponent("Garage-Mobile.sgvehicle.json")
            try data.write(to: url, options: .atomic)
            exportedURL = url
            status = "Export ready. Share the file with Save Garage to import the vehicles."
        } catch {
            status = "Export failed: \(error.localizedDescription)"
        }
    }

    private func persist() {
        do {
            let data = try JSONEncoder().encode(SharedGarage(vehicles: vehicles))
            try data.write(to: stateURL, options: .atomic)
        } catch {
            status = "Could not save local garage: \(error.localizedDescription)"
        }
    }

    private func loadState() {
        guard let data = try? Data(contentsOf: stateURL) else { return }
        do {
            vehicles = try decodeAndValidate(data).vehicles
        } catch {
            status = "Saved local garage could not be loaded: \(error.localizedDescription)"
        }
    }

    private func deleteVehicles(at offsets: IndexSet) {
        vehicles.remove(atOffsets: offsets)
        persist()
        exportedURL = nil
    }
}

private struct VehicleSelection: Identifiable {
    let index: Int
    var id: Int { index }
}

private enum GarageFileError: LocalizedError {
    case invalid(String)
    var errorDescription: String? {
        if case .invalid(let message) = self { return message }
        return "Invalid vehicle file."
    }
}

private struct VehicleEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var note: String
    let vehicle: SharedVehicle
    let onSave: (String, String) -> Void

    init(vehicle: SharedVehicle, onSave: @escaping (String, String) -> Void) {
        self.vehicle = vehicle
        self.onSave = onSave
        _label = State(initialValue: vehicle.label ?? "")
        _note = State(initialValue: vehicle.note ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Vehicle") {
                    LabeledContent("Model hash", value: vehicle.model.uppercased())
                    LabeledContent("Plate", value: vehicle.plate)
                    LabeledContent("Preset", value: vehicle.preset.uppercased())
                    LabeledContent("Part words", value: "\(vehicle.words.count)")
                    LabeledContent("Part rows", value: "\(vehicle.rows.count)")
                }
                Section("Your details") {
                    TextField("Vehicle label", text: $label)
                        .onChange(of: label) { value in if value.count > 100 { label = String(value.prefix(100)) } }
                    TextField("Notes", text: $note, axis: .vertical)
                        .lineLimit(3...6)
                        .onChange(of: note) { value in if value.count > 100 { note = String(value.prefix(100)) } }
                }
                Section {
                    Text("Labels and notes are descriptive metadata. Vehicle part data is preserved unchanged.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Vehicle details")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(label.trimmingCharacters(in: .whitespacesAndNewlines),
                               note.trimmingCharacters(in: .whitespacesAndNewlines))
                        dismiss()
                    }
                }
            }
        }
    }
}
