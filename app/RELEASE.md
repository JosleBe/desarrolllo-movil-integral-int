# Release de Android: firma y empaquetado

Todos los comandos se ejecutan desde la carpeta `app/`. El proyecto tiene flavors
(`dev`, `qa`, `prod`), así que el release de producción usa `--flavor prod`.

## Qué es un release

*Release* es uno de los tres **modos de compilación** de Flutter (`debug`, `profile`,
`release`). El modo dice **cómo se fabrica** la app; el **ambiente** (`AMBIENTE=dev|qa|prod`)
dice **con qué servidor habla**. Son independientes: ver
[`docs/ambientes-y-flavors.md`](docs/ambientes-y-flavors.md).

Al compilar en release, Flutter:

1. Compila el código Dart a código máquina por adelantado (AOT). En debug se interpreta
   al vuelo (JIT): por eso debug tiene hot reload pero es lento, y release es rápido.
2. Quita las herramientas de desarrollo: hot reload, pantalla roja de errores, `assert`
   y conexión con DevTools.
3. Elimina el código que no se usa, así que el archivo pesa menos.
4. Firma con la llave de `android/key.properties` (punto 2). Debug usa una llave de prueba
   que Google Play rechaza.

Además, en SRUU:

| Qué | Debug | Release | Dónde |
|---|---|---|---|
| Logs de `LoggerSeguro` | Sí (si el ambiente no es `prod`) | Nunca, aunque sea `dev` | `lib/core/config/logger_seguro.dart` |
| Banner "debug" | Sí (si el ambiente no es `prod`) | No | `lib/app.dart` |
| Firma | Llave debug | Keystore de subida | `android/app/build.gradle.kts` |
| Permiso de red | Lo agrega `src/debug` | Solo el de `src/main` (punto 5) | `android/app/src/*/AndroidManifest.xml` |

**Release no significa producción.** `--release` sin `--dart-define=AMBIENTE=prod` da una app
optimizada que sigue en `dev`: habla con `10.0.2.2` y muestra el panel de modos. Nada lo
impide, así que el flavor y `AMBIENTE` se pasan siempre juntos y con el mismo valor.
`flutter build appbundle` y `flutter build apk` compilan en release por defecto.

Combinaciones útiles:

| Para qué | Comando |
|---|---|
| Probar cómo se siente la app final contra tu backend local | `flutter run --release --flavor dev --dart-define=AMBIENTE=dev --dart-define=USE_API=true` |
| APK para revisores (servidor de pruebas) | `flutter build apk --release --flavor qa --dart-define=AMBIENTE=qa` |
| Publicar (producción) | punto 3 |

## Los 5 puntos

### 1. Versionado
`pubspec.yaml` tiene `version: X.Y.Z+N` (por ejemplo `0.1.2+5`).
- `X.Y.Z` es el **versionName**: la versión que ve el usuario en la tienda.
- `N` es el **versionCode**: un entero interno. Google Play rechaza un archivo cuyo
  versionCode no sea mayor que el último que subiste, así que súbelo en cada envío
  (`0.1.0+1` → `0.1.1+2`). `build.gradle.kts` los lee con `flutter.versionName` y `flutter.versionCode`.

### 2. Keystore y firma
Android solo instala o publica apps firmadas. El keystore (`.jks`) guarda tu llave
privada; Gradle la usa para firmar el release. Las contraseñas van en `android/key.properties`.

### 3. APK vs AAB
| Comando | Salida | Cuándo usarlo |
|---|---|---|
| `flutter build appbundle --flavor prod --dart-define=AMBIENTE=prod` | `build/app/outputs/bundle/prodRelease/app-prod-release.aab` | Para subir a Google Play (Play genera APKs optimizados por dispositivo). |
| `flutter build apk --release --flavor prod --dart-define=AMBIENTE=prod` | `build/app/outputs/flutter-apk/app-prod-release.apk` | Para instalar directo en un teléfono o compartir el archivo. |

### 4. Resguardo de credenciales
`android/.gitignore` ignora `key.properties`, `**/*.jks` y `**/*.keystore`. Solo se sube
`key.properties.example` (sin contraseñas reales). Guarda una copia del `.jks` y de las
contraseñas fuera del repo (gestor de contraseñas o USB).

### 5. Instalación del release
El manifest principal declara `android.permission.INTERNET`. En debug funciona sin él porque
Flutter lo agrega en `src/debug/AndroidManifest.xml` (para hot reload); en release solo cuenta
`src/main`, y sin el permiso la app no tendría red.

```bash
flutter install --flavor prod --release
# o, con el APK ya generado:
adb install build/app/outputs/flutter-apk/app-prod-release.apk
```
Si ya tienes instalada una versión firmada con otra llave (por ejemplo debug), desinstálala primero.

## Checklist desde cero
1. Generar el keystore (una sola vez):
   ```bash
   keytool -genkey -v -keystore android/app/upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias upload
   ```
2. Copiar la plantilla y completar las contraseñas que pusiste en `keytool`:
   ```bash
   cp android/key.properties.example android/key.properties
   ```
3. Confirmar que git los ignora: `git check-ignore -v android/key.properties android/app/upload-keystore.jks`.
4. Subir `version:` en `pubspec.yaml` (al menos el `+N`).
5. Generar el AAB o el APK (tabla del punto 3), con `--flavor prod` **y**
   `--dart-define=AMBIENTE=prod`.
6. Instalar y probar el APK en un teléfono (punto 5). Comprobar que es producción: el
   nombre es "SRUU" (sin "Dev" ni "QA"), no hay banner "debug" y en Mi perfil no aparece
   "Panel de modos y ambientes". Si aparece, se compiló sin `AMBIENTE=prod`.
7. Hacer commit del cambio de versión, crear el tag y publicar el Release en GitHub con el APK
   (el tag es `v` + el `X.Y.Z` de `pubspec.yaml`):
   ```bash
   git tag -a v0.1.2 -m "SRUU 0.1.2" && git push origin v0.1.2
   cp build/app/outputs/flutter-apk/app-prod-release.apk sruu-v0.1.2-prod.apk
   gh release create v0.1.2 sruu-v0.1.2-prod.apk --title "SRUU v0.1.2" --notes-file notas.md
   ```
   O desde GitHub → Releases → *Draft a new release*: elegir el tag, escribir las notas y
   arrastrar el APK a *Attach binaries*. El repositorio es público: el APK queda descargable
   para cualquiera, así que nunca adjuntes `key.properties`, el `.jks` ni un `.env`.

## Archivos
| Archivo | Qué hace |
|---|---|
| `android/app/build.gradle.kts` | Lee `key.properties`, define la firma `release` y avisa si falta el archivo. |
| `android/key.properties.example` | Plantilla de credenciales (sí va en git). |
| `android/key.properties` | Tus contraseñas reales (no va en git; lo creas tú). |
| `android/app/upload-keystore.jks` | Tu llave de firma (no va en git; la creas tú). |
| `android/.gitignore` | Ya ignoraba `key.properties`, `*.jks` y `*.keystore`. |

## Si pierdo el keystore
Activa **Play App Signing** al publicar por primera vez (es lo predeterminado en apps nuevas):
Google guarda la llave de la app y tu `.jks` es solo la *llave de subida*. Si la pierdes,
pides un restablecimiento de la llave de subida en Play Console (Configuración → Integridad
de la app) y generas un keystore nuevo. Sin Play App Signing, perder la llave significa no
poder actualizar la app nunca más: por eso hay que respaldarla.
