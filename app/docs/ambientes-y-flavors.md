# Ambientes, flavors y modos de compilación

La app toma el ambiente de `String.fromEnvironment('AMBIENTE', defaultValue: 'dev')`.
El mismo valor se usa desde Dart y desde el flavor de Android; siempre deben coincidir.

| Ambiente | Flavor Android | `apiBase` | `logsVerbosos` | `mostrarBanner` | Color | `applicationIdSuffix` |
|---|---|---|---|---|---|---|
| `dev` | `dev` | `http://10.0.2.2:8085/api` | `true` | `true` | Teal | `.dev` |
| `qa` | `qa` | `http://44.206.131.55:8086/api` | `true` | `true` | Orange | `.qa` |
| `prod` | `prod` | `http://44.206.131.55:8085/api` | `false` | `false` | Indigo | Sin sufijo |

Cada ambiente corresponde a una rama permanente del repositorio: `develop` → `dev`,
`test` → `qa` y `main` → `prod`. El APK de un ambiente se genera desde su rama
(ver [`docs/ambientes.md`](../../docs/ambientes.md) en la raíz).

`API_BASE_URL` puede sobrescribir la URL del perfil mediante `--dart-define`.
`USE_API=true` fuerza el backend real; `qa` y `prod` siempre lo usan.

## Comandos oficiales

```bash
flutter run --flavor dev --dart-define=AMBIENTE=dev
flutter run --flavor qa --dart-define=AMBIENTE=qa
flutter run --flavor dev --profile
flutter run --flavor prod --release --dart-define=AMBIENTE=prod
flutter build apk --release --flavor prod --dart-define=AMBIENTE=prod
```

`--flavor` aplica a Android/iOS. En web se usan únicamente `--dart-define`:

```bash
flutter run -d chrome --dart-define=AMBIENTE=dev --dart-define=USE_API=true
flutter build web --dart-define=AMBIENTE=prod --dart-define=USE_API=true
```

También hay archivos de ejemplo para `--dart-define-from-file`:
`env/dev.example.json`, `env/local.example.json`, `env/qa.example.json` y `env/prod.example.json`.
`prod.example.json` no trae `API_BASE_URL` a propósito: así la URL sale del perfil `prod`
de `ambiente.dart` y no se puede pisar con un valor de ejemplo.

## Modos de compilación

El ambiente dice **con qué servidor habla** la app y lo decide nuestro código
(`ambiente.dart`). El modo dice **cómo se fabrica** y lo decide Flutter. Son
independientes: cualquier ambiente se puede compilar en cualquier modo.

| Modo | Uso | Compilación | Banderas |
|---|---|---|---|
| Debug | Programar: hot reload, errores en rojo, `assert` | JIT, lenta | `kDebugMode=true` |
| Profile | Medir rendimiento con DevTools | AOT, rápida | `kProfileMode=true` |
| Release | Entregar o publicar; firmada con el keystore | AOT, rápida | `kReleaseMode=true` |

Release **no** implica `prod`: `--release` sin `--dart-define=AMBIENTE=prod` sigue en
`dev`. Qué cambia en release y cómo firmar y publicar: [`RELEASE.md`](../RELEASE.md).

`flutter run --flavor dev --profile` usa el ambiente `dev` por defecto porque
`AMBIENTE` no se especifica.

## Logging seguro

`LoggerSeguro` redacta correos, JWT, encabezados `Bearer`, contraseñas, tokens y
claves sensibles antes de imprimir. Además, no emite nada en builds release ni
en `prod`. Los mensajes marcados como sensibles se sustituyen por `[REDACTED]`.
El stack trace se reduce a tres líneas en release.

El interceptor HTTP usa `LoggerSeguro` en lugar de imprimir bodies directamente.

## Panel de demostración

La ruta `/modos-demo` muestra `kDebugMode`, `kProfileMode`, `kReleaseMode`, el
ambiente activo, la API base y el estado de los flags. Los botones simulan logs
redactados y ejecutan el ciclo de fallo controlado de `Diagnostico`:

1. Reproducción: división entre cero.
2. Diagnóstico: `IntegerDivisionByZeroException`.
3. Corrección: validación del divisor antes de dividir.

También está accesible desde Mi perfil → Panel de modos y ambientes.
