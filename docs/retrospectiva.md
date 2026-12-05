# Retrospectiva del proyecto

## Vibe coding y agentic engineering

El *vibe coding* ayuda a explorar una interfaz y llegar pronto a una primera
versión visible. En este proyecto, ese ritmo fue útil para avanzar por las
vistas de Hoy, Calendario y Analítica. Su límite aparece cuando una descripción
natural deja implícitas reglas como fechas válidas, objetivos vacíos, datos
históricos o confirmaciones antes de borrar.

El *agentic engineering* fue más fiable cuando el trabajo se acotó con
`AGENTS.md`, `spec/spec.md`, contratos de `docs/api.md`, capas con
responsabilidades explícitas y pruebas que describen bordes. El agente pudo
proponer implementación y documentación, pero el equipo conservó la revisión
del diff, la ejecución de CI y la aprobación humana de cada integración. Los
errores recogidos en [`bitacora_ia.md`](bitacora_ia.md) muestran por qué la
generación rápida por sí sola no garantiza inmutabilidad, trazabilidad ni un
flujo de comandos correcto.

## Qué funcionó bien en el ciclo de vida

- Definir primero reglas de dominio y límites de arquitectura redujo la lógica
  de negocio dentro de los widgets y evitó acoplar el dominio a SQLite.
- Separar dominio, persistencia, presentación y servidor MCP permitió revisar
  métricas y validaciones sin confundirlas con SQL o código de interfaz.
- `ActionGuardService` hizo explícito el paso de confirmación para borrar,
  sobrescribir y archivar. Las pruebas cubren autorización afirmativa,
  denegación, impacto y consumo de un solo uso.
- SQLite con transacciones, claves únicas y parámetros enlazados dio una
  persistencia local comprobable; las pruebas en memoria cubren las operaciones
  de repositorio.
- Los PRs pequeños hicieron visible la secuencia: [#2 CI](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/2),
  [#3 dominio](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/3),
  [#4 datos y UI](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/4),
  [#5 MCP](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/5) y
  [#6 documentación](https://github.com/Ainhoa87/proyecto-final-habit-tracker/pull/6).
- La CI de GitHub ejecutó análisis, pruebas con cobertura y compilación de APK;
  la revisión humana verificó el PR de cierre antes del merge.
- El MCP usa datos de demostración y herramientas solo lectura, de modo que un
  agente conectado no puede editar el historial de la aplicación.

## Límites conocidos del MVP

- Los hábitos e historiales viven en SQLite local. No hay cuentas, sincronización,
  copia de seguridad/restauración ni recuperación de un track eliminado.
- El registro de `ActionGuardService` vive en memoria y se pierde al cerrar el
  proceso; no es una bitácora durable ni identifica al usuario.
- El servidor MCP lee `mcp_server/demo_tracks.json`; no consulta la base SQLite
  usada por la aplicación. Sus resultados son demostrativos, no el historial
  real de la persona que usa Ritmo.
- La validación de fecha está repartida entre `DateValidator`, `DateOnly` y el
  `CHECK ... GLOB` de SQLite. `DateValidator.isValid` acepta el año `0000`,
  `DateOnly.parse` lo rechaza y el `GLOB` solo valida la forma. Conviene
  unificar el contrato en una iteración futura.
- En este entorno Windows, Application Control bloqueó algunos ejecutables
  (`pytest.exe`, `mcp.exe` y una carga local de `sqlite3.dll`). La CI sí completó
  análisis, pruebas y build en PR #6; la conexión interactiva del Inspector con
  la configuración alternativa todavía no se documenta como comprobada.
- `flutter pub outdated` no pudo terminar por conectividad en el entorno de
  desarrollo. El inventario manual de dependencias está en
  [`seguridad.md`](seguridad.md), pero no reemplaza futuras ejecuciones de la
  herramienta cuando la red esté disponible.
- No hay todavía capturas de la app en `evidencias/`; el README indica los
  nombres de archivo para añadirlas cuando se disponga de imágenes reales.

## Cierre

La principal lección es que la productividad del agente aumenta cuando se
combina con límites deterministas: reglas de dominio pequeñas, autorizaciones
consumibles, SQL parametrizado, pruebas repetibles, PR revisable y CI. Para una
siguiente versión, las prioridades técnicas son añadir respaldo de datos,
persistir una auditoría apropiada para el modelo local y completar la evidencia
visual y la prueba interactiva del MCP Inspector.
