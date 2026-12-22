package uk.garagemobile.app

import android.app.Activity
import android.content.ContentValues
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.MediaStore
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.Base64
import kotlin.concurrent.thread

class MainActivity : Activity() {
    private lateinit var web: WebView
    private var multicastLock: WifiManager.MulticastLock? = null
    @Volatile private var engineReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.settings.allowFileAccess = false
        web.webViewClient = WebViewClient()
        web.webChromeClient = WebChromeClient()
        web.addJavascriptInterface(SaveGarageAndroid(), "SaveGarageAndroid")
        setContentView(web)
        showMessage("Starting Garage Mobile…", "Preparing the local save editor. Keep this app open while it starts.")
        acquireMulticastLock()
        startLocalEngine()
    }

    private fun acquireMulticastLock() {
        try {
            val wifi = applicationContext.getSystemService(WIFI_SERVICE) as WifiManager
            multicastLock = wifi.createMulticastLock("GarageMobileDiscovery").apply {
                setReferenceCounted(false)
                acquire()
            }
        } catch (_: Exception) { }
    }

    private fun copyAssetTree(assetPath: String, destination: File) {
        val children = assets.list(assetPath) ?: emptyArray()
        if (children.isNotEmpty()) {
            destination.mkdirs()
            for (child in children) copyAssetTree("$assetPath/$child", File(destination, child))
        } else {
            try {
                destination.parentFile?.mkdirs()
                assets.open(assetPath).use { input ->
                    destination.outputStream().use { output -> input.copyTo(output) }
                }
            } catch (_: Exception) { }
        }
    }

    private fun startLocalEngine() {
        thread(name = "garage-engine", isDaemon = true) {
            try {
                val runtime = File(filesDir, "garage-runtime")
                if (!File(runtime, "engine/main.py").isFile || !File(runtime, "ui/index.html").isFile) {
                    copyAssetTree("runtime", runtime)
                }
                if (!File(runtime, "engine/main.py").isFile) {
                    throw IllegalStateException("The engine files were not included in this APK.")
                }
                if (!Python.isStarted()) Python.start(AndroidPlatform(this))
                Python.getInstance().getModule("garage_mobile").callAttr("start", filesDir.absolutePath)
                runOnUiThread {
                    if (!isFinishing) showMessage("Garage Mobile stopped", "The local Python service exited.")
                }
            } catch (e: Exception) {
                runOnUiThread {
                    if (!isFinishing) showMessage("Couldn't start the save editor", e.message ?: e.javaClass.simpleName)
                }
            }
        }
        thread(name = "garage-ready-check", isDaemon = true) {
            val deadline = System.currentTimeMillis() + 90000
            while (System.currentTimeMillis() < deadline && !isFinishing) {
                try {
                    val connection = URL("http://127.0.0.1:7283/api/state").openConnection() as HttpURLConnection
                    connection.connectTimeout = 800
                    connection.readTimeout = 800
                    connection.connect()
                    val ok = connection.responseCode == 200
                    connection.disconnect()
                    if (ok) {
                        engineReady = true
                        runOnUiThread {
                            if (!isFinishing) web.loadUrl("http://127.0.0.1:7283/")
                        }
                        return@thread
                    }
                } catch (_: Exception) { }
                Thread.sleep(500)
            }
            if (!engineReady && !isFinishing) runOnUiThread {
                showMessage("Editor didn't start", "The local Python service did not become ready within 90 seconds. Check the Android build log for startup errors.")
            }
        }
    }

    private fun showMessage(title: String, detail: String) {
        val safeTitle = title.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        val safeDetail = detail.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        val html = """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <style>
              body{margin:0;background:#10131a;color:#f3f5f8;font:16px system-ui;padding:28px}
              main{max-width:560px;margin:12vh auto}h1{font-size:27px}
              p{color:#b9c1cf;line-height:1.6;overflow-wrap:anywhere}.tag{color:#f0c36a;font-weight:700}
            </style></head><body><main><div class="tag">GARAGE MOBILE</div>
            <h1>$safeTitle</h1><p>$safeDetail</p></main></body></html>
        """.trimIndent()
        web.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
    }

    private fun saveToDownloads(name: String, mime: String, bytes: ByteArray) {
        val safeName = File(name).name.ifBlank { "garage-export.bin" }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, safeName)
            put(MediaStore.MediaColumns.MIME_TYPE, mime.ifBlank { "application/octet-stream" })
            if (Build.VERSION.SDK_INT >= 29) {
                put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/Garage Mobile")
            }
        }
        val collection = if (Build.VERSION.SDK_INT >= 29) MediaStore.Downloads.EXTERNAL_CONTENT_URI
                         else MediaStore.Files.getContentUri("external")
        val uri = contentResolver.insert(collection, values) ?: throw IllegalStateException("Downloads storage unavailable")
        contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
            ?: throw IllegalStateException("Couldn't open the Downloads file")
        runOnUiThread { Toast.makeText(this, "Saved $safeName to Downloads/Garage Mobile", Toast.LENGTH_LONG).show() }
    }

    inner class SaveGarageAndroid {
        @JavascriptInterface
        fun saveBase64(name: String, mime: String, data: String) {
            try {
                saveToDownloads(name, mime, Base64.getDecoder().decode(data))
            } catch (_: Exception) {
                saveFailed(name)
            }
        }

        @JavascriptInterface
        fun download(path: String, name: String) {
            thread(name = "garage-download") {
                try {
                    val url = if (path.startsWith("http://") || path.startsWith("https://")) path
                              else "http://127.0.0.1:7283/" + path.trimStart('/')
                    val connection = URL(url).openConnection() as HttpURLConnection
                    connection.connectTimeout = 15000
                    connection.readTimeout = 60000
                    connection.connect()
                    if (connection.responseCode !in 200..299) throw IllegalStateException("HTTP " + connection.responseCode)
                    val bytes = connection.inputStream.use { it.readBytes() }
                    val mime = connection.contentType?.substringBefore(';') ?: "application/octet-stream"
                    connection.disconnect()
                    saveToDownloads(name, mime, bytes)
                } catch (_: Exception) {
                    saveFailed(name)
                }
            }
        }

        @JavascriptInterface
        fun saveFailed(name: String) {
            runOnUiThread { Toast.makeText(this@MainActivity, "Couldn't export $name", Toast.LENGTH_LONG).show() }
        }
    }

    override fun onDestroy() {
        web.removeJavascriptInterface("SaveGarageAndroid")
        web.destroy()
        try { multicastLock?.release() } catch (_: Exception) { }
        super.onDestroy()
    }
}
