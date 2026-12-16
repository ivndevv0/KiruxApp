from pathlib import Path

props = {}
for line in Path("android/key.properties").read_text().splitlines():
    if "=" in line:
        k, v = line.split("=", 1)
        props[k.strip()] = v.strip()

path = Path("android/app/build.gradle.kts")
text = path.read_text()

if "signingConfigs {" not in text:
    injection = (
        "android {\n"
        "    signingConfigs {\n"
        "        create(\"release\") {\n"
        '            keyAlias = "%s"\n' % props.get("keyAlias", "kirux")
        '            keyPassword = "%s"\n' % props.get("keyPassword", "")
        '            storeFile = file("%s")\n' % props.get("storeFile", "keystore.jks")
        '            storePassword = "%s"\n' % props.get("storePassword", "")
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
    replaced = text.replace(
        'signingConfig = signingConfigs.debug',
        'signingConfig = signingConfigs.release',
        1,
    )
text = replaced

path.write_text(text)
print("done")
PY