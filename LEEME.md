# Guía de desarrollo de Ocean

## Requisitos

- Flutter y Dart compatibles con pubspec.yaml.
- SDK de Android para ejecutar en Android.
- Dispositivo con depuración USB o emulador.
- Navegador compatible para probar la versión web.
- Acceso a los proyectos y servicios cloud correspondientes.

El desarrollo puede realizarse desde Visual Studio Code y terminal.
No es necesario mantener Android Studio abierto para cada ejecución.

La compilación nativa de iOS requiere un entorno macOS con Xcode,
local o mediante un servicio de compilación en la nube.
La instalación en un iPhone requiere la firma correspondiente.
Flutter run desde Windows no ejecuta directamente la aplicación
nativa en un iPhone.

## Preparar el proyecto

Desde la carpeta raíz:

```powershell
flutter pub get
flutter analyze
flutter devices
flutter run
```

Antes de ejecutar, comprobar que la configuración de Firebase,
Supabase y la API corresponde al entorno que se desea utilizar.

## Prueba web local

Para utilizar el puerto contemplado en la configuración de desarrollo:

```powershell
flutter run -d chrome --web-port 7357
```

El origen http://localhost:7357 debe estar autorizado en la
configuración CORS de la API cuando se utilice este entorno.

Comprobar también los dominios autorizados de Firebase Authentication.

## Compilación web

```powershell
flutter build web
```

Los archivos generados se encuentran en build/web.
Compilar no publica automáticamente la aplicación.

La versión publicada de prueba está disponible en:

https://ocean-beauty-spa-dev.web.app

Antes de publicar, revisar la configuración de Firebase Hosting,
el proyecto de destino y el directorio que se va a desplegar.

## Pruebas automatizadas

Desde la carpeta raíz de la aplicación:

```powershell
flutter test
```

Desde la carpeta del repositorio ocean_api:

```powershell
npm run build
npm test -- --runInBand
```

Al 29 de octubre de 2026, la API completó la compilación y aprobó
30 pruebas automatizadas distribuidas en 3 suites.

Este resultado corresponde a la API. No representa un resultado
de flutter test ni una validación de cobros reales.

Las pruebas completas del flujo de pagos online siguen pendientes.

## Configuración

Revisar Firebase, Supabase y la URL de la API antes de cambiar de entorno.
Las credenciales privadas deben permanecer en el servidor.
No incluir claves privadas de pagos ni cuentas de servicio en Flutter o Git.

Comprobar que los orígenes web autorizados en la API corresponden
a los dominios utilizados por la aplicación.

Mantener separados los entornos y las credenciales de pagos de prueba
y producción. No considerar un pago de prueba como un ingreso real.

## Validaciones realizadas

Según las pruebas funcionales reportadas durante el desarrollo:

- Ejecución de la aplicación en Android y en un iPhone 17 Pro Max.
- Navegación web en celular y computadora.
- Consulta de servicios, fotografías y carrusel manual.
- Gestión de fotografías desde administración.
- Asignación de especialistas y bloqueos de disponibilidad.
- Reserva con pago en el local y consulta en Mis citas.
- Cancelación y consulta del historial.
- Consulta de citas desde administración.
- Acceso a la ubicación e indicaciones de Google Maps.

Estas comprobaciones no sustituyen un registro formal de casos de
prueba ni garantizan compatibilidad con todos los dispositivos.

## Validación pendiente

- Repetir los recorridos principales después de cada cambio relevante.
- Comprobar permisos con cuentas de cliente y administrador.
- Verificar reservas simultáneas para un mismo especialista y horario.
- Completar las credenciales de prueba del proveedor.
- Probar pagos aprobados, rechazados e interrumpidos.
- Verificar que los reintentos no dupliquen cobros.
- Confirmar los pagos mediante el servidor.
- Verificar la separación entre pagos de prueba y producción.
- Registrar resultados y evidencias de las pruebas de extremo a extremo.

## Seguridad

Los scripts de las correcciones documentadas el 29 de octubre de 2026
se encuentran en el repositorio ocean_api:

sql/seguridad_20261029

Incluyen ajustes de agenda, fotografías, reservas y modo de pago.
Consultar su README antes de utilizarlos.

Guardar estos scripts en Git no los ejecuta en Supabase.
Tampoco equivale a un respaldo completo de la base de datos.

## Respaldos

Git conserva el código y los recursos incluidos en el repositorio.
No respalda automáticamente la base de datos, las fotos de Storage
ni los secretos de los servicios cloud.

Los respaldos de datos, archivos y configuración deben gestionarse
por separado. Antes de modificar una base de datos, revisar el
alcance del cambio y disponer de un respaldo adecuado.
