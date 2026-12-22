import SwiftUI
import UniformTypeIdentifiers

private struct GarageVehicle: Identifiable, Codable {
    var id = UUID()
    var name: String
    var notes: String
}

private struct VehicleDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data()) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct ContentView: View {
    @State private var vehicles: [GarageVehicle] = []
    @State private var importedFiles: [URL] = []
    @State private var showingImporter = false
    @State private var showingAddVehicle = false
    @State private var newVehicleName = ""
    @State private var newVehicleNotes = ""
    @State private var status = "Your files stay on this device."

    private var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private var garageURL: URL { documentsURL.appendingPathComponent("garage-vehicles.json") }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Garage Mobile").font(.largeTitle.bold())
                        Text("An independent, community-made mobile companion.")
                            .foregroundStyle(.secondary)
                        Label("Vehicle notes and save-file storage", systemImage: "car.side")
                            .font(.subheadline)
                    }
                    .padding(.vertical, 8)
                }

                Section("My garage") {
                    if vehicles.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Label("No vehicles yet", systemImage: "car")
                                .font(.headline)
                            Text("Add vehicle names and notes to organize your garage.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 8)
                    } else {
                        ForEach(vehicles) { vehicle in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(vehicle.name).font(.headline)
                                if !vehicle.notes.isEmpty {
                                    Text(vehicle.notes).font(.subheadline).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .onDelete(perform: deleteVehicles)
                    }
                    Button {
                        showingAddVehicle = true
                    } label: {
                        Label("Add vehicle", systemImage: "plus")
                    }
                }

                Section("Save files") {
                    Button {
                        showingImporter = true
                    } label: {
                        Label("Import files", systemImage: "square.and.arrow.down")
                    }
                    if importedFiles.isEmpty {
                        Text("No files imported").foregroundStyle(.secondary)
                    } else {
                        ForEach(importedFiles, id: \.absoluteString) { url in
                            HStack {
                                Image(systemName: "doc")
                                Text(url.lastPathComponent).lineLimit(1)
                                Spacer()
                                ShareLink(item: url) {
                                    Image(systemName: "square.and.arrow.up")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                    }
                }

                Section("Status") {
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                    Text("This initial iOS build stores and exports files without decoding or changing GTA save data.")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("Credits and licence") {
                    Text("Based on Save Garage by NotHGM (https://github.com/NotHGM/save-garage)")
                    Text("Garage Mobile is a modified, unofficial project. NotHGM does not make, check, or support this version.")
                    Text("Distributed under GPL-3.0. See the repository NOTICE and LICENSE files.")
                }
            }
            .navigationTitle("Garage")
            .toolbar { EditButton() }
            .fileImporter(isPresented: $showingImporter, allowedContentTypes: [.data, .item], allowsMultipleSelection: true, onCompletion: handleImport)
            .sheet(isPresented: $showingAddVehicle) {
                NavigationStack {
                    Form {
                        TextField("Vehicle name", text: $newVehicleName)
                        TextField("Notes (optional)", text: $newVehicleNotes, axis: .vertical)
                    }
                    .navigationTitle("Add vehicle")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showingAddVehicle = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") { addVehicle() }.disabled(newVehicleName.trimmingCharacters(in: .whitespaces).isEmpty)
                        }
                    }
                }
                .presentationDetents([.medium])
            }
            .onAppear(perform: loadState)
        }
    }

    private func loadState() {
        do {
            if let data = try? Data(contentsOf: garageURL) {
                vehicles = try JSONDecoder().decode([GarageVehicle].self, from: data)
            }
            let folder = documentsURL.appendingPathComponent("Imported Saves", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            importedFiles = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        } catch {
            status = "Could not load local garage data: \(error.localizedDescription)"
        }
    }

    private func persistVehicles() {
        do {
            let data = try JSONEncoder().encode(vehicles)
            try data.write(to: garageURL, options: .atomic)
        } catch {
            status = "Could not save garage list: \(error.localizedDescription)"
        }
    }

    private func addVehicle() {
        let name = newVehicleName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        vehicles.append(GarageVehicle(name: name, notes: newVehicleNotes))
        persistVehicles()
        newVehicleName = ""
        newVehicleNotes = ""
        showingAddVehicle = false
    }

    private func deleteVehicles(at offsets: IndexSet) {
        vehicles.remove(atOffsets: offsets)
        persistVehicles()
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            status = "Import failed: \(error.localizedDescription)"
        case .success(let urls):
            let folder = documentsURL.appendingPathComponent("Imported Saves", isDirectory: true)
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                for source in urls {
                    let accessed = source.startAccessingSecurityScopedResource()
                    defer { if accessed { source.stopAccessingSecurityScopedResource() } }
                    let destination = folder.appendingPathComponent(source.lastPathComponent)
                    let finalURL = uniqueDestination(for: destination)
                    try FileManager.default.copyItem(at: source, to: finalURL)
                }
                importedFiles = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
                status = "Imported \(urls.count) file(s). Originals were not changed."
            } catch {
                status = "Could not copy selected file: \(error.localizedDescription)"
            }
        }
    }

    private func uniqueDestination(for url: URL) -> URL {
        guard FileManager.default.fileExists(atPath: url.path) else { return url }
        let stem = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var index = 2
        while true {
            let name = ext.isEmpty ? "\(stem) \(index)" : "\(stem) \(index).\(ext)"
            let candidate = url.deletingLastPathComponent().appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: candidate.path) { return candidate }
            index += 1
        }
    }
}
