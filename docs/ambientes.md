# Ambientes de SRUU

Cada rama permanente es un ambiente, y backend y app usan el perfil de ese
ambiente. El flujo de ramas está en [`CONTRIBUTING.md`](../CONTRIBUTING.md).

| Rama      | Ambiente   | Perfil Spring | Flavor y `AMBIENTE` de la app | API                               | Cómo se levanta |
|-----------|------------|---------------|-------------------------------|-----------------------------------|-----------------|
| `develop` | Desarrollo | `dev`         | `dev`                         | `http://localhost:8085/api` (emulador: `10.0.2.2`) | `docker-compose.yml` o `./mvnw spring-boot:run` |
| `test`    | Pruebas/QA | `qa`          | `qa`                          | `http://44.206.131.55:8086/api`   | `docker-compose.prod.yml` + `docker-compose.qa.yml` |
| `main`    | Producción | `prod`        | `prod`                        | `http://44.206.131.55:8085/api`   | `docker-compose.prod.yml` |

> La rama se llama `test`, pero su perfil y su flavor se llaman `qa`: Android no permite
> flavors cuyo nombre empiece con `test`, y en Spring "test" se confunde con las pruebas automáticas.

## Qué cambia entre perfiles

| | `dev` | `qa` | `prod` |
|---|---|---|---|
| Cuentas demo (demo, laura, pedro) | sí | sí, para los revisores | **no** |
| Pagos | simulado (o Stripe de prueba con `SRUU_PAYMENTS_PROVIDER=stripe`) | Stripe, llaves `sk_test_` | Stripe, llaves live |
| Rechazo de pago simulado | permitido | apagado (activable) | **prohibido** |
| Logs | consola legible, `mx.edu.utez.sruu` en DEBUG | JSON (ECS) y archivos rotados | JSON (ECS) y archivos rotados |
| Secretos | valores de desarrollo | obligatorios, propios de QA | obligatorios |
| Correo | Mailpit (`http://localhost:8025`) | SMTP real | SMTP real |
| App | banner verde azulado, logs verbosos | banner naranja, logs verbosos | sin banner ni logs |

Los valores viven en `backend/src/main/resources/application-{dev,qa,prod}.yml`;
lo común está en `application.yml`. Sin perfil (las pruebas automáticas) se usan
los valores comunes.

**Protección al arrancar** (`AmbienteGuard`): el backend no inicia si
- hay más de un ambiente activo a la vez (por ejemplo `dev,prod`);
- `qa` o `prod` usan la clave JWT de desarrollo o una de menos de 32 bytes;
- `prod` tiene cuentas demo, un proveedor de pago distinto de Stripe o el
  rechazo simulado encendido, aunque una variable de entorno intente activarlos.

## develop → dev (local)

```bash
docker compose up -d db mail storage      # servicios
cd backend && ./mvnw spring-boot:run      # API con perfil dev
# o todo en Docker (perfil dev ya fijado en el compose):
docker compose up -d --build

cd app
flutter run --flavor dev --dart-define=AMBIENTE=dev --dart-define=USE_API=true
```

## test → qa (servidor de pruebas)

Un clon aparte en el servidor, siempre en la rama `test`:

```bash
git clone -b test https://github.com/JosleBe/desarrolllo-movil-integral-int.git sruu-qa
cd sruu-qa
cp .env.qa.example .env && chmod 600 .env    # secretos propios de QA, Stripe en modo prueba
docker compose -f docker-compose.prod.yml -f docker-compose.qa.yml up -d --build
```

QA corre como proyecto `sruu-qa`: contenedores, base de datos e imágenes separados
de producción, en los puertos 8086 (API) y 9002 (imágenes). Para actualizarlo
después de cada promoción `develop` → `test`:

```bash
git pull && docker compose -f docker-compose.prod.yml -f docker-compose.qa.yml up -d --build
```

APK para los revisores (desde la rama `test`):

```bash
cd app && flutter build apk --release --flavor qa --dart-define=AMBIENTE=qa
```

## main → prod (producción)

En el clon de producción, siempre en la rama `main`:

```bash
cp .env.prod.example .env && chmod 600 .env    # solo la primera vez
git pull && docker compose -f docker-compose.prod.yml up -d --build
```

La app de producción se compila desde `main` y desde el tag de la versión
(ver `app/RELEASE.md`):

```bash
cd app && flutter build apk --release --flavor prod --dart-define=AMBIENTE=prod
```
