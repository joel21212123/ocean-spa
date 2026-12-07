# Ocean SPA – interfaz para web y celular

Cambios desarrollados en `web/mejora-responsive` e integrados a `main` mediante la PR #2. Ajustes de presentación y navegación para web y Android/iOS, sin cambios en los permisos ni el servicio de reservas del backend.

## Interfaz
- Escritorio: acceso en dos paneles, menú lateral y ancho de contenido limitado.
- Web: entrada escalonada de 850 ms en el acceso, sin movimiento cuando el usuario solicita reducir animaciones; en móvil nativo se conserva la animación original.
- Celular: navegación inferior, catálogo en una o dos columnas según espacio y categorías visibles.
- Catálogo: búsqueda, filtros con recuento y tarjetas con precio, duración y acceso a horarios.
- Reserva: fecha, especialista y horario numerados; indicaciones para continuar.
- Pago: opciones visibles sin carrusel (en el local y online), resumen centrado.
- Se conserva la información real del catálogo; no se agregan servicios ficticios.

## Compilaciones de GitHub Actions
**Ocean - Web y Android responsive** produce dos artefactos:
- Ocean-Web-Responsive: compilación `build/web`, que no despliega automáticamente.
- Ocean-Demo-Android: instalador APK universal firmado con clave de prueba y SHA-256.

La ejecución [47747217736](https://github.com/joel21212123/ocean-spa/actions/runs/47747217736) sobre `main` finalizó correctamente: 12 pruebas web aprobadas, una omitida intencionalmente y 5 de Android aprobadas. Artefactos: [web](https://github.com/joel21212123/ocean-spa/actions/runs/47747217736/artifacts/16028497447) y [APK de demo](https://github.com/joel21212123/ocean-spa/actions/runs/47747217736/artifacts/16029006378). Consulta [el informe técnico integral](docs/INFORME_TECNICO_OCEAN.md).\n\nLas pruebas comprueban puntos de adaptación, navegación, selección de pago en 320, 390 y 1200 px y que la demo no permita pago online. Se añaden pruebas de animación web y accesibilidad. No sustituyen pruebas de extremo a extremo con cuentas reales y dispositivos.

El APK de demostración se compila con `OCEAN_DEMO=true` y se etiqueta Ocean Demo. Internet y una cuenta de prueba autorizada son necesarios; las otras operaciones utilizan los datos de desarrollo. No registrar cobros reales. El identificador Android sigue siendo el original para conservar el proyecto Firebase; puede existir conflicto de firma con una instalación anterior.

Para actualizar la web de desarrollo, emplear el entorno Firebase autorizado y verificar el proyecto de destino. No guardar credenciales en Git.
