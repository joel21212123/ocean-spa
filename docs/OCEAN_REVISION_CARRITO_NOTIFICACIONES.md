# Ocean — revisión de mejoras de diciembre

Rama `review/ocean-carrito-notificaciones`. Conserva funcionamiento existente, sin despliegue de hosting ni cambios a la base en vivo.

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
