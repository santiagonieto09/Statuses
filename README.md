# Statuses

<div align="center">

[![SonarQube Cloud](https://sonarcloud.io/images/project_badges/sonarcloud-highlight.svg)](https://sonarcloud.io/summary/new_code?id=statuses)

[![Quality gate status](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=alert_status)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Coverage](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=coverage)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Reliability Rating](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=reliability_rating)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Security Rating](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=security_rating)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Maintainability issues](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=software_quality_maintainability_issues)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Security issues](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=software_quality_security_issues)](https://sonarcloud.io/summary/new_code?id=statuses)
[![Duplicated Lines (%)](https://sonarcloud.io/api/project_badges/measure?project=statuses&metric=duplicated_lines_density)](https://sonarcloud.io/summary/new_code?id=statuses)

</div>

**Statuses** es una aplicación para Android desarrollada con Flutter. Permite explorar estados multimedia, stickers y documentos que WhatsApp y WhatsApp Business ya almacenan localmente. [![Ask DeepWiki](https://img.shields.io/badge/Ask-DeepWiki-blue)](https://deepwiki.com/santiagonieto09/Statuses)

## Funcionalidades

### Estados

- Explora imágenes y videos de los estados disponibles en WhatsApp y WhatsApp Business.
- Cambia entre vista de cuadrícula y lista; filtra por todos los archivos, imágenes o videos.
- Abre los archivos en un visor, reproduce videos y comparte contenido mediante el menú nativo de Android.
- Guarda estados en el almacenamiento privado de la aplicación y evita duplicados comparando el contenido de los archivos.
- Activa el guardado automático de estados nuevos.
- Recibe notificaciones agrupadas: los estados nuevos detectados durante un intervalo de un minuto se informan en una sola notificación con su cantidad.
- Detecta cambios mediante eventos del sistema de archivos y una comprobación periódica de respaldo.

### Stickers

- Consulta stickers WebP estáticos y animados de WhatsApp y WhatsApp Business en una sección independiente de los estados.
- Ordena los stickers por fecha de modificación, del más reciente al más antiguo o a la inversa.
- Evita duplicados entre las carpetas compatibles mediante una huella del contenido.
- Muestra el progreso de la primera lectura, que se ejecuta en un isolate, y actualiza archivos nuevos o modificados sin volver a procesar la colección completa.
- **El audio de stickers no se reproduce actualmente.** WhatsApp lo almacena por separado y la aplicación no puede asociarlo de forma fiable al sticker desde estas carpetas.

### Documentos

- Explora recursivamente las carpetas de documentos de WhatsApp y WhatsApp Business, incluidas rutas antiguas compatibles.
- Busca archivos por nombre sin distinguir mayúsculas y minúsculas; la búsqueda usa nombres normalizados y resultados cacheados para mantenerse fluida con miles de archivos.
- Filtra PDF, documentos de texto, hojas de cálculo, presentaciones, imágenes, videos, audio, archivos comprimidos y otros formatos.
- Cambia entre cuadrícula y lista usando la preferencia de vista compartida con Stickers.
- Abre imágenes y videos en el visor integrado; los demás archivos se envían a una aplicación compatible instalada.
- Comparte, elimina con confirmación y consulta nombre, formato, tamaño, ubicación y fecha.
- Detecta firmas de archivo para clasificar los documentos correctamente, incluso si la extensión no coincide con el contenido.
- Mantiene un índice local de metadatos y comprueba cambios periódicamente; no copia el contenido de documentos a la caché para explorarlos.

### Personalización y ayuda

- Temas claro y oscuro, con diseño global para la barra de búsqueda reutilizable.
- Interfaz en español e inglés.
- Pantallas adaptables a distintas orientaciones y tamaños.
- Centro de ayuda integrado.

## Almacenamiento y permisos

Statuses lee archivos que WhatsApp ya guardó localmente; no necesita iniciar sesión ni obtener contenido desde los servidores de WhatsApp.

Las ubicaciones examinadas incluyen:

| Contenido | WhatsApp | WhatsApp Business |
| --- | --- | --- |
| Estados | `Android/media/com.whatsapp/WhatsApp/Media/.Statuses` | `Android/media/com.whatsapp.w4b/WhatsApp Business/Media/.Statuses` |
| Stickers | `Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Stickers` | `Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Stickers` |
| Documentos | `Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Documents` | `Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Documents` |

También se contemplan rutas antiguas de estados y variantes de capitalización. El acceso depende de la versión de Android y de los permisos concedidos:

| Versión de Android | Permiso utilizado |
| --- | --- |
| Android 10 o anterior (API 29 o inferior) | Acceso de lectura y escritura al almacenamiento |
| Android 11 o posterior (API 30+) | Acceso a todos los archivos para leer las carpetas multimedia de otras aplicaciones |
| Android 13 o posterior (API 33+) | Permiso de notificaciones, si se habilitan las notificaciones |

Si no se encuentran las carpetas de estados mediante el acceso directo, la aplicación puede solicitar acceso a una carpeta mediante el Storage Access Framework (SAF). La sección Documentos utiliza el acceso al almacenamiento que la aplicación ya requiere para leer estas rutas; no añade permisos antiguos ni solicita acceso a carpetas distintas de las indicadas.

Los estados guardados por la aplicación se almacenan en el directorio privado de soporte de la aplicación, dentro de `Statuses/`.

## Requisitos

- Flutter con Dart SDK 3.6.2 o posterior dentro de la versión principal 3.x.
- Android SDK y las herramientas de compilación configuradas para Flutter.
- Dispositivo o emulador Android con API 24 (Android 7.0) o posterior.

La versión y el número de compilación se definen en `pubspec.yaml`. El `minSdk` de Android está configurado en API 24.

## Ejecutar y compilar

Desde la raíz del proyecto:

```bash
# Instalar dependencias
flutter pub get

# Ejecutar en un dispositivo o emulador conectado
flutter run

# Ejecutar todas las pruebas
flutter test

# Análisis estático
flutter analyze

# Ejecutar pruebas y generar cobertura LCOV
flutter test --coverage

# Generar un APK de depuración
flutter build apk --debug

# Generar un APK de release
flutter build apk --release

# Generar un Android App Bundle de release
flutter build appbundle --release
```

El APK se genera en `build/app/outputs/flutter-apk/` y el bundle en `build/app/outputs/bundle/release/`. La compilación de release se firma con el keystore y las credenciales definidas en `android/key.properties` y `android/app/upload-keystore.jks`, ambos excluidos de Git.

El workflow `.github/workflows/release.yml` se ejecuta al empujar un tag `v*` (o manualmente con `workflow_dispatch`): analiza el código, ejecuta las pruebas con `--concurrency=1`, compila el APK y el AAB firmados con Java 21, sube los artefactos y crea una GitHub Release. Requiere los secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` y `ANDROID_KEY_ALIAS`.

Para probar el workflow sin publicar una release, ejecútalo manualmente desde **Actions** → **Release** → **Run workflow** sobre `main`. El run compila y sube los artefactos `app-release.apk` y `app-release.aab`, pero no crea la GitHub Release.

Para publicar una release, el tag debe coincidir con la versión de `pubspec.yaml` (por ejemplo `v1.12.3` para `1.12.3+6`):

```bash
git tag -a v1.12.3 -m "Statuses 1.12.3"
git push origin v1.12.3
```

Al empujar el tag, el workflow crea la GitHub Release y adjunta el APK y el AAB.

Para regenerar las traducciones después de modificar sus archivos fuente:

```bash
dart run build_runner build --delete-conflicting-outputs
```

Los textos fuente se encuentran en `lib/i18n/en.i18n.json` y `lib/i18n/es.i18n.json`.

## Pruebas y análisis de calidad

La suite `test/` cubre pantallas y widgets, repositorios, servicios, notifiers, permisos y utilidades. También incluye pruebas de estrés para colecciones grandes de archivos, entre ellas escaneos de stickers y búsquedas sobre 5.000 documentos.

El workflow `.github/workflows/sonarqube.yml` ejecuta `flutter analyze`, las pruebas con cobertura y el análisis de SonarQube Cloud en pushes a `main` y pull requests elegibles. Los badges al inicio enlazan a las métricas de SonarQube Cloud del proyecto.

## Aviso legal

Statuses es un proyecto independiente y no está afiliado, respaldado ni conectado con WhatsApp o Meta Platforms, Inc. WhatsApp es una marca de Meta. Usa y comparte únicamente archivos a los que tengas derecho de acceso y uso.

## Licencia

Este proyecto se distribuye bajo la [licencia MIT](LICENSE).
