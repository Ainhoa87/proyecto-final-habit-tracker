# Arquitectura propuesta

## Objetivo y elección tecnológica

La aplicación se organiza en las tres capas de `AGENTS.md`: `presentation/`, `domain/` y `data/`. Se propone Flutter para construir la interfaz multiplataforma desde una sola base de código, y SQLite mediante `sqflite` para conservar hábitos e historial localmente. Al no depender de un servidor o servicio de sincronización, el MVP puede funcionar sin conexión ni costos recurrentes de infraestructura. SQLite ofrece transacciones locales y consultas reproducibles; combinadas con reglas de dominio puras, las mismas entradas y el mismo estado producen las mismas métricas.

`sqflite` está integrado como dependencia para Android, iOS y escritorio compatible. La aplicación usa adaptadores de plataforma para SQLite nativo, FFI en VM y SQLite web en navegador. `DatabaseHelper` crea el esquema, habilita claves foráneas y siembra siete hábitos iniciales solo cuando la tabla está vacía.

## Capas y flujo

```mermaid
flowchart LR
  subgraph Presentation["presentation/ — Flutter"]
    Widgets[Widgets]
    VM[ViewModels / Controllers]
    Widgets --> VM
  end

  subgraph Domain["domain/ — Dart puro"]
    Guard[ActionGuardService<br/>Checkpoint Human-in-the-Loop]
    Metrics[Casos de uso y métricas]
    Entities[Entidades inmutables<br/>y métricas puras]
    Ports[Contratos de repositorio]
    Metrics --> Entities
  end

  subgraph Data["data/ — persistencia"]
    Repos[Repositorios SQLite]
    DB[(SQLite vía sqflite)]
    Repos --> DB
  end

  VM -->|cálculo de métricas| Metrics
  VM -->|autorización de acciones destructivas| Guard
  VM -->|consultas y mutaciones mediante contratos| Ports
  Repos -.->|implementan| Ports
```

- **`presentation/`:** Widgets, ViewModels/Controllers y coordinación de interacciones. Presenta los resultados del dominio; no contiene fórmulas de negocio ni SQL.
- **`domain/`:** entidades inmutables, reglas y métricas, casos de uso y contratos de repositorio. `ManageHabits` coordina altas, edición, orden y archivo. No importa Flutter ni SQLite. Los cálculos diarios y mensuales son Dart puro.
- **`data/`:** implementaciones de los contratos con SQLite, mapeo de filas a entidades y transacciones. No decide políticas de presentación.

El ViewModel coordina las consultas y mutaciones a través de los contratos de repositorio, y usa los cálculos puros del dominio para presentar métricas. `data/` implementa los contratos; `domain/` no conoce SQLite ni Flutter.

## Freno preventivo: `ActionGuardService`

`ActionGuardService` vive en `lib/domain/services/action_guard_service.dart`. Mantiene la regla de autorización y registra acción, decisión e impacto sin datos sensibles. La capa de presentación muestra los diálogos y entrega la respuesta humana al servicio. Borrar un track, reemplazar una fecha guardada y archivar un hábito pasan por este checkpoint antes de invocar el repositorio que muta datos. Cancelar, cerrar el diálogo o no responder conserva el estado previo.

```mermaid
sequenceDiagram
  actor Usuario
  participant UI as ViewModel / Controller
  participant Guard as ActionGuardService
  participant Repo as Repositorio SQLite

  Usuario->>UI: Solicita borrar, reemplazar o archivar
  UI->>Usuario: Muestra AlertDialog con acción e impacto
  Usuario-->>UI: Confirma o cancela
  UI->>Guard: Evalúa decisión explícita
  alt Confirmación explícita
    Guard-->>UI: Acción autorizada
    UI->>Repo: Mutación con autorización
    Repo-->>UI: Resultado
  else Cancelar, cerrar o no responder
    Guard-->>UI: Acción denegada
    UI-->>Usuario: Datos sin cambios
  end
```

La interfaz no llama directamente al repositorio para una operación protegida. El ViewModel solicita una autorización al servicio y el repositorio valida y consume esa autorización antes de mutar; una cancelación no inicia ninguna mutación.

## Decisiones arquitectónicas (ADR)

### ADR-001 — Dominio puro

**Decisión:** mantener entidades inmutables, fórmulas y reglas en `domain/`, sin imports de Flutter o SQLite; acceder a datos mediante contratos.

**Motivo:** las métricas de hábitos, objetivos y calendario se pueden comprobar con entradas conocidas, sin una base de datos ni una interfaz. Se evita mezclar SQL o estado visual con reglas del producto.

### ADR-002 — Fechas normalizadas

**Decisión:** representar fechas de calendario como texto `YYYY-MM-DD` validado antes de guardar, comparar o presentar.

**Motivo:** el registro es por día, no por instante. El formato evita desplazamientos de zona horaria y permite ordenar fechas válidas lexicográficamente. La validación de dominio confirma que el día existe, incluidos los años bisiestos.

### ADR-003 — Upsert idempotente por fecha

**Decisión:** `DailyTrack.date` identifica como máximo un track. Guardar la misma instantánea repetidamente produce el mismo estado; se usa upsert por fecha dentro de una transacción.

**Motivo:** reintentar un guardado no debe duplicar el día. Una instantánea idéntica es una operación sin cambios; si hay que reemplazar datos distintos de una fecha existente, se exige la confirmación de `ActionGuardService` antes de actualizar. La restricción `UNIQUE` de SQLite protege también ante intentos concurrentes.
