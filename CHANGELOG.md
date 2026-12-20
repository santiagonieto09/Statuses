# Changelog

## [1.12.3] - 2026-12-20

### Added
- Ajustes: botón «Invitar amigos» en la sección Acerca de para abrir la última release en GitHub y descargar el APK

### Changed
- Eliminados los logs de depuración y la instrumentación de rendimiento de la app y de las pruebas
- Eliminados los logs de las pruebas de estrés y benchmark

### Fixed
- Documentos: desplegar el menú de filtro de tipos debajo del botón con margen, igual que el menú de Ajustes

---

## [1.12.2] - 2026-12-15

### Fixed
- UI: quitar el foco de las pestañas ocultas al cambiar de sección para evitar que el teclado reaparezca al volver de Ajustes

---

## [1.12.1] - 2026-12-15

### Performance
- UI: evitar la medición y reconstrucción de las pestañas ocultas al abrir el teclado en Documentos
- Guardados: escuchar solo los cambios de ancho de pantalla en lugar de todos los cambios de MediaQuery

### Fixed
- UI: conservar el estado, la selección y el desplazamiento de cada pestaña al navegar entre ellas

---

## [1.12.0] - 2026-12-15

### Added
- Documentos: barra de búsqueda por nombre sin distinguir mayúsculas y minúsculas, con limpieza rápida y estado vacío propio
- Documentos: búsqueda optimizada para colecciones de 5.000 archivos mediante nombres normalizados y resultados cacheados
- UI: diseño global de la barra de búsqueda reutilizable en temas claro y oscuro
- Tests: cobertura de búsqueda, filtros combinados, estados vacíos, estilos globales y rendimiento con 5.000 archivos

### Changed
- UI: estado de carga compartido y notificaciones globales unificadas
- Documentos: caché validada por snapshots de directorios, escaneo en isolate, lectura de cabeceras reducida y listas filtradas reutilizables

### Performance
- Documentos: optimizar escaneo, carga desde caché, polling, lectura de cabeceras y filtrado

---

## [1.11.0] - 2026-12-15

### Added
- Stickers: sección independiente para explorar stickers WebP estáticos y animados de WhatsApp y WhatsApp Business
- Stickers: orden por fecha de modificación, deduplicación y progreso durante el escaneo inicial
- Stickers: actualización incremental de archivos nuevos, modificados o eliminados, sin volver a escanear toda la colección
- Tests: pruebas de carga para colecciones de hasta 6.000 stickers

### Changed
- Notificaciones: agrupar los estados nuevos detectados durante un minuto e informar su cantidad en una sola notificación
- UI: mover Ajustes al menú de tres puntos y adaptar los desplegables y el aviso de guardado automático al tema oscuro
- Theme: actualizar el fondo principal del modo oscuro a `#0B1014`, manteniendo los colores del modo claro

### Security
- Descargas: guardar los estados en el directorio privado de soporte de la aplicación en lugar del almacenamiento externo compartido

### Fixed
- Notificaciones: usar el icono de la aplicación en las notificaciones de Android
- SonarQube: reducir la complejidad de los escaneos y proteger el acceso al almacenamiento externo

---

## [1.10.0] - 2026-12-07

### Added
- UI: fuente Montserrat ExtraBold (800) para el título de la app
- Tests: cobertura para paleta/temas, filtros, skeleton de carga y notificador de tema
- Tests: suites de servicios (descarga, SAF, miniaturas, permisos, notificaciones), repositorio, notificadores y pantallas principales; cobertura de líneas del 86,7 %

### Changed
- Theme: paleta clara y oscura unificada con superficies oscuras `#171716`, títulos blancos en ambos temas y acento único `#21C063`
- i18n: pestaña de historias renombrada a "Novedades"
- UI: skeleton de carga ajustado a la cuadrícula de historias
- UI: icono de anillos rediseñado con estilo WhatsApp
- UI: filtros seleccionados con verde sólido en lugar de translúcido
- UI: título de Configuración alineado a la izquierda
- UI: rojo de error y de eliminar unificado en `#BF1B1B`, con texto e iconos en blanco

### Fixed
- Theme: precarga del tema guardado antes del primer frame, eliminando el flash y la transición extra al arrancar
- UI: la pantalla de permisos ya no desborda en horizontal; el contenido es desplazable cuando no cabe
- UI: los filtros de la cabecera se desplazan en horizontal, evitando el desborde lateral con textos largos o tamaño de letra grande
- UI: la barra de selección de guardados y el subtítulo de la lista ya no desbordan en pantallas estrechas con textos largos
- Videos: la caja del reproductor usa el aspecto real de la miniatura como referencia, así los videos con rotación 90°/270° ya no se encogen ni se estiran al pasar del thumbnail al reproductor

### Performance
- Theme: los `ThemeData` de ambos temas se construyen una sola vez en lugar de en cada rebuild de `MaterialApp`
- Theme: cambio de tema instantáneo (`Duration.zero`) en lugar de animar 200 ms reconstruyendo el grid en cada frame
- Theme: el notificador ignora cambios redundantes y normaliza `system` a claro

---

## [1.9.0] - 2026-12-03

### Added
- Dependencias: `material_ui` 1.12.0 como nueva capa de widgets Material
- Dependencias: `get_thumbnail_video` 0.7.3 para miniaturas de video

### Changed
- UI: migración de `package:flutter/material.dart` a `package:material_ui/material_ui.dart` en pantallas, temas, widgets y tests
- Android: Gradle 8.14 → 9.5.0, AGP 8.11.1 → 9.3.1, Kotlin 2.2.20 → 2.4.20
- Android: `compileOptions` y `jvmTarget` a Java 17; `kotlin.compilerOptions` reemplaza a `kotlinOptions` (eliminado en AGP 9)
- Android: `android.builtInKotlin=false` y memoria de Gradle a `-Xmx4G` para compilar con AGP 9
- Tooling: `analysis_options.yaml` excluye `build/**` y `android/**` del análisis estático

### Fixed
- `GlobalMaterialLocalizations` ambiguo en `app.dart` al eliminar el import duplicado de `flutter_localizations`
- Video: adaptación a la API de `get_thumbnail_video` (bytes vacíos en lugar de nulos)

### Removed
- Dependencias: `video_thumbnail` (reemplazado por `get_thumbnail_video`)
- Android: artefacto de sesión `android/.kotlin/sessions`

---

## [1.8.0] - 2026-06-27

### Added
- Splash: splash nativo Android 12+ con fondo #00A884 y logo centrado
- Splash: generación automática con flutter_native_splash (Android <12 compat)
- Icono: icono adaptativo generado desde el mismo logo (#00A884 background)
- Assets: logo statuses.png (1254x1254) para splash e icono

### Removed
- Assets: logo.svg antiguo (reemplazado por statuses.png)

---

## [1.7.0] - 2026-06-27

### Added
- UI: versión dinámica desde la plataforma con package_info_plus (Settings)
- UI: filtros con check verde relleno (AppColors.accentGreen) y check/borde blanco

### Fixed
- Versión hardcodeada en Settings ahora se lee automáticamente del pubspec.yaml

---

## [1.6.0] - 2026-06-26

### Added
- Navigation: mover botón de Configuración del AppBar a la NavigationBar M3 (extrema derecha)
- UI: transición WhatsApp-style Slide right con easeOut en ambos sentidos
- UI: vista de rejilla/lista configurable desde Settings > Apariencia
- UI: fuente Montserrat Bold para el título de la app (estilo WhatsApp)
- UI: thumbnail precacheado como placeholder en status_detail_screen (reemplaza spinner)
- Rendimiento: migrar _loadFromDirectories a Isolate.run (status_repository)
- Rendimiento: migrar computeFileHash a Isolate.run con RandomAccessFile (file_utils)
- Rendimiento: pre-warm androidSdkVersion cache inmediatamente tras SharedPreferences.init
- Cache: androidSdkVersion en SharedPreferences para evitar DeviceInfoPlugin
- Cache: Future compartido para androidSdkVersion elimina race condition

### Changed
- Transición de navegación de Fade a Slide right completo

### Fixed
- Tooltip de settings cambiado de "Tema" a "Configuración"
- androidSdkVersion race condition con DeviceInfoPlugin duplicado

### Removed
- Botón redundante de cambio de vista del AppBar

---

## [1.5.0] - 2026-06-25

### Added
- Notificaciones: sistema de notificaciones para nuevos estados (flutter_local_notifications)
- Auto-save: guardado automático de estados con diálogo de advertencia
- Auto-save: indicador visual de estados guardados
- Auto-save: botones "Seleccionar todo" / "Deseleccionar todo" en multi-selección
- UI: diálogo de advertencia al activar guardado automático con "No mostrar de nuevo"
- Función para volver a publicar en WhatsApp (luego eliminada)
- Dependencias: flutter_local_notifications y url_launcher

### Performance
- Cache de metadatos con TTL de 2s en StatusRepository
- Límite de 500 entradas en cachés hash con evicción FIFO
- Set de hashes para detección O(1) de duplicados
- Auto-save paralelo por lotes de 5 archivos
- Precarga de thumbnails de video al cargar estados
- FileSystemEntity.watch() nativo con fallback a polling
- Eliminar compute() en VideoThumbnailService, miniaturas en main isolate con caché en memoria

### Fixed
- Prevenir duplicados en auto-save con guardas _processingPaths y _processedSourcePaths
- Eliminar fallbacks rotos de whatsapp://send, priorizar MethodChannel nativo
- Opacidad 0.6 en thumbnails de estados guardados
- Zone mismatch entre WidgetsFlutterBinding.ensureInitialized y runApp

### Removed
- Funcionalidad "volver a publicar" (feat 973ba25)

---

## [1.4.0] - 2026-06-20

### Added
- Fase 1-6 de optimización de rendimiento:
  - Medición con Stopwatch y debugPrint
  - Escaneo paralelo, caché de metadatos, polling ligero
  - Thumbnails con cacheWidth/Height, RepaintBoundary, generación en isolate
  - Providers con context.select, filtros extraídos a widget separado
  - Precarga de videos adyacentes en StatusDetailScreen
  - runZonedGuarded para captura de errores globales
- Pantalla de carga (splash)
- Sistema de idiomas es/en con slang
- Badges de contadores en navegación
- Pantalla de configuración y centro de ayuda
- Animaciones de transición y diseño responsive
- Selector de idioma en onboarding
- Skeletons de carga en secciones multimedia

### Changed
- Migración a NavigationBar M3
- Iconografía actualizada
- Español como idioma predeterminado con persistencia entre sesiones
- Etiquetas internas de "Statuses" a "Stories"

### Fixed
- Contraste de badges en modo oscuro
- Traducciones y textos en español
- Título centrado en pantalla de permisos
- Import faltante de MediaType en saved_statuses_screen

---

## [1.3.0] - 2026-06-15

### Added
- SAF fallback via native Kotlin MethodChannel para dispositivos restringidos
- Descargas a carpeta pública Pictures/Statuses
- Pantalla de estados guardados (Saved)
- Generación y caché de video thumbnails para grid y list views
- Swipe navigation entre estados con PageView
- Long-press multi-select con barra de selección animada y confirmación de borrado
- Filtro de medios (video/imagen)
- Sincronización de vista grid/list a sección Saved

### Fixed
- Deduplicación de directorios por canonical path (case-insensitive)
- Deduplicación de estados por filename
- Sincronización de view mode entre pantallas

---

## [1.2.0] - 2026-06-10

### Added
- Soporte para rutas de WhatsApp Business
- Permiso MANAGE_EXTERNAL_STORAGE para Android 11+ (SDK >= 30)
- Actualización de plugins a versiones con soporte Kotlin built-in

### Fixed
- Lowercase paths en descubrimiento de estados
- Limpieza de permisos en AndroidManifest
- API Share.shareXFiles() deprecada migrada a SharePlus.instance.share

---

## [1.1.0] - 2026-06-08

### Fixed
- Reducción de tema a 2 estados (dark/light), migración system theme a light
- Eliminación de caracteres unicode/special chars, reemplazo con Material icons
- Estilo de llaves según lint de Dart
- Preview de video

---

## [1.0.0] - 2026-06-05

### Added
- Base app con Flutter
- Escaneo de directorios de estados de WhatsApp
- Visualización en grid y lista
- Reproducción de video
- Permisos para Android
