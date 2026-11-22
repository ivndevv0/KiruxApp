# Kirux para iPhone

Proyecto Flutter para generar Kirux en iPhone. El codigo Dart, pantallas, modelos, servicios, recursos, endpoints y version se han sincronizado con Kirux Android **0.5.17 (build 6299)**. La app usa el mismo backend de produccion y los mismos flujos; las adaptaciones de iOS son la firma, permisos, notificaciones y distribucion de actualizaciones.

La interfaz y la logica compartida estan en `lib/`; los recursos estan en `assets/`; el proyecto de Xcode esta en `ios/`. Requiere **iOS 15 o posterior**.

## Requisitos

- Un Mac con una version reciente de macOS.
- Xcode y sus herramientas de linea de comandos.
- Flutter estable compatible con las dependencias de `pubspec.lock`.
- CocoaPods.
- Una cuenta Apple Developer para firmar y distribuir la app.

## Preparar el proyecto

Desde Terminal, abre esta carpeta y ejecuta:

```sh
flutter doctor
flutter pub get
cd ios
pod install
cd ..
open ios/Runner.xcworkspace
```

En Xcode, selecciona el target **Runner**, entra en **Signing & Capabilities**, selecciona el equipo Apple Developer y activa **Automatically manage signing**. El Bundle Identifier inicial es `com.kirux`; si no esta disponible en la cuenta, cambia el identificador por uno unico y usa ese mismo valor al configurar Firebase.

Para generar los iconos iOS desde el logo incluido, ejecuta:

```sh
dart run flutter_launcher_icons
```

## Firebase y notificaciones

El codigo de notificaciones esta incluido, pero cada instalacion de iOS necesita la configuracion de Firebase y APNs de la cuenta del propietario. No se incluyen claves privadas ni el archivo de Firebase.

1. Registra una app iOS en el proyecto Firebase con el Bundle Identifier final.
2. Descarga `GoogleService-Info.plist` y arrastralo a Xcode dentro de `ios/Runner`; marca el target **Runner** al agregarlo.
3. En Xcode > **Signing & Capabilities**, agrega **Push Notifications** y **Background Modes**, y activa **Remote notifications**.
4. Crea o usa una clave APNs en Apple Developer y configúrala en Firebase Cloud Messaging.
5. Comprueba que la app aparece autorizada para notificaciones en el iPhone.

Sin esos pasos, la app puede abrirse y conectarse al API, pero las notificaciones push de iPhone no quedaran configuradas.

## API y variables de compilacion

La app usa por defecto las URL de produccion:

- API: `https://node1.flamehosting.es/kirux`
- Descargas y animaciones: `https://updates.kirux.eu/kirux` y `https://updates.kirux.eu/api/media/animations`

No hace falta un `.env` para compilar la app. Las credenciales de MySQL, JWT, SFTP y Firebase Admin pertenecen al backend y nunca deben copiarse al proyecto iOS. Para apuntar una compilacion a otro servidor, usa `--dart-define`:

```sh
flutter build ipa --release \
  --dart-define=API_BASE_URL=https://node1.flamehosting.es/kirux \
  --dart-define=UPDATE_DOWNLOAD_BASE_URL=https://updates.kirux.eu/kirux
```

## Crear el IPA

Despues de configurar la firma y Firebase:

```sh
flutter build ipa --release
```

El IPA se genera en `build/ios/ipa/`. Tambien puedes abrir `Runner.xcworkspace` y usar **Product > Archive > Distribute App** para distribuirlo por TestFlight, App Store o Ad Hoc. Apple exige certificados, perfiles y permisos de la cuenta del propietario para firmar e instalar la app.

Las actualizaciones de iOS se distribuyen mediante TestFlight o App Store; iOS no permite instalar un APK ni reemplazar la app silenciosamente desde Kirux. La descarga e instalacion automatica de APK queda desactivada en iPhone.

## Contenido y funciones incluidas

La copia compartida incluye las funciones que estan en Android en esta version: registro e inicio de sesion, feed y publicaciones multimedia, encuestas, comentarios, reacciones, perfiles, badges, comunidades, mensajes directos y grupos, stickers, notificaciones, busqueda, sugerencias, tienda de Esmeraldas y herramientas de administracion. El comportamiento de red y los endpoints se mantienen en los mismos servicios Dart; los permisos y capacidades nativos se configuran en iOS.

Los GIFs de inicio y actualizacion, y el video de novedades se conservan como respaldo local y tambien se obtienen desde `updates.kirux.eu`, igual que en Android.
