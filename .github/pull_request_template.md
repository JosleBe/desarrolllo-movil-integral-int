## Qué cambia

<!-- Resumen corto. Si cubre historias de usuario, lístalas: HU-xx, HU-yy. -->

## Tipo de PR

- [ ] Trabajo nuevo o corrección → `develop`
- [ ] Promoción a pruebas: `develop` → `test`
- [ ] Release: `test` → `main` (después: tag `vX.Y.Z`)
- [ ] Hotfix → `main` (después: PRs `main` → `test` y `main` → `develop`)

## Cómo se probó

<!-- Pruebas automáticas agregadas o corridas, y pasos manuales si aplica. -->

## Checklist

- [ ] El CI pasa (Backend, App y Política de ramas).
- [ ] Sin secretos en el diff (`.env`, llaves de Stripe, `app/env/*.json`).
- [ ] Si cambia la base de datos, hay migración nueva de Flyway (no se editan las existentes).
- [ ] Si cambia una variable de entorno, está en `docs/ambientes.md` y en los `.env*.example`.
