# Guardrails deterministas y Checkpoints Human-in-the-Loop para prevenir mutaciones destructivas en aplicaciones asistidas por agentes

## 1. Qué se investigó y por qué es relevante para el Habit Tracker

Se investigó cómo combinar validaciones deterministas con puntos de confirmación
humana para reducir mutaciones destructivas iniciadas por una interfaz o un
agente. En este Habit Tracker, borrar un día elimina el track y sus registros
relacionados; sobrescribirlo reemplaza estados de hábitos y objetivos asociados.
Un modelo puede solicitar estas acciones por error, interpretar mal una fecha o
recibir instrucciones maliciosas en texto. La aplicación debe aplicar la regla
de seguridad en el código de dominio y persistencia, no confiar solo en que el
agente siga una instrucción en lenguaje natural.

El patrón evaluado consta de cuatro pasos: validar los argumentos, calcular y
mostrar el impacto, obtener una decisión explícita del usuario y ejecutar la
mutación solo con autorización verificable en la capa de persistencia. La
confirmación no reemplaza validación, transacciones ni controles de acceso; es
un checkpoint visible antes de una operación que elimina o reemplaza historial.

## 2. Fuentes oficiales consultadas

- [Flutter: Build a form with validation](https://docs.flutter.dev/cookbook/forms/validation): valida antes de procesar el envío y presenta errores al usuario.
- [Dart: `String.trim`](https://api.dart.dev/dart-core/String/trim.html) y [Dart: `String.length`](https://api.dart.dev/dart-core/String/length.html): describen el recorte de espacios Unicode y el conteo de unidades UTF-16.
- [OWASP: Input Validation Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Input_Validation_Cheat_Sheet.html): recomienda validación sintáctica y semántica de entradas en el servidor.
- [OWASP: SQL Injection Prevention Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html): recomienda vincular los valores y mantener separada la estructura de las consultas.
- [OWASP: MCP Security Cheat Sheet](https://github.com/OWASP/CheatSheetSeries/blob/master/cheatsheets/MCP_Security_Cheat_Sheet.md): recomienda mínimo privilegio por servidor/herramienta, validación del lado servidor y aprobación humana para operaciones destructivas.
- [Especificación MCP 2025-11-25: Tools](https://modelcontextprotocol.io/specification/2025-11-25/server/tools): define las llamadas a herramientas, recomienda intervención humana y confirmation prompts para operaciones sensibles, y advierte que las anotaciones deben considerarse no confiables si el servidor no lo es.
- [SQLite: `length()`](https://www.sqlite.org/lang_corefunc.html#length): documenta que la función cuenta puntos de código Unicode, a diferencia del conteo UTF-16 de `String.length` en Dart.
- [Dart: `pub outdated`](https://dart.dev/tools/pub/cmd/pub-outdated): documenta la comparación entre versiones actuales, actualizables, resolubles y últimas.

## 3. Aplicación en el código y relación con los PRs

### Guard de acciones y checkpoints

[`ActionGuardService`](../lib/domain/services/action_guard_service.dart) usa una
lista cerrada de acciones (`DELETE_DAILY_TRACK`, `OVERWRITE_DAILY_TRACK` y
`ARCHIVE_HABIT`) y asocia cada una a un `ActionGuardImpact`. `evaluate` rechaza
acciones desconocidas o impactos incompatibles, registra acción, decisión,
impacto y hora, y emite un resultado ligado a la instancia del servicio.
`consumeAuthorization` acepta solo resultados afirmativos del mismo servicio y
una sola vez.

En [`TrackerViewModel`](../lib/presentation/viewmodels/tracker_view_model.dart),
el primer guardado conserva el registro existente. Si el repositorio informa que
la fecha ya tiene contenido, la vista muestra un `AlertDialog` con fecha y
cantidades afectadas; solo tras el botón de confirmación el ViewModel evalúa la
acción con `confirmed: true` y reintenta con `replaceConfirmed`. El borrado sigue
el mismo principio: la vista entrega `confirmed == true`, y el ViewModel no
solicita el borrado si el usuario canceló.

[`SqliteTrackRepository`](../lib/data/repositories/sqlite_track_repository.dart)
consume autorización al sobrescribir dentro de una transacción y exige una
autorización para `deleteByDate`; las claves foráneas eliminan logs y objetivos
dependientes al borrar el track. Las consultas usan parámetros `?`/`whereArgs`.
[`SqliteHabitRepository`](../lib/data/repositories/sqlite_habit_repository.dart)
también exige autorización para archivar un hábito.

### Evidencia del historial de desarrollo

- [PR #3: métricas de dominio y guardas](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/3)
  incorporó reglas del dominio y `ActionGuardService` en el commit
  [`cde1a6f`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/cde1a6f1dba4182c2cba79d74be0a18435db90e8),
  integrado por el merge
  [`62aa97e`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/62aa97ea28c215b8e474f3bc8370c9791ae15694).
- [PR #4: persistencia y UI del tracker](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/4)
  conectó SQLite, las vistas y los diálogos de confirmación en
  [`a0f37d7`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/a0f37d703174bba1608f633a2a5f7a75659f0374),
  integrado por [`25e135d`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/25e135df13691c402289895e81fa9a56c69141ac).
- [PR #5: servidor MCP de solo lectura](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/5)
  añadió las consultas sobre tracks sintéticos en
  [`b8facba`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/b8facba1f9701b2a02a287413e36c682c93a59ce),
  integrado por [`d8895b5`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/d8895b55962719e44db54d2f3e88bbaed8ecc30b).
- [PR #2: CI de análisis, pruebas y artefacto](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/2)
  añadió el workflow en
  [`d6fc5ab`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/d6fc5ab5d7b4c5e5058ea23c6ff1551d751d67dc),
  integrado por [`3462d2e`](https://github.com/Ainhoa87/proyecto-final-habit-tracker/commit/3462d2ea82080beb62259678cbf20c7c978abd6b).

Las pruebas que cubren estas capas son
[`test/domain/action_guard_test.dart`](../test/domain/action_guard_test.dart),
[`test/domain/entities_test.dart`](../test/domain/entities_test.dart),
[`test/data/sqlite_repositories_test.dart`](../test/data/sqlite_repositories_test.dart)
y [`test/presentation/tracker_flow_test.dart`](../test/presentation/tracker_flow_test.dart).
El servidor MCP tiene pruebas de herramientas y transporte en
[`mcp_server/test_server.py`](../mcp_server/test_server.py).

## 4. Resultados y límites encontrados

**Resultados.** Las acciones destructivas están protegidas en varias capas: la
UI explica el impacto; el servicio valida acción, consentimiento e impacto; y
el repositorio vuelve a requerir la autorización antes de tocar SQLite. Las
transacciones evitan dejar parcialmente reemplazados los datos asociados. Los
valores de usuario se validan y se pasan como parámetros a las consultas SQL.
El servidor MCP incorporado al repositorio no ofrece escrituras; sus anotaciones
de solo lectura describen su comportamiento, pero no se consideran el control
de seguridad.

**Límites.** El `auditLog` de `ActionGuardService` vive solo en memoria: no
persiste eventos si el proceso termina, no registra identidad del actor ni la
fecha concreta afectada. El booleano de confirmación llega desde el llamador;
el guard impide ejecutar sin autorización, pero no autentica al usuario ni
constituye una frontera criptográfica. La aplicación local no implementa
cuentas, roles ni aislamiento multiusuario.

Hay diferencias de validación que deben tratarse como límites observables:
`String.length` mide unidades UTF-16, no grafemas visibles; `length(trim(...))`
de SQLite cuenta puntos de código ([documentación de SQLite](https://www.sqlite.org/lang_corefunc.html#length)); y `DateValidator.isValid` valida forma
y calendario pero admite el año `0000`, mientras `DateOnly.parse` lo rechaza.
Además, el `CHECK ... GLOB` de SQLite comprueba el patrón de fecha, no la
existencia del día. Las rutas principales de repositorio convierten fechas a
`DateOnly`, pero conviene unificar las validaciones para que todos los
constructores compartan el mismo contrato. [SQLite: `length`](https://www.sqlite.org/lang_corefunc.html#length).

La auditoría de `pubspec.yaml` confirmó que los paquetes externos declarados
existen y están publicados por editores identificables; no fue posible obtener
una tabla completa de `flutter pub outdated` en este entorno. `cupertino_icons`
está bloqueado en `1.x` mientras pub.dev ya publica `2.0.0`; cualquier salto de
versión requiere revisar compatibilidad.

## 5. Verificación, pruebas y correcciones manuales del agente

Las pruebas actuales cubren decisiones afirmativas y negativas para borrar,
sobrescribir y archivar, el impacto registrado en la auditoría, fechas y textos
de entidades, persistencia SQLite autorizada y los diálogos de sobrescritura y
borrado. El servidor MCP cuenta con una prueba stdio que lista herramientas y
ejecuta una consulta.

En ejecuciones anteriores, las 16 pruebas MCP pasaron con
`python -m pytest mcp_server/test_server.py`. En Windows, una ejecución de
`flutter test` se detuvo cuando Application Control bloqueó `sqlite3.dll` (OS error 4551), antes
de completar las pruebas SQLite. En esta revisión, `flutter pub outdated` no
produjo salida durante 30 segundos y se interrumpió. La invocación directa
`dart pub outdated` terminó con un error de socket al consultar `pub.dev` y un
error al actualizar el estado local de telemetría. Repetir
`flutter --disable-analytics pub outdated` tampoco produjo salida durante 30
segundos y se interrumpió. Por ello no se afirma que el reporte de dependencias
esté completo.

En esta misma revisión, `flutter analyze` y `flutter test` tampoco produjeron
salida durante 45 segundos cada uno y se interrumpieron. Por eso no se atribuye
a esta ejecución un resultado de análisis o de pruebas; el error de Application
Control descrito arriba corresponde a una ejecución anterior.

Correcciones manuales registradas durante el desarrollo:

1. Se normalizó la fecha de `DailyTrack` y sus listas internas se hicieron no
   modificables; se agregaron pruebas de formato, copia e inmutabilidad.
2. Se añadió `impact` a los registros de `ActionGuardService` y pruebas que
   verifican el código de impacto sin guardar datos personales.
3. Se separó el uso de `pytest` del comando `mcp dev`: `-q` pertenece a pytest y
   no es una opción del Inspector.
4. Cuando Application Control bloqueó `mcp.exe`, se agregó una configuración
   para lanzar el servidor con `uv` y Python. La última captura todavía mostraba
   la sesión anterior con `mcp run`; la conexión con la configuración nueva
   queda pendiente de una verificación interactiva.
