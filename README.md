# Ocean Beauty & Spa

Aplicación desarrollada con Flutter para consultar servicios,
gestionar reservas y administrar las operaciones de un spa.
Cuenta con versiones para Android, iOS y web, con una interfaz
adaptable a celulares y computadoras.

Proyecto independiente en desarrollo como propuesta comercial y
demostración de portafolio. No constituye una aplicación oficial
del negocio ni implica un acuerdo comercial vigente.

## Experiencia del cliente

- Registro, verificación de correo, inicio de sesión y recuperación.
- Catálogo de servicios con categorías, búsqueda y favoritos.
- Fotografías con carrusel manual y vista ampliada.
- Selección de especialista, fecha y horario según disponibilidad.
- Disponibilidad según duración del servicio, horarios y bloqueos.
- Perfil del cliente, resumen de reserva y consulta de citas.
- Historial de citas y cancelación según las condiciones disponibles.
- Ubicación del local y acceso a indicaciones de Google Maps.
- Flujo de reserva con pago en el local.
- Integración de pago online en desarrollo.
- Navegación web adaptada a dispositivos móviles y computadoras.
- Catálogo compartido con cuadrícula adaptable, filtros visibles y selección guiada de reserva.
- Entrada animada web escalonada; se conserva la animación de bienvenida nativa.
- Variante APK de demostración sin inicio de pagos online.

## Administración

- Creación y edición de servicios, precios y duración.
- Publicación y ocultación de servicios.
- Gestión de fotografías.
- Asignación de especialistas y gestión de horarios.
- Gestión de bloqueos de disponibilidad.
- Consulta y gestión de citas e historial.
- Gestión de los datos y la ubicación del local.

## Tecnologías

- Flutter y Dart: aplicación.
- Riverpod: gestión de estado.
- GoRouter: navegación.
- Firebase Authentication: autenticación.
- Firebase Hosting: publicación de la versión web.
- Supabase PostgreSQL y Storage: datos y fotografías.
- NestJS: API.
- Render: alojamiento de la API.
- Culqi: integración de pagos online en preparación.

## Versión web de prueba

https://ocean-beauty-spa-dev.web.app

La versión web permite realizar pruebas desde el navegador.
Las versiones nativas de Android e iOS requieren su propia
compilación e instalación.

## Compilación y documentación técnica

- Consulta [WEB_RESPONSIVE.md](WEB_RESPONSIVE.md) para conocer los cambios de interfaz, las pruebas y la descarga de compilaciones validadas de main.
- Consulta [el informe técnico](docs/INFORME_TECNICO_OCEAN.md) para la arquitectura, trazabilidad, validación y limitaciones del proyecto.
- GitHub Actions permite compilar web y el APK de demostración; no publica automáticamente en Firebase Hosting.

## Estado de las pruebas

Actualización del 6 de diciembre de 2026: la PR #2 fue integrada en main. [CI web y Android](https://github.com/joel21212123/ocean-spa/actions/runs/47747217736): 12 pruebas web aprobadas (una omitida por variante), cinco pruebas Android aprobadas, compilación web y APK de demostración firmado. [Verificación API](https://github.com/joel21212123/ocean-api/actions/runs/47729893659): 30/30 pruebas, tres suites, build NestJS correcto. No se realizó un nuevo despliegue en Firebase Hosting ni una validación física de esta revisión.

Avance histórico registrado al 29 de octubre de 2026:

- Pruebas funcionales reportadas en Android y en un iPhone 17 Pro Max.
- Pruebas de navegación web en celular y computadora.
- Verificación funcional de fotografías y carrusel manual.
- Verificación de horarios y bloqueos de especialistas.
- Pruebas de reserva con pago en el local, consulta y cancelación.
- Consulta del historial de citas desde administración.
- Compilación de la API completada.
- API: 30 pruebas automatizadas aprobadas en 3 suites.

Estos resultados corresponden a las pruebas realizadas y no
garantizan el funcionamiento en todos los dispositivos ni sustituyen
las pruebas completas de extremo a extremo.

## Seguridad

Se revisaron y ajustaron aspectos concretos relacionados con:

- Permisos de consulta de bloqueos de agenda.
- Políticas de administración de fotografías en Storage.
- Permisos de ejecución del flujo de reservas.
- Validación del modo de pago de prueba o producción.

Los scripts de estas correcciones se encuentran en el repositorio
de la API, dentro de sql/seguridad_20261029.

Esta revisión tiene un alcance limitado y no constituye una
certificación de seguridad. Continúan pendientes pruebas adicionales
de autorización, concurrencia y pagos de extremo a extremo.

## Estado de los pagos

La integración online todavía requiere completar la configuración
del proveedor y las pruebas de extremo a extremo.

Un despliegue correcto o un análisis estático sin errores no
equivalen a una validación de cobros reales. Los pagos de prueba
deben distinguirse de los pagos reales.

El flujo de reserva con pago en el local fue probado.
La integración de pagos online todavía tiene pendiente su
validación funcional completa.

Una reserva confirmada no implica que el servicio ya esté pagado.

## Repositorios

- Aplicación: https://github.com/joel21212123/ocean-spa
- API: https://github.com/joel21212123/ocean-api

## Desarrollo

Consulta LEEME.md para preparar el entorno y ejecutar la aplicación.

## Autor

Cristopher Joel Saldaña Peralta.

## Uso del proyecto

Este repositorio no incluye una licencia de código abierto.
El uso de la marca y de los recursos del negocio en una entrega
comercial deberá coordinarse con sus titulares.
