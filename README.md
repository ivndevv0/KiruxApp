# Kirux para iPhone

Proyecto Flutter con el código compartido de Kirux y el proyecto nativo de iOS (`ios/Runner.xcodeproj`). La interfaz y las funciones de la app están en `lib/`; Xcode y CocoaPods preparan los componentes de Apple.

Versión configurada: **0.5.0 (build 6282)**. Identificador inicial de iOS: **`com.kirux`**. Requiere **iOS 15 o posterior**.

## Preparación en un Mac

Hace falta macOS, Xcode, Flutter y CocoaPods. Abre Terminal en esta carpeta y ejecuta:

```sh
flutter doctor
flutter pub get
cd ios
pod install
cd ..
open ios/Runner.xcworkspace
```

En Xcode, selecciona el target **Runner**, abre **Signing & Capabilities**, elige el equipo Apple Developer y activa la firma automática. Si `com.kirux` no está disponible en esa cuenta, cambia el Bundle Identifier por uno único y usa el mismo identificador en Firebase.

Para compilar un IPA desde Terminal:

```sh
flutter build ipa --release
```

Flutter deja el archivo en `build/ios/ipa/`. También se puede abrir `Runner.xcworkspace` y usar **Product > Archive > Distribute App** para generar una distribución de TestFlight, App Store o Ad Hoc. La distribución requiere certificados y perfiles de firma de Apple del propietario de la app.

La URL pública del API ya apunta al servidor de producción. Si se necesita otra URL para una compilación concreta, se puede cambiar sin editar el código:

```sh
flutter build ipa --release --dart-define=API_BASE_URL=https://servidor.example/kirux
```

El `.env` de la carpeta original no se carga desde Flutter: configura el backend y contiene secretos de base de datos, firma de sesión y despliegue. No debe incorporarse al IPA. La única variable del `.env` que corresponde a la app es `API_BASE_URL`, y su valor de producción ya coincide con el predeterminado de `lib/src/config/app_config.dart`.

## Firebase y notificaciones push

El proyecto no incluye archivos de Firebase ni credenciales. Para activar push en iPhone:

1. Registra una app iOS en el proyecto Firebase con el Bundle Identifier elegido.
2. Descarga `GoogleService-Info.plist` y añádelo al target **Runner** en Xcode.
3. En **Signing & Capabilities**, activa **Push Notifications**. Configura la clave APNs en Firebase; para notificaciones de datos en segundo plano, habilita también **Background Modes > Remote notifications**.

Sin esa configuración, la app puede abrir y usar la API, pero Firebase push no estará disponible. La inicialización de Firebase ya tiene manejo de error para que la falta del archivo no cierre la app.

## Permisos y funciones de iOS

- Cámara y biblioteca de fotos/vídeos: textos de privacidad configurados en `ios/Runner/Info.plist`.
- Permisos de cámara y fotos de `permission_handler`: macros configuradas en `ios/Podfile`.
- Notificaciones locales: inicialización Darwin añadida; las notificaciones remotas dependen de Firebase/APNs.
- La instalación de APK está desactivada en iOS. Las actualizaciones se distribuyen por TestFlight o App Store.
- Las opciones de sincronización que dependen de optimización de batería son específicas de Android; en iOS el sistema administra la ejecución en segundo plano.

## Estructura

- `lib/`: app, pantallas, servicios API, modelos y estado compartidos.
- `assets/`: recursos visuales usados por la app.
- `ios/`: proyecto Xcode, permisos, icono y configuración CocoaPods.
- `test/`: pruebas existentes del cliente compartido.
- `pubspec.yaml` y `pubspec.lock`: dependencias y versión reproducible.

No se copiaron `.env`, claves privadas, keystores ni archivos del backend. La URL del API configurada para la app está en `lib/src/config/app_config.dart`.
