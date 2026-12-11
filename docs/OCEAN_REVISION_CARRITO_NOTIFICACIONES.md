# Ocean — revisión de mejoras de diciembre

Rama `review/ocean-carrito-notificaciones`. Conserva funcionamiento existente, sin despliegue de hosting. Las migraciones aditivas 01–09, 11 y 12 ya están instaladas y verificadas en Ocean. Los apartados fechados registran la evolución histórica; el estado vigente aparece al final.

| Módulo | Qué incluye esta revisión | Validación pendiente |
|---|---|---|
| Carrito | Hasta ocho servicios, orden editable, suma en céntimos, reserva separada normal o búsqueda real de visita consecutiva de precio fijo con todos los servicios en la misma sede y fecha | Confirmación conjunta bloqueada por defecto hasta probar RPC de reserva atómica. Pago grupal online pendiente. |
| Estado y pago | El cliente conserva estado persistido si falla consulta del proveedor; se bloquea checkout si no hay total válido. El API separa el resumen de la configuración de Culqi. Reintento de reserva simple con mismo ID de solicitud dentro de la pantalla. | Probar con la base de Ocean y sandbox Culqi, inspeccionar logs de error reportado. |
| Administración | Filtros de próximas e historial por estado de cita y pago, incluido pagado local/online, cancelado, por cotizar y revisión. Usa la RPC existente, mantiene roles y permisos. Con filtros, recorre bloques de hasta 200 registros. | Verificar paginación y roles reales; filtro “Reservadas sin pago” no afirma método previsto si no está registrado. |
| Especialistas | Aviso opcional de nuevos horarios y pérdida de disponibilidad mientras la pantalla de horarios está abierta. Conserva gestión de turnos y ausencias existente. | Aviso remoto en segundo plano requiere suscripciones y servidor push. |
| Recordatorios | Botón optativo en citas confirmadas y reserva: recordatorio local una hora antes en Android/iOS. Se puede retirar. Cierre de sesión y cancelación desde cliente intentan retirar avisos. | Pruebas en dispositivos y permisos; Android usa alarma inexacta, puede retrasarse tras ahorro de batería/reinicio. Si el admin cancela en otro dispositivo, el aviso local puede quedar obsoleto; pide verificar Mis citas. Web no genera push. |
| Registro y perfil | Nombre/alias opcional en registro, sin sustituir correo de acceso. Pantalla de preferencias inclusiva (género opcional, autodescripción, cumpleaños opcional, permiso de promociones). | Preferencias privadas detrás del flag OCEAN_PROFILE_PREFERENCES hasta instalar/verificar SQL; enviar campañas requiere servidor adicional. |
| Promociones | Panel de sugerencias por temporada (Navidad, San Valentín, Día de la Madre, etc.); seleccionar servicios de importe fijo, % y fecha, previsualizar importe y reutilizar borrador. | No publica ni modifica precios. Borradores persistentes detrás del flag OCEAN_CAMPAIGN_DRAFTS; ranking de más solicitados y avisos personalizados requieren agregación autorizada y motor de promociones. |
| iOS | Codemagic: flujo para IPA sin firma (necesita firma posterior) y flujo firmado de desarrollo, Flutter 3.47.5 como CI, bundle com.cristopherjoel.oceanspa | Certificado/perfil de desarrollo y UDID del iPhone para firmado, ejecución real Codemagic y teléfono. Sin publicación en tienda. |

## Configuración iOS

En Codemagic selecciona Ocean, rama de revisión y flujo `ocean-ios-check` para comprobar compilación y obtener `Ocean-iOS-SIN-FIRMA.ipa`. No instalar ese archivo sin firmarlo. Para `ocean-ios-signed-development`, debe existir una identidad Apple de desarrollo y perfil para com.cristopherjoel.oceanspa con el dispositivo incluido en Codemagic. No almacenar certificados, claves privadas ni secretos en Git. Consultar logs si falla alguna fase.

## Criterios de aceptación antes de fusionar

Flutter analyze, pruebas del planificador, filtros, campañas, UI y regresión de autenticación, Android, iOS y web. Verificar cuenta sin permisos, administrador, dos cuentas de cliente, sesión cambiada, error de red y reintento. Verificar horarios de Perú, suma de precios, total de pago calculado en servidor, y no confundir prueba con cobro real. No usar los borradores SQL de Ocean en SeguridadConVision.

La migración y el plan de integración están en `ocean-api/sql/review_20261207` (rama del mismo nombre). Conectar con el proyecto correcto antes de ejecutar.

## Segunda iteración de revisión (08/12/2026)

- Nueva RPC de disponibilidad del carrito, con cuadrícula común de 5 minutos (1 si una duración no es múltiplo de 5) y respuesta JSON única. Conserva la consulta individual. La sede, turnos, ausencias, citas y precios vuelven a comprobarse al confirmar.
- Ranking agregado de servicios más solicitados (90 días, confirmados/atendidos), selección de sugerencias, publicación explícita de borradores y clonación para otra temporada. La vista previa usa el mismo redondeo entero que la BD.
- Resumen del pedido agrupado: subtotal, descuentos, total de servidor, estado de cada cita y recibo interno. El administrador puede registrar un pago conjunto realmente recibido en local. Se verifica que no haya pagos o intentos incompatibles, y se registra todo en una transacción. No es comprobante tributario ni cobra una tarjeta. El pago online conjunto permanece pendiente de integración y sandbox.
- Flags condicionados: `OCEAN_GROUP_BOOKING=true` requiere 01 + 05; `OCEAN_GROUP_RECEIPTS=true` requiere además 06; `OCEAN_CAMPAIGN_DRAFTS=true` requiere 03; `OCEAN_CAMPAIGN_PUBLISH=true` requiere 04. Mantenerlos deshabilitados hasta aprobar pruebas.
- Verificación de solo lectura en el PostgreSQL real: duraciones activas de precio fijo son múltiplos de 5. En una jornada **simulada** de 09:00 a 18:00, la cuadrícula permitió 92 combinaciones consecutivas de 40 y 45 minutos; no son horarios reales. Descuentos de 50% sobre 101 céntimos = 51 céntimos finales, de 15% sobre 999 = 850, coincidiendo con el servidor. No se ejecutaron reservas, descuentos ni cobros.
- La ejecución GitHub Actions 47900885833 terminó en startup_failure sin jobs y el reintento devolvió 403. No se certifica compilación de esta revisión.

## Perfiles operativos y avisos

- `OCEAN_OPERATOR_ROLES=true` (SQL 07): propietario vincula una cuenta de trabajador existente al perfil recepción o especialista, puede revocarlo. Recepción consulta agenda y estados de pago, sin permiso de cobro, catálogos o información privada; especialista consulta solo citas propias y pausa 30/60/120 min sin cancelar reservas existentes. No se otorga el rol staff de acceso general. Las pausas activas vencen automáticamente y el administrador puede gestionar bloqueos con el módulo existente.
- `OCEAN_NOTIFICATION_CENTER=true` (requiere `OCEAN_PROFILE_PREFERENCES=true`, SQL 02 + 07 + 08): centro de avisos a demanda, actualiza cada minuto cuando está abierto/visible, citas próximas (24h), cambios recientes/cotizaciones y promociones vigentes con consentimiento, priorizando servicios solicitados por el cliente. Marcas de leído persistentes. No hay envío de push remoto todavía; los recordatorios locales siguen funcionando de forma separada.
- No se han ejecutado las migraciones de esta iteración. Los flags están desactivados por defecto. Deben probarse permisos con cuentas de prueba, citas cruzadas, pausa contra una cita existente, revocación y preferencias de promociones antes de despliegue.

## Suscripciones de disponibilidad

`OCEAN_AVAILABILITY_WATCHES=true` (requiere centro de avisos y SQL 09) guarda hasta cinco avisos por cuenta. Al guardar se registra la disponibilidad actual por fecha y opcionalmente especialista. El centro muestra un hueco recién liberado, sin reservarlo ni prometer que siga disponible. El cliente puede retirar cada suscripción. Funciona al abrir la aplicación; no es push en segundo plano.

## Política de publicación

El workflow web genera el artefacto normal con módulos aún desactivados y un artefacto de revisión con flags activos para validar su compilación. Este segundo artefacto NO debe publicarse ni distribuirse como producción antes de instalar y verificar las migraciones en Ocean, configurar pagos y avisos pendientes, y confirmar pruebas de cuentas. La versión de aplicación propuesta es 1.1.0+2; no equivale a versión de Android/iOS. No cambiar el identificador de paquete ni la firma de la app instalada sin preparar una transición válida. La compilación iOS sin firma no se puede instalar en un iPhone; se requiere firma Apple y perfil.

## Iteración 10/12/2026: paneles de operación y administración

- Recepción: central diaria, navegación hoy/mañana/fecha (desde 31 días atrás hasta 90 días adelante), indicadores de citas por estado, próxima cita confirmada, búsqueda sin tildes, filtros combinables de citas y pagos, filtro por especialista, detalle expandible en móvil y detalle lateral en escritorio. Actualización manual y automática cada minuto cuando la ruta está visible. Los datos se descartan cuando cambia la fecha, cuenta o perfil autorizado y ante un error de carga.
- Especialista: mantiene únicamente su propia agenda y pausas. No se muestran ni se permite buscar nombres de clientes, importes o estados de pago. La RPC mantiene el control real de acceso; ocultar botones no es una medida de seguridad por sí sola.
- Administración general: resumen real del catálogo (publicados, ocultos, especialistas activos, categorías), módulos de reservas/cobros, catálogo, equipo, perfiles exclusivos del propietario, promociones, fotografías y local; vista operativa filtrable del primer bloque de hasta 20 próximas citas mediante la RPC administrativa existente. No se presenta un bloque como estadística de todo el negocio ni un importe de cita como dinero recibido. Pago de prueba, autorización, disputa y devolución se distinguen de pagos confirmados.
- Sin nuevos permisos de escritura para recepción ni especialistas. La fecha y el horario se muestran en Perú. No se generan reservas de prueba en producción.
- Compilación: la ejecución #20 (47900885833) falló al inicio el 07/12 a las 14:30 de Perú, coincidiendo con la incidencia oficial de Actions iniciada a las 14:29; la ejecución #24 (47957006857) del mismo día terminó con éxito. Se actualizan las acciones del workflow web/Android de Node 20 a versiones vigentes, se mantiene Java 17 y Flutter 3.47.5 con lockfile, y se añade la suite de agenda y una variante APK de revisión con flags activos, etiquetada NO PRODUCCIÓN. APK demo existente no cambia su modo de demo. La nueva variante comparte identificador de aplicación: verificar firma/instalación en dispositivo de prueba antes de distribuir.
- Las migraciones 01–09 siguen siendo requisito de los perfiles operativos. Verificar estado real, RLS, permisos y pruebas de cuentas antes de publicar. Los nuevos archivos Dart no amplían permisos en BD.

- Reporte administrativo diario: utiliza la RPC preexistente `daily_income(date, uuid)`, verificada en el esquema real; consulta fecha y sede, número de registros de pagos e importe neto de capturas menos devoluciones registradas. Se limita a owner/manager, con sesión verificada y permiso controlado por el servidor; se comprobó en SQL que una identidad sintética sin permisos obtiene `No autorizado`. No se suman precios de citas como ingresos ni se modifica el saldo.

## Agenda diaria completa y distribución de pagos

La migración 12 (API) añade una agenda diaria exclusiva de owner/manager y conserva la firma anterior de recepción/especialistas. No hay límite de 20 citas por día; los indicadores resumen todas las filas devueltas. Después de 20 tarjetas, «Ver más reservas» amplía solo la presentación. Se añade filtro rápido de pagos con distribución visual y carga de reservas por especialista, más búsqueda por sede. La recepción conoce estados de confirmación, disputa y prueba, sin datos de instrumentos de pago. El panel especializado sigue sin datos de clientes, importes ni pagos.

Nuevo flag de revisión `OCEAN_ADMIN_DAILY_AGENDA=true`, requiere `OCEAN_OPERATOR_ROLES=true` y migración 12 verificada. Los flags siguen apagados en build público normal.

## Pago online conjunto (preparado, deshabilitado por defecto)
Nuevo flag `OCEAN_GROUP_ONLINE` requiere carrito y recibos, sólo se puede habilitar con la migración 13 y backend sandbox autorizado. No se añade a las compilaciones que apuntan al proyecto Ocean en vivo. La pantalla muestra el estado del grupo, un único checkout, consulta segura del resultado sin volver a cargar, y retirada de un intento todavía sin cargo. Las citas bloqueadas por un grupo no ofrecen el checkout individual. No se habilita en el APK demo, ni se ha realizado un pago real.

## Estado vigente del 11/12/2026

- La base de Ocean (proyecto `egdyxfewvixvtgytdlhd`) ya tiene las migraciones 01–09, 11 y 12, comprobadas con catálogo y pruebas negativas de autorización. El pago agrupado local y la agenda son compatibles con este esquema; no se ha efectuado un pago real ni dado de alta un trabajador sin autorización.
- La CI SQL del API **48787581526** concluyó satisfactoriamente, incluyendo agenda con 25 citas sintéticas, permisos por rol, bloqueo concurrente del pago conjunto/individual, devoluciones acumuladas sintéticas y consentimiento/deduplicación/revocación de avisos. El esquema 13/14 no se aplica a la base real hasta validar servicios externos.
- La rama de revisión estable mantiene las funciones online nuevas apagadas por defecto. Antes de integrarlo, el SDK de avisos se probó en una rama aislada `review/ocean-push-sdk-lock`: Firebase Core 5.2.0, Auth 7.1.0, Messaging 17.1.0 y Shared Preferences 2.5.6. La resolución reproducible del lockfile se confirmó con `flutter pub get --enforce-lockfile` (ejecución 48787160888). Web: análisis, pruebas y los dos builds pasaron (job 149993176186). Android: compilación de APK demo y revisión, firma e integridad aprobadas (job 149993176919). iOS: compilación ARM64 y empaquetado de IPA sin firma aprobados (job 149993176296). Los tres jobs fueron exitosos para el mismo commit experimental 794bc55b6583419caea4720b69404e1e7edb11f6. La rama de revisión integra la actualización, conservando los flags de cobro y push deshabilitados. El SDK actualizado exige Android 7.0/API 24 o superior, iOS 15 o superior.
- Avisos remotos: consentimiento explícito por instalación y categorías separadas (citas, promociones); marketing además requiere el consentimiento global de Cuenta. El registro FID sólo se crea después del permiso del sistema. Se intenta revocar al cerrar sesión, y no se muestran datos de citas en la pantalla bloqueada. Se mantiene aviso local cuando el remoto no se habilita, centro de avisos en web y la opción de avisar sobre huecos nuevos. Push web queda pendiente de VAPID y service worker.
- No activar `OCEAN_REMOTE_PUSH` ni `OCEAN_GROUP_ONLINE` en un build que apunte a Ocean real hasta instalar/validar las migraciones correspondientes, configurar FCM/APNs y scheduler o Culqi sandbox, según el módulo, y realizar las pruebas externas. Ninguna de las pruebas simuladas verifica una entrega push ni un cargo real.
- No fusionar ni desplegar automáticamente por el éxito de compilación. Aceptación operativa: propietario/recepción/especialista/cliente en móvil y web, doble reserva, revocación, reintento y errores de red. Mantener disponible el build anterior como reversión. La firma de distribución Android y el perfil de desarrollo iOS se gestionan de forma separada; el IPA unsigned es únicamente un artefacto de compilación.

### Build iOS de revisión
GitHub Actions y ambos flujos Codemagic (comprobación sin firma y desarrollo firmado) usan el mismo conjunto de nueve flags ya compatible con la base de Ocean que el preview de Android/web. Los dos flags de pago online agrupado y push remoto se mantienen apagados. Esto permite verificar las pantallas nuevas en un iPhone autorizado, no sólo la compilación de la app anterior. Los scripts se validaron sintácticamente; la instalación con firma depende de identidad y perfil Apple.

La revisión de análisis estático corrigió comprobaciones redundantes de no nulos y bloques condicionales, y evita solicitudes dobles al programar el mismo recordatorio. Se vuelve a ejecutar CI sobre el commit integrado; los resultados de la rama experimental corresponden a su propio SHA.
