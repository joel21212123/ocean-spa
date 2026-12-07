# Ocean SPA – actualización web responsive

Rama `web/mejora-responsive`. Ajustes de interfaz sin cambios en el backend ni en los permisos.

- Escritorio a partir de 950 px: acceso en dos paneles, navegación lateral y ancho de contenido limitado.
- Navegador móvil: catálogo en una o dos columnas según el espacio; se conservan los controles de navegación móvil.
- Catálogo: encabezado, búsqueda con limpieza, filtros con recuento, tarjetas con acceso al detalle.
- Detalle de servicio: galería y selección de horario en dos columnas en escritorio; conserva el orden en móvil.
- Se utiliza la información y las fotografías de servicios publicados, sin datos simulados.

## Validación

GitHub Actions: **Ocean Web – validación responsive**. Ejecuta las pruebas de la navegación y de los puntos de adaptación y compila el proyecto Flutter para web. El artefacto Ocean-Web-Responsive contiene la compilación de `build/web`; no despliega automáticamente ni modifica Firebase Hosting.

Para actualizar el sitio de desarrollo, usar el entorno Firebase autorizado del propietario y comprobar primero la configuración de Hosting y el proyecto de destino. No introducir credenciales en el repositorio.

Las pruebas de la interfaz no constituyen una validación completa de las reservas, pagos ni del backend.
