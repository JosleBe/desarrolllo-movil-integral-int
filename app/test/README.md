# Pruebas de la app SRUU

Cada historia de usuario (HU-01 a HU-52) tiene su archivo de pruebas, agrupado
por épica. Cada archivo separa dos niveles:

- **Unitarias**: dominio y repositorios en memoria, sin Riverpod ni widgets.
- **Integración**: la app real (providers, acciones y pantallas) con los
  módulos conectados entre sí, en un `ProviderContainer` o con `WidgetTester`.

```bash
flutter test                                   # todo
flutter test test/modulo_03_pagos_qr           # una épica
flutter test test/integracion_e2e              # flujos completos
```

## Estructura

| Carpeta | Contenido |
|---|---|
| `_support/` | `sruu_test_harness.dart`: cuentas sembradas, contenedor de la app, inicio de sesión, borradores y helpers de widgets. |
| `modulo_01_autenticacion/` | HU-01 a HU-04 |
| `modulo_02_publicaciones/` | HU-05 a HU-12 |
| `modulo_03_pagos_qr/` | HU-13 a HU-17 |
| `modulo_04_recepcion/` | HU-18 a HU-21 |
| `modulo_05_administracion/` | HU-22 a HU-27 |
| `modulo_06_cuenta_seguridad/` | HU-28 a HU-31 |
| `modulo_07_catalogo_descubrimiento/` | HU-32 a HU-35 |
| `modulo_08_rentas_pagos/` | HU-36 a HU-40 |
| `modulo_09_notificaciones_comunicacion/` | HU-41 y HU-42 |
| `modulo_10_confianza_reputacion/` | HU-43 a HU-46 |
| `modulo_11_administracion_complemento/` | HU-47 y HU-48 |
| `modulo_12_experiencia_transversal/` | HU-49 a HU-52 |
| `integracion_api/` | Repositorios de API (rentas, QR, incidencias, bitácora, reseñas, reportes, categorías y fotos) contra un servidor HTTP falso con el formato real del backend, y `backend_real_test.dart`: el ciclo completo contra un backend en ejecución. |
| `integracion_e2e/` | Flujos completos: ciclo de vida de una renta de registro a reseña, flujo de incidencia y sanción, y recorridos por la interfaz. |
| `componentes/` | Pruebas técnicas por componente (repositorios, widgets, accesibilidad, diseño responsivo) que ya existían antes de la organización por HU. |

## Cuentas sembradas

| Cuenta | Contraseña | Permisos |
|---|---|---|
| `demo@utez.edu.mx` | `demo1234` | Rentador, Vendedor, Recepción y Administrador |
| `laura@utez.edu.mx` | `laura1234` | Rentador y Vendedor |
| `pedro@utez.edu.mx` | `pedro1234` | Solo Vendedor |

Para un perfil restringido o solo Rentador, las pruebas registran y verifican
una cuenta nueva con `registerVerified(...)`.

## Matriz de trazabilidad

| HU | Archivo | Unit. | Integ. (provider) | Integ. (UI) |
|---|---|---|---|---|
| HU-01 | `modulo_01_autenticacion/hu_01_registro_correo_institucional_test.dart` | 6 | — | 2 |
| HU-02 | `modulo_01_autenticacion/hu_02_verificacion_correo_token_test.dart` | 6 | 2 | 1 |
| HU-03 | `modulo_01_autenticacion/hu_03_inicio_cierre_sesion_test.dart` | 3 | 1 | 2 |
| HU-04 | `modulo_01_autenticacion/hu_04_perfil_e_historial_test.dart` | 2 | 2 | 2 |
| HU-05 | `modulo_02_publicaciones/hu_05_permisos_independientes_test.dart` | 5 | 4 | 2 |
| HU-06 | `modulo_02_publicaciones/hu_06_publicar_util_test.dart` | 2 | 1 | 2 |
| HU-07 | `modulo_02_publicaciones/hu_07_editar_pausar_eliminar_test.dart` | 3 | 4 | — |
| HU-08 | `modulo_02_publicaciones/hu_08_precio_y_periodos_test.dart` | 3 | 1 | 1 |
| HU-09 | `modulo_02_publicaciones/hu_09_galeria_imagenes_test.dart` | 2 | 1 | 1 |
| HU-10 | `modulo_02_publicaciones/hu_10_busqueda_avanzada_test.dart` | 4 | 1 | 2 |
| HU-11 | `modulo_02_publicaciones/hu_11_disponibilidad_tiempo_real_test.dart` | 2 | 2 | — |
| HU-12 | `modulo_02_publicaciones/hu_12_rentas_activas_vendedor_test.dart` | 2 | 2 | — |
| HU-13 | `modulo_03_pagos_qr/hu_13_solicitar_renta_test.dart` | 5 | 2 | 1 |
| HU-14 | `modulo_03_pagos_qr/hu_14_pagar_renta_test.dart` | 4 | 1 | 1 |
| HU-15 | `modulo_03_pagos_qr/hu_15_boleto_qr_unico_test.dart` | 3 | — | 2 |
| HU-16 | `modulo_03_pagos_qr/hu_16_cancelar_antes_de_pagar_test.dart` | 3 | 1 | — |
| HU-17 | `modulo_03_pagos_qr/hu_17_vigencia_un_solo_uso_qr_test.dart` | 3 | 2 | — |
| HU-18 | `modulo_04_recepcion/hu_18_escanear_validar_qr_test.dart` | 5 | 1 | 3 |
| HU-19 | `modulo_04_recepcion/hu_19_recibir_articulo_vendedor_test.dart` | 2 | 1 | 1 |
| HU-20 | `modulo_04_recepcion/hu_20_entregar_articulo_rentador_test.dart` | 3 | 1 | 2 |
| HU-21 | `modulo_04_recepcion/hu_21_registrar_devolucion_test.dart` | 3 | 1 | 1 |
| HU-22 | `modulo_05_administracion/hu_22_reportar_incidencia_test.dart` | 2 | 1 | 1 |
| HU-23 | `modulo_05_administracion/hu_23_resolver_incidencias_test.dart` | 1 | 1 | 1 |
| HU-24, HU-25 | `modulo_05_administracion/hu_24_25_permisos_suspender_reactivar_test.dart` | 2 | 5 | 1 |
| HU-26 | `modulo_05_administracion/hu_26_bitacora_auditoria_test.dart` | 4 | 1 | 1 |
| HU-27 | `modulo_05_administracion/hu_27_moderar_catalogo_test.dart` | 1 | 3 | 1 |
| HU-28 | `modulo_06_cuenta_seguridad/hu_28_recuperar_contrasena_test.dart` | 5 | 1 | 1 |
| HU-29 | `modulo_06_cuenta_seguridad/hu_29_cambiar_contrasena_test.dart` | 5 | 1 | 1 |
| HU-30 | `modulo_06_cuenta_seguridad/hu_30_sesiones_activas_test.dart` | 2 | 1 | 1 |
| HU-31 | `modulo_06_cuenta_seguridad/hu_31_eliminar_cuenta_test.dart` | 3 | 3 | — |
| HU-32 | `modulo_07_catalogo_descubrimiento/hu_32_favoritos_test.dart` | 2 | 1 | 1 |
| HU-33 | `modulo_07_catalogo_descubrimiento/hu_33_filtros_catalogo_test.dart` | 1 | 2 | 1 |
| HU-34 | `modulo_07_catalogo_descubrimiento/hu_34_categorias_navegacion_test.dart` | 2 | — | 1 |
| HU-35 | `modulo_07_catalogo_descubrimiento/hu_35_relacionados_destacados_test.dart` | 3 | 2 | — |
| HU-36 | `modulo_08_rentas_pagos/hu_36_historial_pagos_comprobantes_test.dart` | 2 | 1 | 1 |
| HU-37 | `modulo_08_rentas_pagos/hu_37_ganancias_vendedor_test.dart` | 4 | 1 | 1 |
| HU-38 | `modulo_08_rentas_pagos/hu_38_aceptar_rechazar_solicitudes_test.dart` | 3 | 3 | — |
| HU-39 | `modulo_08_rentas_pagos/hu_39_cargos_por_retraso_test.dart` | 4 | 2 | 1 |
| HU-40 | `modulo_08_rentas_pagos/hu_40_credito_cancelacion_vendedor_test.dart` | 4 | 2 | — |
| HU-41 | `modulo_09_notificaciones_comunicacion/hu_41_centro_notificaciones_test.dart` | 2 | 2 | 1 |
| HU-42 | `modulo_09_notificaciones_comunicacion/hu_42_chat_vendedor_rentador_test.dart` | 3 | 3 | 1 |
| HU-43 | `modulo_10_confianza_reputacion/hu_43_calificar_resenar_test.dart` | 3 | 1 | 1 |
| HU-44 | `modulo_10_confianza_reputacion/hu_44_reputacion_perfil_test.dart` | 3 | 1 | 1 |
| HU-45 | `modulo_10_confianza_reputacion/hu_45_responder_resenas_test.dart` | 2 | 1 | 1 |
| HU-46 | `modulo_10_confianza_reputacion/hu_46_reportar_usuario_publicacion_mensaje_test.dart` | 2 | 2 | 1 |
| HU-47 | `modulo_11_administracion_complemento/hu_47_dashboard_metricas_test.dart` | 3 | 1 | 1 |
| HU-48 | `modulo_11_administracion_complemento/hu_48_gestionar_categorias_test.dart` | 3 | 1 | 1 |
| HU-49 | `modulo_12_experiencia_transversal/hu_49_tema_claro_oscuro_test.dart` | 2 | 1 | 1 |
| HU-50 | `modulo_12_experiencia_transversal/hu_50_errores_estados_vacios_test.dart` | 3 | — | 3 |
| HU-51 | `modulo_12_experiencia_transversal/hu_51_permisos_camara_qr_test.dart` | — | — | 4 |
| HU-52 | `modulo_12_experiencia_transversal/hu_52_avisos_dentro_de_la_app_test.dart` | 1 | 1 | 2 |

## Contra el backend real

```bash
# backend/: base temporal en Docker y cuentas/catálogo demo
SRUU_SEED_DEMO=true SERVER_PORT=18080 ./mvnw spring-boot:test-run
# app/
SRUU_E2E_API=http://localhost:18080/api flutter test test/integracion_api/backend_real_test.dart
```

Sin `SRUU_E2E_API` esa prueba se omite.

## Alcance

Por omisión la app usa repositorios en memoria. Con
`--dart-define=USE_API=true` (o en `qa`/`prod`) todos los módulos usan el
backend: autenticación, catálogo, fotos, rentas, Recepción, incidencias,
bitácora, reseñas, reportes, categorías y chat. Las reglas que solo puede
garantizar el servidor (hash BCrypt, permisos, firma del QR, optimización de
fotos) se prueban en `backend/src/test` (`./mvnw test`, requiere Docker).
