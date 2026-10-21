# Ocean: presentación seguida del login visual

## Colocación

1. Detén Flutter. Respalda lib y test fuera de D:\Proyectos\ocean_spa.
2. Extrae este ZIP en una carpeta temporal.
3. Copia sus carpetas lib y test dentro de D:\Proyectos\ocean_spa, combinándolas y reemplazando archivos coincidentes. No elimines archivos restantes ni copies lib dentro de lib.
4. Conserva main.dart, ocean_app.dart, ocean_theme.dart, adaptive_content.dart y access_stage_screen.dart de la primera entrega. El paquete los reutiliza.
5. Conserva ambos recursos declarados en pubspec.yaml: assets/images/ocean_logo.jpeg y assets/images/ocean_symbol.png. El ZIP no incluye imágenes.

## Responsabilidades

- lib/app/router/app_router.dart: arranca en /splash, pasa a /login y permite registro/recuperación con regreso.
- lib/features/auth/presentation/screens/splash_screen.dart: compone el símbolo y los mensajes.
- lib/features/auth/presentation/animations/splash_animation.dart: maneja máscara, etapas y finalización. No autentica.
- lib/features/auth/presentation/screens/login_screen.dart: compone la pantalla clara y sus enlaces.
- lib/features/auth/presentation/animations/login_animation.dart: aparición del formulario sin lógica de negocio.
- lib/features/auth/presentation/widgets/login_form.dart: campos y visibilidad de contraseña. El botón Ingresar está deshabilitado porque aún no existe integración real. No se envían ni registran credenciales.
- test/splash_flow_test.dart: conserva la prueba que falló antes y añade secuencia/reducir movimiento.
- test/widget_test.dart: reemplaza las pruebas de la bienvenida anterior por pruebas del nuevo flujo.

## Secuencia

Presentación total de 3.2 segundos. El símbolo se revela mediante una máscara horizontal, sin dibujar contornos vectoriales. Después aparecen OCEAN y BEAUTY & SPA, luego Tu momento de bienestar y finalmente Belleza y cuidado, pensados para ti. El símbolo crece y se desvanece, y la aplicación reemplaza el splash por el login; el formulario aparece en 450 ms. Reducir movimiento evita ambas animaciones y la espera del splash.

La tipografía del nombre se muestra con una fuente serif disponible en el dispositivo; no equivale al archivo tipográfico original del logo. El símbolo utiliza el PNG separado, teñido con el color de marca, sin deformar su relación de aspecto. La bienvenida anterior ya no es el inicio; sus archivos pueden conservarse sin estar conectados.

Los campos son una interfaz real editable, pero no un login funcional. Registro y recuperación todavía muestran el aviso de sección no habilitada. No hay respuestas de autenticación simuladas. No se cambia Supabase, Firebase, permisos ni datos en esta entrega.

## Verificación

Desde D:\Proyectos\ocean_spa:

```powershell
dart format lib test
flutter analyze
flutter test
```

Resultado esperado: análisis sin problemas y nueve pruebas pasando. El asistente revisó estáticamente el paquete; la ejecución Flutter en tu PC es la comprobación pendiente.

Después conecta el celular y ejecuta flutter run -d AT9VJV5B28G00107. Haz un arranque completo para observar la presentación: hot reload no la reinicia. Para repetirla, termina la ejecución con q y vuelve a ejecutar. Reducir movimiento activo hará que se omita intencionadamente.

Envía las salidas del análisis y pruebas, y un video corto del arranque. Comprueba símbolo sin rectángulo, aparición por etapas, mensaje antes del formulario, botones accesibles con teclado y regreso desde registro/recuperación. La entrada animada no es un indicador de conexión o carga de datos.
