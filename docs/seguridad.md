# Seguridad del Habit Tracker

**Revisión estática:** 2026-12-05. Alcance: código Dart/Flutter, persistencia SQLite,
servidor MCP, configuración de dependencias e historial Git local alcanzable.
No es una prueba de penetración ni una garantía de ausencia de vulnerabilidades.

## Modelo de amenazas

| Amenaza | Impacto | Controles observados | Riesgo residual |
| --- | --- | --- | --- |
| Borrado accidental o sobrescritura de un día | Pérdida de tracks, estados de hábitos y objetivos históricos. | `AlertDialog` explica el impacto; `ActionGuardService` requiere confirmación y el repositorio consume una autorización de un solo uso. Las operaciones están dentro de transacciones. | No existe recuperación de borrado ni bitácora durable; el historial es local. |
| Texto vacío, excesivo o malformado en hábitos y objetivos | Estado inválido, errores de persistencia o uso inesperado de texto en otras capas. | Recorte con `trim()`, límites de 1–100 unidades de `String.length`, validación en dominio/ViewModel/repositorio y `CHECK` en SQLite. Las consultas usan argumentos enlazados. | `String.length` cuenta unidades UTF-16, no caracteres gráficos; la validación de una fecha de año `0000` no es uniforme en todos los constructores. |
| Secretos incluidos en Git | Uso no autorizado de servicios y credenciales que permanecen accesibles en commits antiguos. | `.gitignore` excluye `.env` y `.env.*`, con excepción explícita para `.env.example`. En el árbol y los 21 commits alcanzables revisados no hay archivos `.env`; un escaneo de patrones comunes no detectó tokens conocidos ni marcadores de claves privadas. | El escaneo por patrones no detecta todos los secretos; no se verificó el estado de Secret Scanning de GitHub. |
| Herramientas MCP con permisos excesivos | Un agente podría modificar datos o ejecutar acciones fuera de su propósito. | `mcp_server` ofrece solo tres consultas sobre JSON sintético local; no define herramientas de escritura/borrado ni recibe rutas arbitrarias. | `readOnlyHint` es una anotación informativa del protocolo, no una barrera de ejecución. La garantía proviene de que el código no expone mutaciones. |

OWASP recomienda validar los datos en el servidor y tratar la validación como una
defensa adicional, no como sustituto de consultas parametrizadas. También
recomienda separar la estructura SQL de sus valores mediante binding. [OWASP:
Input Validation](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html),
[OWASP: SQL Injection Prevention](https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html).
La especificación MCP requiere validar entradas y recomienda confirmación del
usuario para operaciones sensibles. [MCP: Tools, seguridad](https://modelcontextprotocol.io/specification/2025-11-25/server/tools).

## Controles implementados

### Entradas, fechas y SQL

- `Habit` y `HabitDraft` recortan el nombre y rechazan cadenas vacías o de más de
  100 unidades según `String.length`. `TrackerViewModel.addObjective` y
  `DailyObjective.createValidated` aplican la misma regla a los objetivos.
- El constructor simple de `DailyObjective` solo recorta el texto; la condición
  se expone mediante `isValid` y se vuelve a aplicar al crear objetivos validados,
  al guardar snapshots y en `daily_objectives` mediante `CHECK`.
- `DateValidator` recorta la fecha, exige `YYYY-MM-DD` y comprueba mes, día y
  años bisiestos. `DateOnly.parse` además rechaza el año cero. La tabla SQLite
  comprueba la forma mediante `GLOB`; esa restricción por sí sola no valida que el
  día exista en el calendario.
- Los repositorios pasan valores a SQLite mediante `whereArgs` y mapas de
  inserción. El SQL dinámico visible en `SqliteTrackRepository` tiene parámetros
  `?`; los nombres y objetivos no se concatenan como SQL.
- Las restricciones de la base refuerzan texto de 1–100, valores booleanos,
  unicidad de fecha y relaciones foráneas. SQLite `length(trim(...))` cuenta
  puntos de código, mientras Dart `String.length` cuenta unidades UTF-16; ambos
  controles se aplican, pero la medida no es idéntica para todos los caracteres.
  Las consultas por fecha reciben `DateOnly`.

Flutter documenta la validación en formularios antes de procesar el envío; el
proyecto añade validación en dominio y persistencia para que no dependa solo de
la interfaz. Dart define `trim()` como eliminación de espacios Unicode al inicio
y al final; `String.length` cuenta unidades UTF-16, por lo que el límite de 100
no equivale siempre a 100 grafemas visibles. [Flutter: validación de formularios](https://docs.flutter.dev/cookbook/forms/validation),
[Dart: `String.trim`](https://api.dart.dev/dart-core/String/trim.html),
[Dart: `String.length`](https://api.dart.dev/dart-core/String/length.html).

### Confirmación, mínimo privilegio y auditoría

- Para sobrescribir, la interfaz primero intenta guardar con política
  `preserveExisting`. Si el día ya existe, presenta un diálogo que muestra la
  fecha y las cantidades de registros que se reemplazarían. Solo la respuesta
  afirmativa vuelve a invocar el guard con `confirmed: true`.
- Para borrar, la interfaz muestra un diálogo equivalente. Si no hay confirmación,
  el ViewModel no llama al borrado. Los repositorios de tracks y hábitos exigen
  `ActionGuardResult`; el guard restringe las acciones permitidas, verifica que
  el impacto coincida y permite consumir cada autorización afirmativa una sola vez.
- `ActionAuditEntry` registra acción, resultado, impacto y hora UTC al serializar.
  No guarda nombre de objetivo, contenido del track ni fecha del registro. La
  bitácora es una lista en memoria, no un almacenamiento de auditoría durable.
- `mcp_server/server.py` publica exactamente `listar_meses_disponibles`,
  `consultar_resumen_mensual` y `consultar_dia`. Carga únicamente
  `mcp_server/demo_tracks.json`; no ofrece SQL ni herramientas de escritura. Los
  datos de ejemplo son sintéticos.
- La especificación MCP advierte que las anotaciones de herramientas deben
  considerarse no confiables salvo que el servidor sea de confianza, y pide que
  el cliente permita intervención humana. Por eso `readOnlyHint` describe la
  herramienta, pero el límite efectivo aquí es su implementación sin mutaciones.
  [Especificación MCP: Tools](https://modelcontextprotocol.io/specification/2025-11-25/server/tools),
  [OWASP: MCP Security Cheat Sheet](https://github.com/OWASP/CheatSheetSeries/blob/master/cheatsheets/MCP_Security_Cheat_Sheet.md).

### Secretos y archivos de entorno

Se añadieron reglas para ignorar `.env` y `.env.*`; `.env.example` queda permitido
como plantilla de marcadores. No hay `.env`, `.env.example` ni archivos de entorno
registrados en el árbol o en el historial Git revisado. El escaneo local cubrió 21
commits alcanzables y patrones comunes de tokens de GitHub, AWS, OpenAI y
marcadores de claves privadas; no encontró coincidencias. Es una comprobación
heurística, no sustituye escaneo de secretos completo ni la rotación de una
credencial si alguna vez se filtra. [OWASP: Secrets Management](https://cheatsheetseries.owasp.org/cheatsheets/Secrets_Management_Cheat_Sheet.html),
[GitHub: Secret scanning](https://docs.github.com/en/code-security/concepts/secret-security/secret-scanning).

## Auditoría de dependencias

Se revisaron `pubspec.yaml`, `pubspec.lock` y las fichas de pub.dev el
2026-12-05. `flutter pub outdated` no produjo salida durante 30 segundos y se
interrumpió. La invocación equivalente `dart pub outdated` terminó con un error
de socket al consultar `pub.dev` y otro al actualizar el archivo local de sesión
de telemetría. Repetir con analítica desactivada tampoco produjo salida durante
30 segundos. Por tanto, no se presenta una tabla `outdated` como si hubiera
terminado correctamente.

Los nombres siguientes existen en pub.dev y el lockfile contiene las versiones
resueltas indicadas. El editor y la fecha de publicación son evidencia observable
de mantenimiento, no una garantía futura. Las dependencias `flutter` y
`flutter_test` provienen del SDK y no son paquetes externos de pub.dev.

| Paquete | Restricción declarada | Versión bloqueada | Evidencia de publicación/estado |
| --- | --- | --- | --- |
| [`path`](https://pub.dev/packages/path) | `^1.9.1` | `1.9.1` | Publicado por `dart.dev`; la ficha consultada muestra `1.9.1` como versión actual. |
| [`path_provider`](https://pub.dev/packages/path_provider) | `^2.1.6` | `2.1.6` | Publicado por `flutter.dev`; ficha actualizada/publicada hace cinco meses al revisar. |
| [`sqflite`](https://pub.dev/packages/sqflite) | `^2.4.6` | `2.4.6` | Publicado por `tekartik.com`; publicación de hace 25 días al revisar. |
| [`sqflite_ffi`](https://pub.dev/packages/sqflite_ffi) | `^0.1.1+2` | `0.1.1+2` | Publicado por `tekartik.com`; publicación de hace 25 días al revisar. |
| [`sqflite_common_ffi_web`](https://pub.dev/packages/sqflite_common_ffi_web) | `^1.3.1` | `1.3.1` | Publicado por `tekartik.com`; publicación de hace cuatro días al revisar. |
| [`cupertino_icons`](https://pub.dev/packages/cupertino_icons) | `^1.0.8` | `1.0.9` | Publicado por `flutter.dev`; pub.dev ya muestra `2.0.0`. La restricción `^1.0.8` excluye esa versión mayor, así que conviene revisar la actualización por separado. |
| [`sqflite_common_ffi`](https://pub.dev/packages/sqflite_common_ffi) (desarrollo/pruebas) | `^2.4.7` | `2.4.7` | Publicado por `tekartik.com`; publicación de hace 24 días al revisar. |
| [`flutter_lints`](https://pub.dev/packages/flutter_lints) (desarrollo) | `^6.0.0` | `6.0.0` | Publicado por `flutter.dev`; la ficha consultada muestra `6.0.0`. |

La documentación de Pub describe que `outdated` compara versiones actuales,
actualizables, resolubles y últimas. La comparación no pudo verificarse en esta
máquina por la falla de red; el inventario anterior es una revisión manual de las
fichas de pub.dev y el lockfile. [Dart: `pub outdated`](https://dart.dev/tools/pub/cmd/pub-outdated).
