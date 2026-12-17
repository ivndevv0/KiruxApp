from pathlib import Path

manifest = Path("android/app/src/main/AndroidManifest.xml")
text = manifest.read_text(encoding="utf-8")
required = [
    "android.permission.INTERNET",
    "android.permission.REQUEST_INSTALL_PACKAGES",
]
missing = [
    f'    <uses-permission android:name="{perm}"/>'
    for perm in required
    if perm not in text
]
if missing:
    anchor = "<application"
    if anchor not in text:
        raise SystemExit("Could not find <application tag in AndroidManifest.xml")
    block = "\n".join(missing) + "\n    "
    text = text.replace(anchor, block + anchor, 1)

if "androidx.core.content.FileProvider" not in text:
    provider_xml = (
        '\n        <provider\n'
        '            android:name="androidx.core.content.FileProvider"\n'
        '            android:authorities="${applicationId}.fileprovider"\n'
        '            android:exported="false"\n'
        '            android:grantUriPermissions="true">\n'
        '            <meta-data\n'
        '                android:name="android.support.FILE_PROVIDER_PATHS"\n'
        '                android:resource="@xml/kirux_file_paths" />\n'
        '        </provider>\n'
        '    </application>'
    )
    text = text.replace("</application>", provider_xml, 1)

manifest.write_text(text, encoding="utf-8")

xml_dir = Path("android/app/src/main/res/xml")
xml_dir.mkdir(parents=True, exist_ok=True)
(xml_dir / "kirux_file_paths.xml").write_text(
    '<?xml version="1.0" encoding="utf-8"?>\n'
    '<paths>\n'
    '    <cache-path name="cache" path="." />\n'
    '    <external-cache-path name="ext_cache" path="." />\n'
    '    <files-path name="files" path="." />\n'
    '    <external-files-path name="ext_files" path="." />\n'
    '    <external-path name="external" path="." />\n'
    '    <root-path name="root" path="." />\n'
    '</paths>\n',
    encoding="utf-8",
)

kt_files = list(Path("android/app/src/main/kotlin").rglob("MainActivity.kt"))
if not kt_files:
    raise SystemExit("Could not find MainActivity.kt")
main_kt = kt_files[0]
pkg_line = next(
    (
        ln.strip()
        for ln in main_kt.read_text(encoding="utf-8").splitlines()
        if ln.strip().startswith("package ")
    ),
    "package com.kirux",
)

main_kt.write_text(
    f"""{pkg_line}

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {{
    private val updateChannel = "kirux/updates"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updateChannel)
            .setMethodCallHandler {{ call, result ->
                when (call.method.lowercase()) {{
                    "installapk" -> {{
                        val rawPath = call.argument<String>("apkPath") ?: call.argument<String>("path")
                        if (rawPath.isNullOrBlank()) {{
                            result.error("INVALID_PATH", "Ruta del APK vacía", null)
                            return@setMethodCallHandler
                        }}
                        try {{
                            val cleaned = rawPath.removePrefix("file://").trim()
                            var file = File(cleaned)
                            if (!file.exists() || file.length() == 0L) {{
                                val fallbackDir = File(filesDir, "updates")
                                val latest = fallbackDir.listFiles()
                                    ?.filter {{ it.isFile && it.name.endsWith(".apk", ignoreCase = true) && it.length() > 0L }}
                                    ?.maxByOrNull {{ it.lastModified() }}
                                if (latest != null) {{
                                    file = latest
                                }}
                            }}
                            if (!file.exists() || file.length() == 0L) {{
                                result.error("NOT_FOUND", "No se encontró el archivo APK en $cleaned", null)
                                return@setMethodCallHandler
                            }}
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                                !packageManager.canRequestPackageInstalls()
                            ) {{
                                val settingsIntent = Intent(
                                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:$packageName")
                                ).apply {{
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }}
                                startActivity(settingsIntent)
                                result.success("needs_permission")
                                return@setMethodCallHandler
                            }}
                            val uri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                file
                            )
                            val installIntent = Intent(Intent.ACTION_VIEW).apply {{
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP)
                            }}
                            startActivity(installIntent)
                            result.success("launched")
                        }} catch (e: Exception) {{
                            result.error("INSTALL_ERROR", e.message ?: "Error al instalar APK", null)
                        }}
                    }}
                    else -> result.notImplemented()
                }}
            }}
    }}
}}
""",
    encoding="utf-8",
)
print("Configured AndroidManifest.xml, kirux_file_paths.xml, and MainActivity.kt")
