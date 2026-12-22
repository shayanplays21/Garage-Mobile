import Foundation
import Python

/// Starts the upstream Save Garage engine in-process. iOS does not permit
/// launching a child Python executable; upstream's SAVEGARAGE_INPROC mode
/// runs its worker tools as threads instead.
enum PythonEngine {
    private static let lock = NSLock()
    private static var started = false

    static func start() {
        lock.lock()
        defer { lock.unlock() }
        guard !started else { return }
        started = true

        DispatchQueue.global(qos: .userInitiated).async {
            let resources = Bundle.main.resourceURL!
            let pythonHome = resources.appendingPathComponent("python", isDirectory: true)
            let appRoot = resources.appendingPathComponent("app", isDirectory: true)
            let engine = appRoot.appendingPathComponent("engine", isDirectory: true)
            let vendor = appRoot.appendingPathComponent("vendor", isDirectory: true)
            let sitePackages = appRoot.appendingPathComponent("site-packages", isDirectory: true)
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let data = documents.appendingPathComponent("SaveGarage", isDirectory: true)

            do {
                try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            } catch {
                NSLog("Save Garage: cannot create data folder: %@", error.localizedDescription)
                return
            }

            setenv("PYTHONHOME", pythonHome.path, 1)
            setenv("PYTHONPATH", [
                pythonHome.appendingPathComponent("lib/python3.13").path,
                pythonHome.appendingPathComponent("lib/python3.13/lib-dynload").path,
                appRoot.path, engine.path, vendor.path, sitePackages.path
            ].joined(separator: ":"), 1)
            setenv("SAVEGARAGE_DATA", data.path, 1)
            setenv("SAVEGARAGE_PORT", "7283", 1)
            setenv("SAVEGARAGE_INPROC", "1", 1)
            setenv("SAVEGARAGE_NETIFS", "1", 1)
            setenv("SAVEGARAGE_HTTP", "python", 1)
            setenv("SAVEGARAGE_NO_BROWSER", "1", 1)

            Py_Initialize()
            let source = """
            import os, sys
            sys.path[:0] = [r'\(vendor.path)', r'\(engine.path)', r'\(sitePackages.path)']
            os.chdir(r'\(appRoot.path)')
            import app
            app.main()
            """
            let result = source.withCString { PyRun_SimpleString($0) }
            if result != 0 {
                NSLog("Save Garage: Python engine stopped with code %d", result)
            }
        }
    }
}
