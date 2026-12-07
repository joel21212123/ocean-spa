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
