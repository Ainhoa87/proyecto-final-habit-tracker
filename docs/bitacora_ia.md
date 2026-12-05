# Bitácora de uso de IA

## Alcance y herramientas

Se usó **Codex** como agente de programación para analizar el repositorio,
proponer e implementar partes de dominio, persistencia, interfaz y MCP, redactar
documentación y ayudar a diagnosticar errores de herramientas. El agente no
sustituye la revisión de código ni la aprobación del equipo.

También se usaron estas herramientas de desarrollo y verificación:

| Herramienta | Uso en el proyecto |
| --- | --- |
| Flutter / Dart | Ejecutar análisis, pruebas y compilaciones de la aplicación. |
| `sqflite_common_ffi` | Pruebas de repositorios SQLite en VM. |
| Python / `pytest` | Pruebas del servidor MCP y su transporte stdio. |
| MCP Inspector / `uv` | Intentar conectar con el servidor local y probar sus herramientas. |
| Git / GitHub Actions | Ramas, commits, PRs, revisión y CI. |
| Navegación web | Consultar documentación oficial de Flutter, Dart, OWASP y MCP, y fichas de paquetes. |

No se delegaron tareas técnicas a subagentes según el historial disponible. El
trabajo se separó por responsabilidades y PRs: dominio y guardas (PR #3),
persistencia y UI (PR #4), MCP (PR #5) y documentación de seguridad/cierre
(PR #6). Ainhoa87 hizo la revisión humana del PR #6 y lo aprobó.

## Qué se verificó manualmente

- Se contrastaron los documentos con el código de `ActionGuardService`,
  `TrackerViewModel`, los repositorios SQLite, las entidades y el servidor MCP.
- Se revisaron los PRs #2–#6 y los commits enlazados en
  [`investigacion.md`](investigacion.md) frente al historial Git.
- Se revisó que el dominio no importe Flutter ni SQLite, que las consultas de
  repositorio enlacen parámetros, que las mutaciones estén en transacciones y
  que borrar/sobrescribir/archivar consuma autorización.
- La rama del PR #6 pasó en GitHub Actions `flutter analyze`,
  `flutter test --coverage` y `flutter build apk --debug`.
- En el equipo Windows, las ejecuciones locales de `flutter analyze` y
  `flutter test` se quedaron sin salida y se interrumpieron; una ejecución
  anterior también fue bloqueada al cargar `sqlite3.dll` (OS error 4551).
  Se distingue este impedimento local del resultado verde de CI.
- `flutter pub outdated` no completó por problemas de red. La revisión manual de
  `pubspec.yaml`, `pubspec.lock` y pub.dev quedó documentada en
  [`seguridad.md`](seguridad.md); no se presenta como una salida exitosa de
  `pub outdated`.
- Las 16 pruebas MCP pasaron en una ejecución anterior con
  `python -m pytest mcp_server/test_server.py`. La conexión interactiva nueva
  de Inspector con la configuración alternativa no quedó confirmada por una
  captura posterior.

## Errores reales del agente detectados y corregidos

El historial y los cambios resultantes permiten documentar estos tres casos; no
se presentan como reales los ejemplos hipotéticos de abajo.

### 1. `DailyTrack`: fecha y colecciones mutables

- **Error:** el constructor no normalizaba la fecha y retenía listas que el
  llamador podía modificar.
- **Detección:** al revisar manualmente la entidad frente al contrato de fecha e
  inmutabilidad se observó que el estado expuesto podía dejar de representar la
  instantánea construida.
- **Corrección:** se usa `DateValidator.normalizeOrThrow` y se copian ambas
  listas mediante `List.unmodifiable`.
- **Evidencia:** [`entities_test.dart`](../test/domain/entities_test.dart) cubre
  recorte, fecha inválida, copia e inmutabilidad. Se integró en
  [PR #4](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/4),
  commit [`a0f37d7`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/a0f37d703174bba1608f633a2a5f7a75659f0374).

### 2. Auditoría sin el impacto autorizado

- **Error:** el registro de `ActionGuardService` no incluía `impact`.
- **Detección:** la revisión de `ActionAuditEntry.toMap()` mostró que no
  conservaba qué consecuencia se había autorizado.
- **Corrección:** se añadió `impact` a `ActionAuditEntry` y a su serialización.
- **Evidencia:** [`action_guard_test.dart`](../test/domain/action_guard_test.dart)
  verifica el código estable y que la auditoría no registre datos personales.
  El cambio está en [PR #4](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/4),
  commit [`a0f37d7`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/a0f37d703174bba1608f633a2a5f7a75659f0374).

### 3. Diagnóstico de comandos y conexión del Inspector MCP

- **Error/incompletitud:** se confundió `-q` de `pytest` con las opciones de
  `mcp dev`; además, la solución alternativa para Windows quedó sin una
  verificación interactiva concluyente.
- **Detección:** la consola devolvió `No such option: -q`; Application Control
  bloqueó `pytest.exe`/`mcp.exe` (OS error 4551). Luego, una captura aún mostraba
  la sesión anterior ejecutando `mcp run` y `Connection closed`.
- **Corrección:** se separaron las instrucciones (`python -m pytest ...` y
  `mcp dev ...` sin opciones de pytest) y se añadió
  [`mcp-inspector.json`](../mcp-inspector.json), que lanza `server.py` con `uv`
  y Python. [`mcp.md`](mcp.md) instruye detener la sesión vieja y abrir una
  nueva.
- **Límite:** no se afirma que la conexión con la configuración alternativa se
  haya probado; el cambio está en [PR #5](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/5).

No se registran como errores reales los ejemplos hipotéticos de dividir por cero,
importar widgets Flutter en el dominio o ejecutar un `DELETE` sin guard. El
cálculo de objetivos trata el caso vacío como `null` y tiene prueba; el dominio
permanece libre de imports Flutter/SQLite; y el repositorio exige autorización
para borrar. Se incluyen aquí solo incidentes observados en el desarrollo.

## Referencias de trazabilidad

- [PR #3: dominio y guardas](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/3)
- [PR #4: SQLite y UI](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/4)
- [PR #5: servidor MCP](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/5)
- [PR #6: seguridad e investigación, aprobado y fusionado](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/6)
