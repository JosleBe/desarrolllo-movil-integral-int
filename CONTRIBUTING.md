# Cómo trabajamos en SRUU

El repositorio sigue **GitFlow adaptado a ambientes**: tres ramas permanentes,
una por ambiente, y ramas de trabajo cortas que nacen de `develop`. El código
solo avanza en un sentido: `develop` → `test` → `main`.

```
feature/x ──┐
fix/y ──────┼──► develop ──► test ──► main ──► tag vX.Y.Z
chore/z ────┘       ▲          ▲        │
                    └──────────┴────────┘  (regreso tras un hotfix)
                         hotfix/w ──► main
```

## Ramas permanentes

| Rama      | Ambiente | Perfil backend (`SPRING_PROFILES_ACTIVE`) | Flavor de la app | Recibe PRs de                         |
|-----------|----------|-------------------------------------------|------------------|---------------------------------------|
| `develop` | Desarrollo | `dev`  | `dev`  | `feature/*`, `fix/*`, `chore/*`, … y el regreso de `test`/`main` |
| `test`    | Pruebas (QA) | `qa` | `qa`   | `develop`, `hotfix/*`, `main`         |
| `main`    | Producción | `prod` | `prod` | `test`, `hotfix/*`                    |

- La rama de pruebas se llama `test`, pero su perfil y su flavor se llaman `qa`:
  Android no permite flavors cuyo nombre empiece con `test` (choca con el source
  set de pruebas) y en Spring "test" se confunde con las pruebas automáticas.
- `develop` es la rama por defecto: los PRs se abren contra ella salvo una promoción o un hotfix.
- Ninguna de las tres acepta push directo, force push ni borrado. Todo entra por PR con el CI en verde.
- El detalle de cada ambiente (variables, cómo levantarlo) está en [`docs/ambientes.md`](docs/ambientes.md).

## Ramas de trabajo

Nombre: `<tipo>/<descripcion-corta-en-minusculas>`, por ejemplo `feature/hu-53-cupones`
o `fix/qr-expirado`. Tipos válidos (el CI los valida):

`feature` (o `feat`), `fix` (o `bugfix`), `hotfix`, `chore`, `docs`, `refactor`, `perf`, `ci`, `build`, `style`.

> No uses el prefijo `test/`: Git no permite una rama `test` y ramas `test/...` a la vez.
> Las pruebas nuevas van en `feature/...` o `chore/...`.

Flujo diario:

```bash
git switch develop && git pull
git switch -c feature/hu-53-cupones
# ... commits ...
git push -u origin feature/hu-53-cupones
gh pr create --base develop
```

Mantén la rama al día con `git pull --rebase origin develop` mientras no la
compartas con nadie; si ya la comparte alguien, usa `git merge origin/develop`.
Nunca hagas commits directos en `develop`, `test` ni `main` (el remoto los rechaza).

## Commits

[Conventional Commits](https://www.conventionalcommits.org/es/) en español, como
ya se usa en el historial: `feat(rentals): ...`, `fix(pagos): ...`, `docs(release): ...`.
Un commit = un cambio coherente que compila.

## Cómo se fusiona cada PR

**Siempre con merge commit** (`--no-ff`), en las tres ramas. Squash y rebase están
desactivados en el repositorio y los rulesets lo imponen.

- Así cada rama de trabajo queda como una "burbuja" que sale de `develop` y regresa,
  y cada promoción deja un merge commit propio en `test` y en `main`.
- Si se aplastara una promoción, `test` y `develop` (o `main` y `test`) divergirían
  y la siguiente traería conflictos falsos.
- Cuida los commits de tu rama (mensajes claros, sin "wip" ni "arreglos"): todos
  quedan en la historia. Ordénalos con `git rebase -i origin/develop` **antes** de abrir el PR.

La rama de trabajo se borra sola al fusionar.

### Cómo se ve en el network de GitHub

```
main     ●───────────────●───────────────●      ← un merge por release (+ tag vX.Y.Z)
        ╱               ╱               ╱
test   ●──────────●────●──────────●────●        ← un merge por promoción a QA
      ╱          ╱               ╱
develop ●──●───●───●──●───●────●───●──●         ← un merge por PR de trabajo
         ╲  ╱       ╲   ╱    ╲  ╱
          ●●  feature/a ●●   fix/b ●
```

Tres carriles permanentes que solo avanzan hacia arriba (`develop` → `test` → `main`)
y burbujas cortas que entran a `develop`. Un hotfix es una burbuja que sale de
`main` y regresa a `main`, y luego baja a `test` y `develop`.

La historia anterior al 4 de diciembre de 2026 no sigue este flujo: no se reescribió
para no romper los clones del equipo ni los PRs ya fusionados.

## Promover a pruebas y a producción

1. **develop → test** (candidato a release): PR `develop` → `test`. Al fusionar,
   se actualiza el servidor de QA con la rama `test` y se genera el APK `qa`
   para los revisores (comandos en `docs/ambientes.md`).
2. **test → main** (release): cuando QA lo aprueba, PR `test` → `main`. Después:

   ```bash
   git switch main && git pull
   git tag -a v0.2.0 -m "SRUU 0.2.0"   # versión de app/pubspec.yaml
   git push origin v0.2.0
   ```

   Y se publica el Release con el APK `prod` (ver `app/RELEASE.md`).

Solo se corrige en `test` lo que QA encontró, y siempre con PR desde `develop`
(fix en `develop` → promoción de nuevo). Así `develop` nunca se queda atrás.

## Hotfix (error urgente en producción)

```bash
git switch main && git pull
git switch -c hotfix/descripcion
# ... corrección + versión de parche en app/pubspec.yaml ...
gh pr create --base main          # 1. a producción
```

Después de fusionarlo y etiquetarlo, regresa la corrección a las demás ramas
con PRs `main` → `test` y `main` → `develop` (método merge commit), para que
el arreglo no se pierda en la siguiente promoción.

## Checklist del PR

La plantilla del PR la trae; en resumen: el CI pasa, la descripción dice qué
HU cubre y cómo se probó, y no hay secretos (`.env`, llaves de Stripe,
`app/env/*.json`) en el diff.
