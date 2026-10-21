# Guía de desarrollo de Ocean

## Requisitos

- Flutter y Dart compatibles con pubspec.yaml.
- SDK de Android para ejecutar en Android.
- Dispositivo con depuración USB o emulador.
- Acceso a los proyectos y servicios cloud correspondientes.

El desarrollo puede realizarse desde Visual Studio Code y terminal.
No es necesario mantener Android Studio abierto para cada ejecución.

## Preparar el proyecto

Desde la carpeta raíz:

```powershell
flutter pub get
flutter analyze
flutter devices
flutter run
```

## Pruebas automatizadas

Ejecutar flutter test desde la carpeta raíz.
Las pruebas del flujo de pagos en el dispositivo siguen pendientes.

## Configuración

Revisar Firebase, Supabase y la URL de la API antes de cambiar de entorno.
Las credenciales privadas deben permanecer en el servidor.
No incluir claves privadas de pagos ni cuentas de servicio en Flutter o Git.

## Validación pendiente

- Reservar con pago en el local y revisar Mis citas.
- Comprobar la gestión de la reserva desde administración.
- Completar las credenciales de prueba del proveedor.
- Probar pagos aprobados, rechazados e interrumpidos.
- Verificar que los reintentos no dupliquen cobros.
- Confirmar los pagos mediante el servidor.

## Respaldos

Git conserva el código y los recursos incluidos en el repositorio.
No respalda automáticamente la base de datos, las fotos de Storage
ni los secretos de los servicios cloud.
