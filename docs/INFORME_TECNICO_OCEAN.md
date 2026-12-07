# Ocean Beauty & Spa | Informe técnico integral

**Edición:** 2.0 — integración responsive y animación web  
**Fecha de referencia:** 6 de diciembre de 2026 (Perú, UTC−5)  
**Proyecto:** Ocean Beauty & Spa · Ingeniería de Sistemas  
**Repositorios:** `joel21212123/ocean-spa` (cliente) y `joel21212123/ocean-api` (API, acceso restringido)  
**Naturaleza:** documentación de ingeniería, evaluación técnica y manual de mantenimiento. No es el informe académico ni acredita encuestas, firmas o validación de trabajadores.

## 1. Resumen ejecutivo

Ocean digitaliza la consulta de servicios de belleza, disponibilidad, reservas y seguimiento de pagos. El cliente Flutter comparte una base de código para navegador y aplicaciones móviles; Firebase Authentication administra la identidad, Supabase conserva datos de negocio y almacenamiento, y NestJS integra la sesión autorizada y los pagos. La decisión fundamental de arquitectura es separar la presentación, la identidad y las operaciones de negocio que requieren autorización: la apariencia de una pantalla no es una frontera de seguridad y una selección de horario no equivale a una reserva confirmada.

La entrega integra en la rama principal una interfaz más clara y adaptable, un catálogo con exploración y búsqueda, una secuencia de reserva guiada y opciones de pago visibles. Se añade una animación web de entrada independiente de la animación nativa, con accesibilidad y pruebas automatizadas. El APK de demostración conserva el mismo flujo de consulta y reserva, pero bloquea el inicio del checkout electrónico desde el cliente mediante configuración de compilación. Se emplean cuentas y datos de desarrollo autorizados.

| Indicador verificable | Resultado |
|---|---|
| Integración del cliente | PR #2 fusionada en main; commit 86b7ec2fca75867283a225b244c7cbc64f939974 |
| Código validado antes de integrar | 4607fb678f6be426b1dbeaacc72f0600d09f9fd8 |
| Web automatizada | 12 pruebas aprobadas, 1 omitida intencionalmente; build correcto |
| Android automatizado | 5 pruebas aprobadas; APK universal firmado para demo |
| API automatizada | 30 pruebas aprobadas de 30, 3 suites; compilación NestJS correcta |
| Nueva animación | 5 pruebas incluidas en las 12 pruebas web |
| Hosting y dispositivos | No se acredita despliegue nuevo, instalación física ni prueba iOS actual |
| Responsabilidad social | Se mantendrá el expediente académico separado hasta obtener encuestas y firmas reales |

La validación se repitió directamente sobre el commit de integración en main (ejecución 47747217736) con los mismos resultados de pruebas y compilaciones. Los resultados se sustentan en ejecuciones de GitHub Actions, no en opiniones de usuarios. Las verificaciones de interfaz y API son complementarias; contar pruebas ejecutadas en plataformas distintas no permite calcular satisfacción, cobertura global ni seguridad integral. Los resultados de octubre se consideran históricos. Este informe distingue el comportamiento implementado, lo efectivamente verificado y las pruebas pendientes.

## 2. Objetivos, alcance y criterios de entrega

El objetivo de la versión es reducir la carga cognitiva durante el recorrido acceso → catálogo → disponibilidad → reserva → pago, sin reemplazar las reglas de la aplicación ni modificar la infraestructura de producción. En pantallas grandes se aprovecha el espacio horizontal, mientras que en pantallas pequeñas se prioriza lectura, navegación inferior y controles al alcance. El acceso web incorpora movimiento breve para dar identidad visual; el movimiento es opcional según las preferencias de accesibilidad del sistema.

| Objetivo | Criterio de aceptación técnico |
|---|---|
| O1. Usabilidad adaptable | Distribución distinta en escritorio y móvil; sin errores de desbordamiento en las dimensiones probadas. |
| O2. Descubrimiento | Búsqueda, categorías visibles, precios y duración con acceso explícito a horarios. |
| O3. Reserva comprensible | Fecha, especialista y horario identificados; no permite avanzar con selección incompleta. |
| O4. Pago comprensible | Opciones reconocibles sin carrusel; resumen de cita y estado sin confundir elección con cobro. |
| O5. Animación web | Revelado de marca/formulario en 850 ms, sin movimiento si se solicita reducción y sin reinicio por actualización ordinaria. |
| O6. Conservar móvil | Código de animación nativa intacto; compilación Android validada. |
| O7. Distribución | Artefactos reproducibles por CI; APK con firma verificable; main actualizado. |
| O8. Mantenimiento | Fuente técnica independiente, trazabilidad de commits, evidencias y procedimientos. |

Fuera del alcance de esta entrega: rediseñar la base de datos, cambiar las políticas de producción, habilitar cargos reales, publicar aplicación en tiendas, modificar credenciales o ejecutar un despliegue de Firebase Hosting. Tampoco se incluyen datos personales de beneficiarios ni se inventan resultados para la evaluación universitaria. La revisión de la interfaz se integró de forma explícita, pero la rama de capturas con datos ilustrativos permanece aislada y no forma parte de main.

La versión semántica del proyecto móvil permanece 1.0.0+1. El término edición 2.0 identifica este documento y el conjunto de mejoras, no un cambio del versionCode o una publicación comercial.

## 3. Arquitectura de solución

La arquitectura emplea cuatro responsabilidades coordinadas. El cliente contiene los widgets, rutas, estado y adaptadores de red; Firebase emite credenciales de identidad; Supabase ejecuta consultas y funciones controladas por permisos; NestJS comprueba la sesión y media la interacción con el proveedor de pagos. Cada componente se puede diagnosticar por separado, aunque los recorridos funcionales requieren disponibilidad conjunta.

<!-- diagram:architecture -->

```mermaid
flowchart LR
  C[Cliente Flutter] --> F[Firebase Authentication]
  C --> S[Supabase / PostgreSQL]
  C --> A[NestJS API]
  F --> S
  F --> A
  A --> S
  A --> P[Culqi]
  S --> I[Storage de imágenes]
```

| Componente | Responsabilidad | Tecnología |
|---|---|---|
| Cliente multiplataforma | Pantallas, navegación, estado, validación de formularios, presentación de errores | Flutter / Dart / Riverpod / GoRouter |
| Identidad | Inicio de sesión, recuperación y verificación de correo, token firmado | Firebase Authentication y Firebase Admin |
| Persistencia de negocio | Catálogo, perfiles, agenda, citas, favoritos, eventos, pagos | PostgreSQL / Supabase / RLS / RPC |
| Archivos | Imágenes de servicios | Supabase Storage, bucket spa-services |
| API | Sesión autenticada, endpoints de pagos, sesión de checkout, reconciliación | NestJS / TypeScript / Node.js |
| Pago electrónico | Tokenización y autenticación 3DS según operación | Culqi, mediante integración de API |
| Distribución | Compilación web y APK; publicación separada | GitHub Actions; Firebase Hosting |

### 3.1 Límites de confianza

El navegador y el teléfono son entornos no confiables para decisiones de autorización. La aplicación puede deshabilitar un botón o revisar un campo para mejorar la experiencia, pero las acciones deben volver a verificarse en el backend o en funciones de base de datos. El token de Firebase vincula la sesión al usuario; la base de datos aplica políticas y funciones específicas. La clave publicable de Supabase no debe confundirse con las claves administrativas. Las credenciales de servicio permanecen fuera del cliente y del repositorio público.

La API de pago no debe aceptar importes, propietarios o roles elegidos por el cliente como verdad financiera. El identificador de cita es la referencia de una operación que se consulta y valida en servidor. El resultado del proveedor debe reconciliarse con el intento persistido. La vista de checkout reduce exposición directa de la aplicación a datos de tarjeta: los elementos de pago se gestionan con el proveedor, no con almacenamiento de tarjeta propio. Esto no constituye certificación PCI ni una auditoría de terceros.

### 3.2 Flujo y fallos entre servicios

Una interrupción de Firebase impide validar una sesión; una caída de Supabase afecta catálogo, perfil o agenda; una falla de NestJS dificulta la preparación de sesión o pagos; y una indisponibilidad de Culqi no equivale a la pérdida de las citas ya registradas. Cada fallo requiere mensaje útil y posibilidad de recuperar la operación, sin mostrar excepciones internas ni duplicar reservas o cobros.

El endpoint de salud verifica que responde la aplicación API. No garantiza, por sí solo, acceso a la base de datos, disponibilidad de Culqi ni funcionamiento de un flujo de negocio completo. La verificación operativa debe combinar salud básica, una consulta autorizada y pruebas integradas en entorno de desarrollo.

## 4. Estructura del código y dependencias

El repositorio cliente organiza el código por características. La aplicación inicializa Firebase y Supabase, configura el contexto de proveedores y crea MaterialApp.router. Las pantallas de cada dominio consumen servicios y proveedores en lugar de manejar toda la red desde widgets. La navegación depende de la sesión; los cambios visuales de diciembre se concentran en presentación y pruebas.

| Elemento | Función técnica |
|---|---|
| lib/main.dart | Inicio de Firebase, Supabase, proveedores y árbol de aplicación. |
| lib/features/auth | Acceso, registro, recuperación, verificación y estado de sesión. |
| lib/features/auth/presentation/animations | Animaciones de acceso. OceanWebEntrance exclusiva de la web. |
| lib/features/… | Catálogo, perfil, disponibilidad, citas y experiencia de pago por dominios. |
| test/ | Pruebas automatizadas de comportamiento y composición de widgets. |
| android/ | Configuración nativa, permisos, Gradle, empaquetado y firma. |
| web/ | Entrada web y recursos usados por la compilación. |
| .github/workflows/ | Automatización de compilación, pruebas y artefactos. |
| docs/INFORME_TECNICO_OCEAN.md | Fuente de esta documentación. |

La estructura de la API es modular: Auth, Payments y Health agrupados en AppModule. El archivo src/main.ts configura la validación global y seguridad HTTP. El controlador recibe solicitudes, aplica validaciones de DTO y delega al servicio de pagos; la persistencia y el proveedor se coordinan desde la lógica de aplicación. Las pruebas Jest cubren lógica específica sin requerir transacciones financieras reales.

| Dependencia | Versión o restricción revisada | Propósito |
|---|---|---|
| Flutter | 3.47.5 | SDK usado en compilaciones CI |
| Dart | ^3.13.4 | Restricción pubspec |
| Riverpod | 3.4.3 | Estado y dependencias |
| GoRouter | 18.0.2 | Navegación declarativa |
| Firebase Core / Auth | ^4.15.0 / ^6.7.0 | Inicialización e identidad |
| supabase_flutter | 2.18.0 | Datos, RPC y almacenamiento |
| http | ^1.6.0 | HTTP |
| flutter_map / latlong2 | 8.3.2 / 0.10.1 | Mapas y coordenadas |
| image_picker / url_launcher | 1.2.4 / 6.3.3 | Selección de imágenes y enlaces |
| JDK | 17 | Compilación Android |
| Gradle / AGP / Kotlin | 9.3.1 / 9.1.0 / 2.4.0 | Herramientas Android |
| NestJS / TypeScript | ^11.0.1 / ^5.7.3 | API |
| Firebase Admin / Helmet | 14.5.0 / ^8.3.0 | Identidad y cabeceras |
| Jest | ^30.0.0 | Pruebas API; Node 24 en verificación |

Las restricciones de dependencias indican la intención declarada; los archivos lock determinan resolución concreta. Cambiar versiones sin revisar incompatibilidades de Flutter, Firebase o Gradle puede romper compilaciones. Se recomienda actualizar en ramas separadas con pruebas y revisión del lock.

## 5. Identidad, sesión y navegación

### 5.1 Inicio y sincronización

Al iniciar la aplicación se configura Firebase. En web se espera el primer estado de autenticación para evitar decidir rutas antes de reconstruir la sesión persistida. Supabase se inicializa con clave publicable y una función de acceso que solicita el ID token del usuario actual. Después de esperar el token, se verifica que el UID no cambió, reduciendo la posibilidad de que una respuesta antigua pertenezca a la sesión anterior.

El proveedor de sesión API llama POST /auth/session con Bearer ID token. El servidor verifica la autenticidad del token con Firebase Admin y revisa la cuenta y la verificación de correo; el cliente recibe información de sesión y una indicación de si requiere refrescar el token. Si se actualizan claims, se refresca antes de operar con datos protegidos. Se verifica coherencia del UID y el rol autorizado antes de continuar. Las operaciones de red se manejan con límites de espera; el cliente API contempla 90 segundos y la obtención de token 20 segundos.

<!-- diagram:session -->

```mermaid
sequenceDiagram
  participant C as Cliente Flutter
  participant F as Firebase Auth
  participant A as API NestJS
  participant S as Supabase
  C->>F: Autenticar y obtener ID token
  C->>A: POST /auth/session, Bearer
  A->>F: Verificar ID token y cuenta
  A-->>C: Sesión y necesidad de refresh
  C->>F: Refrescar token si procede
  C->>S: Datos y RPC con token
```

### 5.2 Navegación y escenarios

| Ruta | Finalidad |
|---|---|
| /splash | Estado inicial o transición de sesión. |
| /login | Acceso a una cuenta existente. |
| /register | Creación de cuenta. |
| /verify-email | Paso para completar verificación de correo. |
| /recover | Recuperación del acceso. |
| /home | Experiencia autenticada: catálogo, citas y perfil. |

Las redirecciones consideran el estado de sesión y correo verificado. Al cerrar sesión se reinician controladores correspondientes; la interfaz no debe reutilizar datos del usuario saliente. Los errores de credenciales o verificación deben producir mensajes apropiados y no filtrar información interna. La autorización de operaciones sigue siendo responsabilidad del servidor y de la base de datos, incluso cuando una ruta cliente está protegida.

El mecanismo de identidad no emplea Supabase Auth como proveedor principal. Supabase recibe la credencial emitida para el usuario autenticado por Firebase, de acuerdo con la integración configurada. Un perfil de cliente y una cuenta de personal no representan automáticamente la misma autoridad: el rol de administración debe verificarse a través de las reglas correspondientes y no deducirse del aspecto de la pantalla.

## 6. Datos, almacenamiento y consistencia

El modelo que se describe es lógico, derivado de la documentación y del código revisado, no un volcado del esquema activo. No se publican datos de trabajadores, clientes, tokens ni valores de configuración sensibles. Los scripts de seguridad del repositorio API son ajustes incrementales, no una migración inicial completa.

<!-- diagram:data -->

```mermaid
flowchart TD
  CAT[Categorías] --> SV[Servicios]
  SV --> IMG[Imágenes]
  SV --> AP[Citas]
  PRO[Perfiles] --> AP
  ESP[Especialistas] --> AP
  ESP --> AG[Agenda y ausencias]
  AP --> PAY[Pagos]
  AP --> EV[Eventos de cita]
  PAY --> PE[Eventos de pago]
```

| Entidad | Responsabilidad y relación lógica |
|---|---|
| categories | Clasifica services mediante category_id. |
| services | Servicio activo, información pública, precio y duración; se muestra en el catálogo. |
| service_images | Imágenes asociadas al servicio, orden por sort_order, desempate por identificador. |
| profiles | Datos del usuario vinculados a la identidad; nombre y teléfono. |
| service_favorites | Asociación usuario-servicio, gestionada por el cliente autorizado. |
| specialists / locations | Personal y local; relación de specialist con location_id. |
| weekly_hours / time_off | Horario de trabajo y ausencias; bases de disponibilidad calculada. |
| staff_accounts | Gestión de acceso de personal y permisos específicos. |
| appointments | Cita y su ciclo de vida; relación lógica con cliente, servicio y especialista. |
| appointment_events | Historial de eventos de cita. |
| payments / payment_events | Estado de intento/pago y registro de eventos. |
| promotions | Entidad referida en documentación histórica; no se valida un recorrido completo de promociones. |

### 6.1 Catálogo e imágenes

CatalogService carga servicios activos junto con categoría e imágenes. El cliente obtiene URLs públicas de objetos permitidos del bucket spa-services y ordena la galería de manera determinista. El dinero se representa en céntimos en el dominio cuando corresponde y se presenta en soles. Para servicios cuyo importe o duración son mínimos o estimados, la etiqueta debe conservar esa semántica; no prometer una cotización definitiva por una cifra de catálogo.

Favoritos se gestionan por usuario, con control de identidad antes y después de operaciones asíncronas y bloqueo temporal durante el cambio. Una inserción duplicada con error PostgreSQL 23505 puede interpretarse de forma idempotente para no convertir una acción ya efectiva en incidente. En cambio, un error de permiso o red no debe ocultarse como éxito.

### 6.2 Principios de integridad

La disponibilidad es una proyección de reglas; horarios en pantalla no son inventario reservado. El cliente consulta el servidor y revalida elecciones cuando cambia la disponibilidad. La función de reserva debe decidir si la cita puede existir en el momento de confirmación, aun si otro usuario seleccionó el mismo espacio antes. Es necesaria una prueba concurrente contra el entorno autorizado para demostrar la protección efectiva.

La edición de perfil debe limitarse al propietario autorizado. Una imagen pública del catálogo no implica que la escritura o sustitución sea pública. El control de rutas de los objetos y los servicios existentes reduce archivos no asociados y evita permisos demasiado amplios. La confirmación de pagos y los eventos de cita se deben interpretar según su estado, no por la última pantalla visitada.

## 7. Sistema visual y diseño responsive

La interfaz se reorganizó para reducir navegación oculta, hacer visibles las decisiones y mantener contenido legible. Se conserva la identidad del negocio; no se agregan servicios ficticios a la base de producción. Los datos de las capturas son ilustrativos y pertenecen exclusivamente a una rama de vista previa. El diseño aprovecha la geometría disponible en vez de crear dos aplicaciones separadas.

| Regla de composición | Comportamiento |
|---|---|
| Web de escritorio, ancho ≥ 950 px | Inicio de sesión en dos paneles; navegación lateral de 216 px y contenido limitado a 1280 px. |
| Pantalla compacta | Navegación inferior y estructura vertical con desplazamiento. |
| Catálogo, ancho disponible < 300 px | 1 columna. |
| Catálogo, ancho disponible 300–759 px | 2 columnas. |
| Catálogo, ancho disponible 760–1079 px | 3 columnas. |
| Catálogo, ancho disponible ≥ 1080 px | 4 columnas. |
| Separación de catálogo | 12 px en ancho < 600 px; 20 px en anchos mayores. |
| Disponibilidad y pago | Opciones en paralelo con espacio suficiente; apiladas en móvil; resumen centrado. |

La rejilla depende de la anchura realmente disponible en la región de contenido, no únicamente del tamaño del monitor. En escritorio, un menú lateral reduce el espacio del catálogo. En móvil se evita imponer la rejilla de escritorio. Los chips de categoría pueden envolver la línea, el buscador puede limpiarse y los filtros pueden reiniciarse. El recuento de servicios ayuda a identificar el resultado de búsqueda sin obligar al usuario a navegar hacia otra pantalla.

En las tarjetas se priorizan fotografía, nombre, categoría, precio, duración y acción Ver horarios. La imagen identifica visualmente el servicio, pero la acción explícita indica cómo avanzar. En la ficha de escritorio se organizan galería e información a un lado, disponibilidad al otro; en móvil, el orden vertical mantiene la lectura natural. El pago deja de depender de un carrusel para descubrir alternativas.

<!-- figure:01_web_acceso.png|Figura 1. Acceso web de escritorio en dos paneles. Captura de la vista previa anterior a incorporar el movimiento; la geometría visual se conserva. -->

> Evidencia visual: Figura 1. Acceso web de escritorio en dos paneles. Captura de la vista previa anterior a incorporar el movimiento; la geometría visual se conserva. [Artefacto de capturas](https://github.com/joel21212123/ocean-spa/actions/runs/47728736923/artifacts/16020757079).
<!-- figure:02_web_catalogo.png|Figura 2. Catálogo web con filtros, búsqueda, navegación lateral y tarjetas. Datos ilustrativos en rama de capturas. -->

> Evidencia visual: Figura 2. Catálogo web con filtros, búsqueda, navegación lateral y tarjetas. Datos ilustrativos en rama de capturas. [Artefacto de capturas](https://github.com/joel21212123/ocean-spa/actions/runs/47728736923/artifacts/16020757079).

### 7.1 Recorrido visual de reserva y pago

Las decisiones se presentan como un flujo numerado: primero fecha, después especialista y finalmente horario. El botón final solo queda disponible con selecciones válidas. Estas ayudas no sustituyen las verificaciones en servidor. Las opciones de pago se presentan con texto y controles que permiten identificar alternativa local o electrónica cuando corresponda; en demo solo se permite la operación local desde la interfaz.

<!-- figure:03_web_reserva.png|Figura 3. Ficha de servicio y pasos de disponibilidad en escritorio; ilustración de interfaz, no reserva real. -->

> Evidencia visual: Figura 3. Ficha de servicio y pasos de disponibilidad en escritorio; ilustración de interfaz, no reserva real. [Artefacto de capturas](https://github.com/joel21212123/ocean-spa/actions/runs/47728736923/artifacts/16020757079).
<!-- figure:04_web_pago.png|Figura 4. Resumen y alternativas de pago en la versión web de vista previa; no representa un cobro. -->

> Evidencia visual: Figura 4. Resumen y alternativas de pago en la versión web de vista previa; no representa un cobro. [Artefacto de capturas](https://github.com/joel21212123/ocean-spa/actions/runs/47728736923/artifacts/16020757079).

### 7.2 Equivalencia de experiencia en celular

En formato móvil se mantiene la navegación inferior y el contenido se organiza según anchura. La marca, nombres de servicios, pasos de disponibilidad y estado después de reservar conservan una terminología común. No se elimina la animación original de acceso de Android/iOS. Las capturas a continuación se obtuvieron con un navegador configurado a 390 × 844 px; sirven para revisar el aspecto responsive móvil, pero no demuestran una instalación en Android ni funcionamiento físico de sensores o pantalla táctil.

<!-- figure:Ocean_Celular_v2.png|Figura 5. Cuatro pantallas de la vista móvil: acceso, catálogo, horarios y pago. Capturas reales de un navegador de vista previa con datos sintéticos, no del APK instalado. -->

> Evidencia visual: Figura 5. Cuatro pantallas de la vista móvil: acceso, catálogo, horarios y pago. Capturas reales de un navegador de vista previa con datos sintéticos, no del APK instalado. [Artefacto de capturas](https://github.com/joel21212123/ocean-spa/actions/runs/47728736923/artifacts/16020757079).

## 8. Nueva animación de acceso exclusiva para web

La animación es un componente reutilizable, independiente de autenticación, rutas y red. El nuevo archivo es lib/features/auth/presentation/animations/ocean_web_entrance.dart. La selección de plataforma se realiza con kIsWeb: web usa OceanWebEntrance y Android/iOS conservan LoginAnimation. El intervalo total de 850 ms se eligió para mostrar la transición de identidad visual sin bloquear el formulario con una pantalla de espera o una animación infinita.

| Parámetro | Valor y significado |
|---|---|
| Duración global | 850 ms; una línea de tiempo por widget. |
| Panel marca | delayFraction = 0; desplazamiento (−28, 10) px. |
| Panel formulario | delayFraction = 0,22; inicio relativo ~187 ms; desplazamiento (28, 12) px. |
| Web compacta | Desplazamiento por defecto (0, 22) px. |
| Interpolación | Curves.easeOutCubic sobre avance local. |
| Opacidad | 0,18 inicial a 1,0 al final. |
| Accesibilidad | disableAnimations o accessibleNavigation devuelve el hijo sin transición. |
| Móvil nativo | LoginAnimation original, 450 ms; no se reemplaza. |

Para cada panel se normaliza el tiempo global t al rango 0–1. El tiempo local se calcula como (t − d)/(1 − d), recortado a 0–1, donde d es su retraso relativo. Se aplica easeOutCubic para que el desplazamiento se desacelere al final. La opacidad toma el valor 0,18 + 0,82 × avance suavizado, y la traslación es el vector inicial multiplicado por (1 − avance suavizado). El estado final coincide con la posición natural del widget, por lo que la animación no introduce nuevos tamaños ni afecta sus datos.

<!-- diagram:animation -->

```mermaid
flowchart LR
  A["0 ms: marca 0,18"] --> B["187 ms: comienza formulario"]
  B --> C["850 ms: ambos visibles y en posición"]
  D["Movimiento reducido / navegación accesible"] --> C
```

El TweenAnimationBuilder recibe el hijo por separado y evita que la animación deba reconstruir todo el contenido en cada cuadro. El movimiento tiene principio y final, no requiere paquetes adicionales ni usa red. Un cambio ordinario de estado conserva la animación terminada si el widget conserva su identidad. Salir de la página y volver a crear el widget puede producir una nueva entrada; este es un comportamiento esperado, no una animación repetitiva.

Se verificaron cinco escenarios: opacidad inicial/progreso/final; retraso del formulario respecto a la marca; reducción de movimiento; navegación accesible; actualización de estado sin reiniciar entrada concluida. Estas pruebas validan comportamiento funcional, no una medición de FPS, consumo de batería, tiempo real de render en todos los navegadores o cumplimiento completo de accesibilidad. La observación física y la evaluación con lector de pantalla permanecen pendientes.

## 9. Flujo de reserva y disponibilidad

La disponibilidad ocupa una posición central: no basta con listar servicios si el cliente no puede saber quién atiende y cuándo. El cliente consulta get_service_availability con el servicio y la fecha; el servidor devuelve las opciones calculadas. La fecha se interpreta con referencia de Perú (UTC−5), con horizonte de consulta de hasta 90 días en la interfaz. La vista puede refrescar cada 30 segundos cuando está activa, evita consultas superpuestas y revalida la selección.

<!-- diagram:booking -->

```mermaid
flowchart LR
  S[Servicio] --> D[Fecha]
  D --> E[Especialista]
  E --> H[Horario]
  H --> R{RPC reserva válida}
  R -- Sí --> C[Cita y estado]
  R -- No --> D
  C --> P[Modalidad de pago]
```

### 9.1 Secuencia de estados

1. Elegir servicio: cargar descripción, precio/duración y datos relevantes.
2. Elegir fecha válida: reiniciar selección incompatible y consultar disponibilidad.
3. Elegir especialista: filtrar horarios disponibles para el especialista actual.
4. Elegir horario: mostrar inicio y fin; ordenar y eliminar duplicados cuando corresponda.
5. Confirmar: verificar perfil requerido, selección completa y bloqueo mientras se envía la operación.
6. Invocar ocean_reserve; solo una confirmación de servidor implica una cita persistida.
7. Actualizar lista y obtener información del pago; mostrar estado real y alternativas permitidas.

Se presentan inicialmente seis horarios y se puede mostrar más. Si una actualización elimina el horario seleccionado, debe invalidarse antes de confirmar. Si el servidor rechaza por falta de disponibilidad, se informa al cliente y se recarga la agenda; no se considera ganada una reserva por el mero acto de seleccionar.

| Operación RPC | Uso |
|---|---|
| get_service_availability | Consultar disponibilidad calculada por servicio y fecha. |
| ocean_reserve | Crear reserva mediante operación de negocio controlada. |
| ocean_citas_list | Consultar citas visibles para el usuario. |
| ocean_cita_action | Ejecutar una acción permitida sobre una cita. |
| ocean_payment_local | Registrar el flujo de pago local según reglas. |
| ocean_payment_status | Consultar estado de pago asociado. |

No se reproducen aquí cuerpos completos de las funciones ni un esquema SQL de instalación. La RPC exacta y sus permisos dependen del entorno configurado. Verificar políticas y funciones antes de migrar. El cambio del cliente no aplica SQL ni concede permisos.

### 9.2 Citas y estados

Es fundamental separar estados de la cita y estados de pago. Un pago registrado no necesariamente significa atención realizada. Una elección de pago local no demuestra por sí sola que se recibió dinero. Confirmación de recepción, seguimiento y atención forman parte del proceso administrativo. El historial técnico anterior documentó una confirmación manual de S/ 130, pero no se repite ni se registra como nueva evidencia de esta entrega.

Las acciones de modificación, cancelación o atención deben obedecer reglas de autorización y estado actual. Las pruebas que simulan un botón no sustituyen una validación simultánea desde dos cuentas sobre horarios en producción. Cuando el usuario abandona una pantalla durante una operación, el frontend debe recuperar el estado del servidor al regresar.

## 10. Sistema de pagos e integración API

La API NestJS representa la capa de coordinación entre identidad, datos de reserva y Culqi. La pantalla de pago permite modalidades compatibles con la configuración. Seleccionar una modalidad no equivale a un cargo. En un flujo electrónico, se autenticará al usuario, comprobará la propiedad de la cita y obtendrá el importe del servidor; el checkout opera mediante una sesión limitada en el tiempo. La tokenización del proveedor y la autenticación 3DS cuando se solicita deben culminar en un resultado reconciliado, no en un estado deducido del retorno visual.

<!-- diagram:payment -->

```mermaid
flowchart LR
  C[Cita] --> L[Pago local]
  C --> E[Checkout en variante normal]
  E --> P[Proveedor y 3DS]
  L --> S[Estado persistido]
  P --> S
  S --> R[Consulta y conciliación]
```

| Método y ruta | Entrada / control | Finalidad |
|---|---|---|
| POST /auth/session | Bearer ID token Firebase | Validación de sesión y claims necesarios. |
| GET /health | Consulta de salud | Comprobar respuesta básica de API. |
| GET /payments/appointments/:id | Bearer, UUID válido, identidad | Resumen de pago de cita autorizada. |
| POST /payments/appointments/:id/checkout | Bearer, UUID válido | Crear sesión de checkout controlada. |
| GET /payments/checkout | Página HTML, nonce CSP, no-store | Mostrar integración web de pago. |
| POST /payments/session | Sesión limitada, DTO validado | Cargar contexto de checkout. |
| POST /payments/charge | Sesión, source, device, autenticación 3DS opcional | Intentar cargo según modo y reglas de negocio. |
| POST /payments/status | Sesión | Recuperar estado del intento. |
| POST /payments/webhook | Identificador de evento validado | Consultar y procesar evento del proveedor. |

Los endpoints de cita validan UUID y la presencia de un encabezado Bearer de tamaño limitado. El controlador valida el formato del origen tkn/ype, modo test/live y longitud. El código contiene validaciones de sesión, campos de 3DS y modo del intento. La sesión se protege con firma y vencimiento; el importe nace del dato persistido y la reclamación del intento debe suceder bajo control del servidor. El webhook utiliza el identificador validado para consultar al proveedor: el cuerpo del evento no se trata como prueba indiscriminada de cobro.

### 10.1 Manejo de errores de pago

En caso de timeout o interrupción después de iniciar un cargo, la aplicación debe consultar el estado antes de reintentar. Un resultado incierto no significa rechazo definitivo. Debe distinguirse autenticación 3DS pendiente, cargo aprobado, cargo rechazado, sesión vencida y operación no autorizada. Si se requiere conciliación, el registro de eventos y el identificador de proveedor son útiles sin exponer datos financieros privados. Los reembolsos y escenarios de disputa deben probarse solo en entornos autorizados y con documentación operacional.

Los flags del proveedor separan test/live. El modo en servidor, las credenciales compatibles y la habilitación explícita de pagos reales deben concordar. En esta entrega no se activaron pagos reales ni se invocó una transacción comercial. El APK demo compila con OCEAN_DEMO=true para ocultar y bloquear el inicio de checkout desde la interfaz. Esta es una medida de presentación y prevención de uso accidental, no un mecanismo que impida a un tercero llamar directamente a la API. La autorización del servidor y la configuración del entorno siguen siendo indispensables.

## 11. Seguridad, privacidad y controles vigentes

Los controles existentes combinan Firebase, PostgreSQL y la API. Se debe preservar la separación de privilegios durante cualquier actualización de diseño. No basta con que una página esté oculta; deben negarse explícitamente las operaciones de usuarios sin permisos.

| Riesgo | Control observado | Validación o límite |
|---|---|---|
| Token inválido o cuenta no verificada | Firebase Admin verifica ID token y cuenta; email verificado para sesión/pagos | Pruebas integradas negativas pendientes. |
| Acceso a cita ajena | Identidad autenticada y consulta de cita por propietario | Probar dos cuentas y UUID ajeno. |
| Rol administrativo falsificado | Validación de claims/identidad y reglas específicas de personal | No atribuir rol por interfaz. |
| Lectura de motivos privados de agenda | Restricción de lectura directa a administración; RPC de disponibilidad calculada | Ajuste documentado en octubre, no reejecutado. |
| Escritura de imagen indebida | Validación de ruta y servicio existente en Storage | Verificar con usuario no administrador. |
| Reserva directa fuera del flujo | Acceso cliente a book_service retirado; ocean_reserve conserva acceso interno | Validar permisos y concurrencia. |
| Token test/live incompatible | Validación de token del mismo modo antes de claim de intento | Cubierto por pruebas de API de modo. |
| Datos malformados | DTO global con whitelist, forbidNonWhitelisted, transform | Complementar con pruebas de entradas inválidas. |
| Origen web no autorizado | CORS con comparación exacta de orígenes aceptados | Suites Jest de CORS ejecutadas. |
| Inyección de script en checkout | CSP con nonce, no-store, no-referrer y cabeceras Helmet | Revisión focalizada; no certificación. |
| Exposición de credenciales | Configuración sensible en entorno servidor; no en APK/HTML/git | Rotar si se detecta exposición; no publicar .env. |

Se aplica ValidationPipe con whitelist y rechazo de campos desconocidos, transformación y respuestas que evitan exponer objeto/valor de validación. CORS admite orígenes HTTPS configurados y HTTP local en localhost/127.0.0.1 según las reglas implementadas, sin caminos dentro de la definición de origen; GET, POST, OPTIONS y encabezados requeridos. No se emplea CORS como sustituto de autenticación. Helmet configura cabeceras de seguridad; el checkout define CSP específica y política de caché y referrer.

### 11.1 Ajustes históricos de Supabase

La carpeta sql/seguridad_20261029 contiene cuatro ajustes y una verificación. Las correcciones restringieron motivos privados de agenda, validaron rutas de imágenes, retiraron la llamada directa de reserva y controlaron compatibilidad de modo de pago antes de reclamar el intento. La documentación declara que se aplicaron y comprobaron el 29 de octubre; el informe presente no ejecutó SQL ni comprobó una conexión viva a Supabase. No deben aplicarse como si fueran el esquema completo de una base vacía.

### 11.2 Manejo de información personal

El almacenamiento de datos de beneficiarios, firmas y eventuales documentos RSU tiene otra finalidad y régimen de acceso. No se deben incorporar DNI, teléfonos personales, firmas, encuestas escaneadas o listados universitarios a un repositorio público. Mantener el expediente académico separado, con consentimiento y acceso limitado. Para demo, utilizar cuentas autorizadas y datos de prueba; limpiar información temporal de forma controlada si corresponde. No utilizar datos sintéticos como respuestas reales ni confundir capturas de interfaz con constatación del beneficio social.

## 12. Compilación, configuración y reproducción

El cliente se compila con Flutter 3.47.5. La automatización conserva dos trabajos independientes, web y Android, para diferenciar problemas en front-end navegador y empaquetado nativo. El entorno de Android utiliza Java 17. La compilación valida dependencias, ejecuta pruebas, crea el artefacto y verifica el resultado. Los comandos siguientes indican la reproducción local desde el repositorio autorizado; no incluyen credenciales.

```bash
git clone https://github.com/joel21212123/ocean-spa.git
cd ocean-spa
git checkout main
flutter --version
flutter pub get
flutter test
flutter build web --release
flutter build apk --release --dart-define=OCEAN_DEMO=true
```

Para reproducir exactamente la versión de código validada, seleccionar 4607fb678f6be426b1dbeaacc72f0600d09f9fd8 o el merge 86b7ec2fca75867283a225b244c7cbc64f939974. Un git checkout main futuro puede contener cambios adicionales. La compilación CI de demo también ajusta la etiqueta visible a Ocean Demo en su espacio de trabajo, sin cambiar permanentemente el nombre en las fuentes principales. El identificador Android permanece com.oceanbeautyspa.ocean_spa; se conserva la integración de Firebase existente.

La API se verifica desde el repositorio autorizado. El flujo de verificación de este informe vive en verificacion/informe-tecnico, una rama aislada con un workflow de pruebas que no cambia la lógica de negocio ni el main de la API.

```bash
git clone https://github.com/joel21212123/ocean-api.git
cd ocean-api
npm ci
npm run build
npm test -- --runInBand
```

El arranque real necesita la configuración de entorno del proyecto, Firebase Admin, acceso a datos y configuración de pagos que corresponda. No copiar valores de producción a un equipo de demo. No almacenar claves en el código. Los comandos de compilación y pruebas no constituyen despliegue; para servir web local, se puede usar flutter run -d chrome en desarrollo y revisar el comportamiento con las cuentas y servicios autorizados.

### 12.1 Artefactos y firma

| Artefacto de la ejecución validada | Identificador y tamaño |
|---|---|
| Ocean-Web-Responsive | 16020868222; ZIP 15.107.441 bytes. Contiene build/web. |
| Ocean-Demo-Android | 16020369095; ZIP 29.221.947 bytes. APK universal ~62,2 MB sin comprimir. |
| Firma APK | Verificación APK Signature Scheme v2 correcta; archivo ZIP interno íntegro. |
| Integridad | Archivo SHA256SUMS.txt dentro del paquete de demo; comprobar antes de instalar. |

Los artefactos nuevos generados directamente desde main son Ocean-Web-Responsive (16028497447, 15.107.442 bytes de ZIP, digest sha256:2e3a11b61415a9ea71655df257a759a1de7c56e0c0a4552c7f0585808d3f2d56) y Ocean-Demo-Android (16029006378, 29.221.956 bytes de ZIP, digest sha256:7e91dec75e775a81aa34fe0778f7c6b1d7438bffef0b2fc5b01b853ec9c4ac8f). Se recomiendan estos artefactos para la entrega. Ambos vencen el 7 de marzo de 2027 UTC. La firma v2 y la integridad del APK se verificaron también en esta segunda ejecución.

Los digests de archivo ZIP registrados por Actions no son el hash del APK extraído. El ZIP de web tiene digest sha256:bf87701f7a265e29fd44f4c27a87589a86371238121bfc93d6a1c4fa537d91d5 y el ZIP Android sha256:e60537048a9456c6768569d68d2356f46b1fb431ce254939628ebf567c9c18ef. Los archivos de acciones tienen vencimiento registrado el 7 de marzo de 2027 UTC; descargar previamente o reconstruir desde el commit validado. La firma es de demostración, no de publicación comercial. El instalador no distribuye una versión iOS.

## 13. Evidencias y pruebas automatizadas

La ejecución 47729718635, correspondiente al último código de revisión, finalizó ambos trabajos exitosamente. Los registros de CI confirman los conteos y la compilación; el backend se verificó por separado en 47729893659. Los trabajos no representan mediciones de satisfacción, rendimiento, seguridad completa ni pruebas en equipos físicos.

| Entorno | Pruebas aprobadas | Omitidas | Resultado adicional |
|---|---:|---:|---|
| Cliente web | 12 | 1 | build/web correcto, artefacto guardado. |
| Cliente Android (demo) | 5 | 0 | APK compilado, firma e integridad verificadas. |
| API NestJS | 30 | 0 | 3 suites aprobadas; npm run build correcto. |

La prueba omitida en web es «la variante de demo no presenta ni selecciona el pago online»: se ejecuta en variante Android de demostración, no en la web normal. No es una falla. El conjunto web incluye navegación y adaptación, pago en los tamaños de 320, 390 y 1200 px, guía de reserva y cinco escenarios de animación. Android ejecuta casos pertinentes para su variante. La ejecución posterior sobre main 47747217736 repitió y confirmó 12 aprobadas/1 omitida en web y 5 aprobadas en Android; ambos builds y artefactos finalizaron correctamente. No sumar repeticiones como si fueran cobertura única. En API se ejecutaron payments.service.spec.ts, web-cors.spec.ts y app.controller.spec.ts. Se observaron 30/30 pruebas, por lo que se aclara la diferencia con el conteo histórico de 19/2 de documentación anterior. El resultado actual coincide con 30/3 documentado para los ajustes de octubre.

<!-- diagram:tests -->

```mermaid
flowchart LR
  CI[CI de revisión y main] --> W["Web: 12 aprobadas; 1 omitida"]
  CI --> A["Android: 5 aprobadas"]
  API[CI independiente API] --> J["Jest: 30 de 30; 3 suites"]
```

Los registros de Android en main muestran advertencias de compatibilidad futura: firebase_auth y firebase_core todavía aplican Kotlin Gradle Plugin; actions/setup-java@v4 está marcado como obsoleto, y algunas acciones basadas en Node 20 se ejecutaron con Node 24. También aparecen avisos de módulos Node obsoletos. No fueron fallos del build; se recomienda una rama de mantenimiento con actualización de dependencias y acciones, revisión de cambios y nueva CI. No se actualizaron durante esta entrega para evitar cambios no relacionados con la animación.

### 13.1 Casos específicos de nueva animación

| ID técnico | Caso de prueba automatizada | Resultado |
|---|---|---|
| AN-01 | Opacidad 0,18 al comenzar, intermedia a 400 ms y 1 al terminar. | Aprobado |
| AN-02 | A 100 ms, marca más visible que formulario retrasado; ambos terminan visibles. | Aprobado |
| AN-03 | Preferencia disableAnimations elimina TweenAnimationBuilder. | Aprobado |
| AN-04 | Preferencia accessibleNavigation elimina la animación. | Aprobado |
| AN-05 | Cambio de estado después de finalizar no reinicia el efecto. | Aprobado |

Las pruebas de animación validan propiedades de widget con tiempo controlado, no prueban reproducción de cada frame en el dispositivo. No hay una medición de la latencia de Firebase, la base de datos ni de la pasarela de pago. Las capturas de interfaz son suficientes para describir la composición estática, no para demostrar el movimiento en vídeo.

### 13.2 Evidencia visual reproducible

Se dispone de ocho capturas de la compilación de vista previa previa a la animación, obtenidas en navegador de escritorio y ancho móvil 390 × 844 px. La rama web/capturas-preview incorpora datos ilustrativos y un acceso de prueba para mostrar pantallas sin una sesión real; no fue fusionada en main. El resultado visual de la última revisión se conserva en el código integrado; no se afirma que los archivos muestren la nueva animación en movimiento. Las imágenes de este documento llevan esta advertencia para prevenir una interpretación errónea.

Fuente de las capturas: ejecución 47728736923, artefacto 16020757079. Las imágenes no contienen firmas ni resultados de participantes. El reporte no usa la captura del build como prueba de reserva, pago real o satisfacción.

## 14. Matriz de validación funcional y plan de aceptación

La siguiente matriz es un plan técnico de regresión de 28 casos para ensayos posteriores, no una copia de los formularios universitarios ni un registro de ejecuciones reales. Los identificadores RT no sustituyen CP01–CP28 del informe de octubre. A = evidencia automatizada parcial o específica en la entrega; P = pendiente de verificación integrada con cuenta y dispositivo. La aprobación automatizada de un componente no acredita la misma operación de extremo a extremo.

| ID | Escenario y criterio observable | Evidencia actual |
|---|---|---|
| RT-01 | Arranque con sesión válida; ruta de inicio correcta. | P |
| RT-02 | Acceso con credenciales correctas y correo verificado. | P |
| RT-03 | Credenciales inválidas producen error sin ingreso. | P |
| RT-04 | Registro de cuenta y correo de verificación. | P |
| RT-05 | Cuenta no verificada no opera como sesión lista. | P |
| RT-06 | Recuperación y cierre de sesión limpian estado. | P |
| RT-07 | Catálogo lista únicamente servicios activos disponibles. | P |
| RT-08 | Buscar texto, limpiar y observar recuento. | P |
| RT-09 | Filtrar categoría y reiniciar. | P |
| RT-10 | Ver precios y duración en ancho compacto y amplio. | A; composición responsive |
| RT-11 | Favoritos persisten para propietario y no se duplican. | P |
| RT-12 | Editar perfil propio, validar valores y permisos. | P |
| RT-13 | Selector fecha → especialista → hora completo. | A; avance de selección |
| RT-14 | No continuar con selección incompleta. | A; widget |
| RT-15 | Consultar agenda real y cambiar fecha. | P |
| RT-16 | Horario desaparece durante refresco; selección se invalida. | P |
| RT-17 | Reservar horario disponible; cita persiste y lista se actualiza. | P |
| RT-18 | Dos cuentas concurren por mismo horario; no doble booking. | P |
| RT-19 | Cita de tercero inaccesible desde otra cuenta. | P |
| RT-20 | Acción de cita autorizada respeta estado. | P |
| RT-21 | Pago local elegido; no confundir con atención. | A parcial; selección de UI |
| RT-22 | Pago local confirmado por administración autorizada. | P |
| RT-23 | Sin desbordamiento y opciones visibles a 320/390/1200 px. | A |
| RT-24 | Nueva animación web y preferencia de movimiento reducido. | A; AN-01 a AN-05 |
| RT-25 | Demo Android no presenta ni inicia checkout en UI. | A |
| RT-26 | Pago test: sesión, cargo, 3DS cuando corresponde. | P; no cargo real |
| RT-27 | Token de modo distinto a intento; se rechaza antes de reclamarlo. | A; API simulada |
| RT-28 | Timeout, webhook y conciliación sin cargo duplicado. | P; prueba integrada |

Para cada prueba manual registrar fecha/hora, versión/commit, cuenta de prueba (alias sin datos personales), entorno, pasos, resultado esperado/observado, estado, evidencia y responsable. Registrar PENDIENTE si no se ejecuta. Para un fallo, conservar identificador de incidencia y pasos reproducibles, no solo una imagen. Si una operación afecta datos, planificar eliminación o reversión autorizada. Evitar ejecutar cargos reales o usar datos de terceros.

### 14.1 Aceptación mínima antes de despliegue

- Probar en Chrome/Edge y navegador móvil real; revisar zoom y teclado, lector de pantalla y preferencia de movimiento reducido.
- Instalar APK demo en dos versiones Android compatibles y verificar inicio, catálogo, agenda y modalidad de pago sin cargos.
- Confirmar funcionamiento de Firebase/Supabase con cuentas de prueba, bordes de autorización y concurrencia de agenda.
- Validar el flujo electrónico en modo test de proveedor; simular rechazo, cancelación, timeout y autenticación cuando sea requerida.
- Registrar casos y evidencia; revisar incidencias; aprobar o detener el despliegue si hay problemas críticos.

## 15. Distribución, publicación y mantenimiento

### 15.1 Instalación de la demo Android

Descargar el artefacto Ocean-Demo-Android de Actions. Descomprimir el archivo ZIP y conservar Ocean-Demo.apk y SHA256SUMS.txt. Verificar la integridad del APK. Para entregarlo a un evaluador que usará Android, enviar el APK directamente; el ZIP es útil como paquete de descarga con el hash, pero Android instala el archivo APK, no el ZIP ni un RAR. No renombrar un ZIP a APK.

Si Android indica que la aplicación no puede instalarse, comprobar espacio, versión del sistema, permisos para instalar desde el origen elegido y compatibilidad de firma. Una versión anterior con el mismo applicationId firmada con otra clave puede impedir la actualización. No desinstalar otra versión sin comprobar si contiene datos locales que se deban conservar; pedir autorización antes de eliminar. Al instalar, habilitar temporalmente la instalación desde la fuente confiable necesaria y volver a deshabilitarla si no se usa. La etiqueta puede ser Ocean Demo. Se requiere Internet y acceso autorizado a desarrollo.

### 15.2 Publicación web

El sitio de desarrollo históricamente identificado es https://ocean-beauty-spa-dev.web.app. La compilación de GitHub Actions produce archivos estáticos; integrar código a main no cambia automáticamente Firebase Hosting. No hay confirmación de despliegue de la nueva versión. Para publicarla, validar primero la selección del proyecto Firebase y la configuración de Hosting, autenticación y orígenes API; emplear el entorno autorizado, evitar sobreescribir producción, comprobar build/web y revisar los rewrites de la aplicación de página única. La operación de publicación requiere autorización y acceso correspondientes.

Una vez publicado por el responsable, comprobar el hash/versionado de recursos, el acceso, la recarga directa de rutas, el back del navegador, el catálogo, los tres pasos de reserva, la reducción de movimiento y la respuesta de API. Si el navegador conserva una versión anterior, revisar caché y service worker. No diagnosticar un problema de base de datos únicamente porque una captura cambia de aspecto.

API histórica: https://ocean-api-u5lr.onrender.com. Su accesibilidad actual y la configuración del entorno no se verificaron en esta operación. Mantener los secretos y los orígenes en configuración de despliegue. Una publicación web solo puede utilizar el modo de pagos que el servidor autorizó.

### 15.3 Reversión

La PR se integró por merge para mantener el historial y la revisión. En caso de regresión crítica, crear una rama correctiva a partir de main, revisar cambios mínimos y ejecutar las pruebas. Si se necesita revertir toda la integración, usar un revert del merge con el padre principal correcto después de revisar qué cambios posteriores dependen de ella; no reescribir historial ni hacer force-push. Un rollback de Hosting es separado del historial Git: restaurar una versión aprobada del sitio si la publicación resultara defectuosa. Base de datos y pagos no se modificaron en este despliegue de código, de modo que no hay una migración de datos que revertir.

## 16. Diagnóstico y registro de incidencias

| Síntoma | Causas a investigar | Acción segura de diagnóstico |
|---|---|---|
| Pantalla de acceso no avanza | Inicialización Firebase, token, correo, API o red | Revisar consola sin copiar ID token; comprobar salud y sesión en entorno autorizado. |
| Acceso web funciona y Android no | Configuración Firebase Android, firma, conectividad | Comparar applicationId, build y configuración de entorno. |
| No aparecen servicios | Filtro activo, consulta, RLS, datos inactivos | Limpiar filtros; revisar servicios activos y permisos sin conceder acceso global. |
| Imágenes ausentes | Ruta Storage, bucket, objeto o enlace | Consultar metadato y objeto; conservar políticas. |
| Horarios no aparecen | Jornada, ausencia, fecha, regla de disponibilidad | Comparar fecha en Lima y respuesta RPC, no editar la agenda al azar. |
| Reserva rechazada | Horario cambiado, perfil incompleto, permisos | Refrescar y estudiar mensaje; no invocar funciones internas directamente. |
| Pago online no aparece | APK demo o configuración | Comprobar OCEAN_DEMO, entorno y modo. No habilitar producción para probar. |
| Estado pago indefinido | Timeout o evento pendiente | Consultar estado persistido; no repetir cargos a ciegas. |
| Error CORS | Origen no permitido o ruta/origen confusos | Comparar origen exacto con allowlist; no habilitar comodín indiscriminadamente. |
| APK no instala | Firma distinta, archivo incompleto, dispositivo | Revisar SHA256SUMS y firma; preservar datos de instalación anterior. |
| Web aún antigua | No se desplegó, caché o service worker | Comprobar release de Hosting y versión; no asumir que main es sitio publicado. |
| Movimiento no visible | Modo reducción, web compacta o ya completado | Ver preferencia, recargar ruta y observar sin deshabilitar accesibilidad. |

Un incidente se registra con severidad, área, versión, contexto, pasos, resultado, evidencia, posible causa y resolución comprobada. Prioridad crítica: acceso no autorizado, doble reserva, cargo incorrecto o fuga de datos. Prioridad alta: acceso bloqueado, reserva sistemáticamente rechazada, pantalla esencial inutilizable. Prioridad media/baja: alineación, texto, transición o mejoras sin pérdida de función. Esta clasificación es orientativa, no una lista de bugs detectados.

## 17. Riesgos, limitaciones y próximos trabajos

| Riesgo residual | Nivel orientativo | Mitigación o siguiente prueba |
|---|---|---|
| Cobros y conciliación sin prueba E2E actual | Alto | Probar sandbox; no activar live hasta aprobación. |
| Concurrencia de agendas no verificada en vivo | Alto | Ensayo con dos cuentas y comprobación de integridad. |
| RLS y permisos negativos integrales | Alto | Matriz de usuario propio/ajeno/administración y rutas. |
| Firma debug de demo y publicación comercial | Medio | Configurar firma de distribución solo con responsable autorizado. |
| Diferencias entre navegador y dispositivo nativo | Medio | Pruebas físicas Android e iOS, accesibilidad y teclado. |
| Despliegue web pendiente | Medio | Revisar proyecto, autorizaciones y publicar release aprobada. |
| Dependencias y artefactos con vencimiento | Medio | Lockfiles, mantenimiento y conservación controlada de release. |
| Rendimiento percibido no medido | Medio | Medir tiempo interactivo, jank y red en dispositivos reales. |
| Encuestas y firmas aún no recibidas | Académico | Recopilar respuestas y documentación auténticas, anexar después. |

El proyecto tiene evidencia verificable de compilación, pruebas de widgets y lógica de API. Falta medir rendimiento en entorno real, cobertura de pruebas, disponibilidad sostenida, interacción con tecnologías asistivas y recorridos completos. No se atribuyen métricas de satisfacción, reducción de tiempo, mejora porcentual, tasa de éxito comercial ni beneficios cuantificados sin datos recogidos mediante metodología válida.

El reporte académico del 30 de octubre contiene un contexto formativo, análisis y casos CP01–CP24 y CP25–CP28. La existencia de esos casos no equivale a su ejecución ni a evaluación de experto. Los formatos RSU de páginas 19, 20 y 22 serán completados con los seis trabajadores beneficiados según los requisitos del profesor: seis encuestas de asesoría, seis de aplicación y un registro. Se incorporarán como anexos de evidencia auténtica a la versión académica cuando estén disponibles. El informe técnico permanece independiente y no contiene firmas simuladas.

## 18. Trazabilidad de entrega y fuentes primarias

| Evidencia | Referencia |
|---|---|
| Cliente anterior a mejoras | 0c4fce0a5c8b5a1fbccb452c5c45fb677e0d19f6 |
| Widget de animación | ea00bad88d83604f2a17bd789bcf0cabc9be7253 |
| Integración en acceso | c579d7699a4d89ac98c4ee013dfcf40b476eb9a5 |
| Pruebas animación | e11c4f3fa45fe4075e28b83b561102f26bb3cce4 |
| Head validado, revisión | 4607fb678f6be426b1dbeaacc72f0600d09f9fd8 |
| PR integrada | #2, web/mejora-responsive → main |
| Merge confirmado | 86b7ec2fca75867283a225b244c7cbc64f939974 |
| Main, verificación posterior | 47747217736: web 12 aprobadas, 1 omitida; Android 5 aprobadas; ambas compilaciones correctas. |
| API main revisada | ea8d23a19d9c56b30787ead5a140d732609d6076 |
| Rama de verificación API | verificacion/informe-tecnico; 36589c6dc0c763bb0a9a28373483452ab0b8b1bc |
| Evidencia visual separada | web/capturas-preview; no integrada |
| Documento de seguridad | sql/seguridad_20261029/README.md (API) |

Referencias directas de repositorio y ejecución (GitHub puede solicitar autenticación o permisos):

- Cliente principal: https://github.com/joel21212123/ocean-spa/tree/main
- PR #2: https://github.com/joel21212123/ocean-spa/pull/2
- Commit de integración: https://github.com/joel21212123/ocean-spa/commit/86b7ec2fca75867283a225b244c7cbc64f939974
- Ejecución de revisión validada: https://github.com/joel21212123/ocean-spa/actions/runs/47729718635
- Web compilada: https://github.com/joel21212123/ocean-spa/actions/runs/47729718635/artifacts/16020868222
- APK demo: https://github.com/joel21212123/ocean-spa/actions/runs/47729718635/artifacts/16020369095
- Verificación de main: https://github.com/joel21212123/ocean-spa/actions/runs/47747217736
- Web de main: https://github.com/joel21212123/ocean-spa/actions/runs/47747217736/artifacts/16028497447
- APK de main: https://github.com/joel21212123/ocean-spa/actions/runs/47747217736/artifacts/16029006378
- API (repositorio restringido): https://github.com/joel21212123/ocean-api
- Ejecución API, 30/30: https://github.com/joel21212123/ocean-api/actions/runs/47729893659
- Evidencia visual de vista previa: https://github.com/joel21212123/ocean-spa/actions/runs/47728736923
- Referencia académica proporcionada: Informe_Ocean_30oct2026.docx.pdf, 62 páginas. Formatos RSU.pdf, páginas 19, 20 y 22. Son documentación de contexto, no anexos públicos de esta entrega.

### 18.1 Conclusión técnica

La arquitectura existente se conserva, las mejoras de presentación se incorporaron a main mediante revisión trazable, la nueva animación web se verifica de manera automatizada y la experiencia de móvil mantiene la animación nativa. La compilación web y el APK demo resultaron correctos; la API verificó sus 30 pruebas. La operación no despliega Hosting, no modifica la base de datos ni habilita cobros reales. La rama ilustrativa y los datos sintéticos no se incorporaron al código principal.

La próxima etapa es validar en equipo real con cuentas autorizadas, publicar el cliente web en el entorno acordado cuando corresponda y registrar la aceptación de usuario. Para completar las obligaciones académicas se adjuntarán únicamente los registros y firmas efectivamente obtenidos. Esta entrega proporciona una base de ingeniería reproducible, con decisiones documentadas, evidencias y límites explícitos.
