from pathlib import Path

props = {}
for line in Path("android/key.properties").read_text().splitlines():
    if "=" in line:
        k, v = line.split("=", 1)
        props[k.strip()] = v.strip()

path = Path("android/app/build.gradle.kts")
text = path.read_text()

if "signingConfigs {" not in text:
    ka = props.get("keyAlias", "kirux")
    kp = props.get("keyPassword", "kiruxPass123")
    sf = props.get("storeFile", "../keystore.jks")
    sp = props.get("storePassword", "kiruxPass123")
    injection = (
        "android {\n"
        "    signingConfigs {\n"
        "        create(\"release\") {\n"
        f'            keyAlias = "{ka}"\n'
        f'            keyPassword = "{kp}"\n'
        f'            storeFile = file("{sf}")\n'
        f'            storePassword = "{sp}"\n'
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
