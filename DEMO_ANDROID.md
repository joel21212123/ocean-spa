# Ocean Demo — APK Android

Versión de presentación de Ocean Beauty & Spa, compilada desde el código Flutter existente, no una maqueta ni una aplicación distinta. Se conserva la navegación y los módulos de cliente/administración. No se altera `main` ni `ocean-api`.

## Descargar APK

- En GitHub, abre Actions → **Ocean Demo Android APK** → ejecución verde de la rama `demo/android-apk` → Artifacts → **Ocean-Demo-Android**. Descomprime el ZIP para obtener `Ocean-Demo.apk` y su SHA-256.
- Si se publica una versión preliminar, también estará disponible en Releases con la etiqueta `demo-android-...`. Descarga el APK directamente, no el código fuente.
- Si todavía no hay una ejecución satisfactoria, no existe un APK verificado.

## Instalación y uso

1. Copia el APK al teléfono Android y ábrelo desde el administrador de archivos.
2. Android puede pedir autorización para instalar aplicaciones de esa fuente. Verifica que sea tu archivo descargado del repositorio.
3. Abre **Ocean Demo**. Utiliza una cuenta de prueba autorizada; para el panel administrativo necesitas una cuenta ya autorizada por el backend.
4. La demo bloquea el inicio de pagos online, pero consulta el entorno configurado de desarrollo (Firebase, Supabase y API). Requiere Internet. Las reservas y acciones administrativas pueden escribir datos en ese entorno: utiliza únicamente cuentas y datos expresamente destinados a pruebas. No registres pagos reales o datos personales durante la presentación.

El APK utiliza el identificador de aplicación original para la configuración Firebase existente. La firma de prueba puede diferir de una instalación anterior; Android no permite actualizar apps firmadas con claves distintas. No desinstales una versión con datos importantes sin revisar y respaldar previamente. No es una distribución oficial de Google Play.

## Compilar localmente

Desde una copia de la rama, con Flutter compatible con Dart y con Android SDK/JDK configurados:

```powershell
git switch demo/android-apk
flutter pub get --enforce-lockfile
flutter test test/demo_payment_choice_test.dart --dart-define=OCEAN_DEMO=true
flutter build apk --release --dart-define=OCEAN_DEMO=true
```

Archivo generado: `build/app/outputs/flutter-apk/app-release.apk`.

Para conservar la protección de la demo es obligatorio el valor `OCEAN_DEMO=true`. El workflow lo establece explícitamente. La rama conserva la firma debug que usa el proyecto; no incluye claves privadas de firma ni credenciales de servidor.

## Alcance

Prueba de instalación y demostración académica, no certificado de funcionamiento completo. Confirmar instalación y recorrido de los módulos en los teléfonos reales antes de la exposición.
