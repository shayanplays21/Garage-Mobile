"""Android bootstrap for the bundled Save Garage engine."""
import os
import runpy
import sys
from pathlib import Path

def start(files_dir):
    root = Path(files_dir) / "garage-runtime"
    engine = root / "engine"
    vendor = root / "vendor"
    if not (engine / "main.py").is_file() or not (root / "ui" / "index.html").is_file():
        raise RuntimeError("Bundled Save Garage runtime is incomplete")
    os.environ.update({
        "SAVEGARAGE_DATA": str(Path(files_dir) / "garage-data"),
        "SAVEGARAGE_HOST": "127.0.0.1",
        "SAVEGARAGE_PORT": "7283",
        "SAVEGARAGE_NO_BROWSER": "1",
        "SAVEGARAGE_NETIFS": "1",
        "SAVEGARAGE_HTTP": "python",
        "SAVEGARAGE_INPROC": "1",
    })
    for path in (str(engine), str(engine / "workers"), str(vendor)):
        if path not in sys.path:
            sys.path.insert(0, path)
    sys.argv = [str(engine / "main.py"), "--no-browser"]
    runpy.run_path(str(engine / "main.py"), run_name="__main__")

def stop():
    try:
        import app
        server = app.SRV.get("s")
        if server is not None:
            server.shutdown()
            server.server_close()
    except Exception:
        pass
