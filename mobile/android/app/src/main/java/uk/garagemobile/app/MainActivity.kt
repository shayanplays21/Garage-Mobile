package uk.garagemobile.app

import android.app.Activity
import android.os.Bundle
import android.webkit.JavascriptInterface
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.Toast
import java.io.File
import java.util.Base64

/**
 * Native shell foundation. The embedded Python engine is not wired in yet;
 * this screen deliberately reports that instead of pretending the editor works.
 */
class MainActivity : Activity() {
    private lateinit var web: WebView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        web = WebView(this)
        web.settings.javaScriptEnabled = true
        web.settings.domStorageEnabled = true
        web.webViewClient = WebViewClient()
        web.webChromeClient = WebChromeClient()
        web.addJavascriptInterface(SaveGarageAndroid(), "SaveGarageAndroid")
        setContentView(web)
        showEngineNotInstalled()
    }

    private fun showEngineNotInstalled() {
        val html = """
            <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
            <style>
              body{margin:0;background:#10131a;color:#f3f5f8;font:16px system-ui;padding:28px}
              main{max-width:560px;margin:12vh auto}h1{font-size:28px}
              p{color:#b9c1cf;line-height:1.55}.tag{color:#f0c36a;font-weight:700}
            </style></head><body><main>
              <div class="tag">EXPERIMENTAL MOBILE BUILD</div>
              <h1>Garage Mobile</h1>
              <p>The Android app shell is installed, but the Save Garage Python engine has not been bundled yet.</p>
              <p>This build is a development foundation, not a working save editor. The next step is integrating the engine and its dependencies, then connecting this screen to the local service.</p>
            </main></body></html>
        """.trimIndent()
        web.loadDataWithBaseURL(null, html, "text/html", "UTF-8", null)
    }

    inner class SaveGarageAndroid {
        @JavascriptInterface
        fun saveBase64(name: String, mime: String, data: String) {
            try {
                val safeName = File(name).name.ifBlank { "export.bin" }
                val bytes = Base64.getDecoder().decode(data)
                val dir = getExternalFilesDir("exports") ?: filesDir
                File(dir, safeName).writeBytes(bytes)
                runOnUiThread { Toast.makeText(this@MainActivity, "Saved $safeName to app exports", Toast.LENGTH_LONG).show() }
            } catch (_: Exception) {
                saveFailed(name)
            }
        }

        @JavascriptInterface
        fun download(path: String, name: String) {
            runOnUiThread {
                Toast.makeText(this@MainActivity, "Engine download is not connected yet", Toast.LENGTH_SHORT).show()
            }
        }

        @JavascriptInterface
        fun saveFailed(name: String) {
            runOnUiThread {
                Toast.makeText(this@MainActivity, "Could not save $name", Toast.LENGTH_SHORT).show()
            }
        }
    }

    override fun onDestroy() {
        web.removeJavascriptInterface("SaveGarageAndroid")
        web.destroy()
        super.onDestroy()
    }
}
