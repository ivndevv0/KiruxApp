from pathlib import Path

path = Path("android/app/build.gradle.kts")
text = path.read_text()

if "signingConfigs {" not in text:
    injection = (
        "android {\n"
        "    signingConfigs {\n"
        "        create(\"release\") {\n"
        "            val kp = java.util.Properties()\n"
        "            val kf = rootProject.file(\"key.properties\")\n"
        "            if (kf.exists()) kp.load(kf.inputStream())\n"
        "            keyAlias = kp.getProperty(\"keyAlias\")\n"
        "            keyPassword = kp.getProperty(\"keyPassword\")\n"
        "            storeFile = kp.getProperty(\"storeFile\")?.let { file(it) }\n"
        "            storePassword = kp.getProperty(\"storePassword\")\n"
        "        }\n"
        "    }\n"
    )
    text = text.replace("android {\n", injection, 1)

replaced = text.replace(
    'signingConfig = signingConfigs.getByName("debug")',
    'signingConfig = signingConfigs.getByName("release")',
    1,
)
if replaced == text:
    # try alternate
    replaced = text.replace(
        'signingConfig = signingConfigs.debug',
        'signingConfig = signingConfigs.release',
        1,
    )
text = replaced

path.write_text(text)
print("done")
