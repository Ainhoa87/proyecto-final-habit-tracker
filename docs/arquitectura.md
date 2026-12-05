# Arquitectura propuesta

## Objetivo y elección tecnológica

La aplicación se organiza en las tres capas de `AGENTS.md`: `presentation/`, `domain/` y `data/`. Se propone Flutter para construir la interfaz multiplataforma desde una sola base de código, y SQLite mediante `sqflite` para conservar hábitos e historial localmente. Al no depender de un servidor o servicio de sincronización, el MVP puede funcionar sin conexión ni costos recurrentes de infraestructura. SQLite ofrece transacciones locales y consultas reproducibles; combinadas con reglas de dominio puras, las mismas entradas y el mismo estado producen las mismas métricas.

`sqflite` es la elección para las plataformas de despliegue donde su adaptador esté configurado. Esta es una decisión de arquitectura: el proyecto todavía no incorpora `sqflite` como dependencia.

## Capas y flujo

```mermaid
flowchart LR
  subgraph Presentation["presentation/ — Flutter"]
    Widgets[Widgets]
    VM[ViewModels / Controllers]
    Guard[ActionGuardService<br/>Checkpoint Human-in-the-Loop]
    Widgets --> VM
    VM --> Guard
  end

  subgraph Domain["domain/ — Dart puro"]
    UseCases[Casos de uso]
    Entities[Entidades inmutables<br/>y métricas puras]
    Ports[Contratos de repositorio]
    UseCases --> Entities
    UseCases --> Ports
  end

  subgraph Data["data/ — persistencia"]
    Repos[Repositorios SQLite]
    DB[(SQLite vía sqflite)]
    Repos --> DB
  end

  VM -->|comandos y consultas| UseCases
  UseCases -->|flujo de ejecución por contratos| Repos
  Repos -.->|implementan| Ports
```

- **`presentation/`:** Widgets, ViewModels/Controllers y coordinación de interacciones. Presenta los resultados del dominio; no contiene fórmulas de negocio ni SQL.
- **`domain/`:** entidades inmutables, reglas y métricas, casos de uso y contratos de repositorio. No importa Flutter ni SQLite. Los cálculos diarios y mensuales son Dart puro.
- **`data/`:** implementaciones de los contratos con SQLite, mapeo de filas a entidades y transacciones. No decide políticas de presentación.

El flujo del diagrama representa llamadas en ejecución: los casos de uso solicitan datos mediante contratos del dominio y los repositorios de `data/` los implementan. La dependencia de compilación va en sentido inverso para esos contratos: `data/` conoce las interfaces, mientras que `domain/` no conoce SQLite.

## Freno preventivo: `ActionGuardService`

`ActionGuardService` vive en la coordinación de presentación porque necesita mostrar la solicitud y recibir una decisión humana. Borrar un track diario, reemplazar una fecha guardada y archivar un hábito pasan por este checkpoint antes de invocar el caso de uso que muta datos. La solicitud muestra la acción y su impacto. Confirmar explícitamente permite continuar; cancelar, cerrar el diálogo o no responder conserva el estado previo.

```mermaid
sequenceDiagram
  actor Usuario
  participant UI as ViewModel / Controller
  participant Guard as ActionGuardService
  participant UC as Caso de uso
  participant Repo as Repositorio SQLite

  Usuario->>UI: Solicita borrar, reemplazar o archivar
  UI->>Guard: Solicita confirmación e informa el impacto
  Guard->>Usuario: Muestra acción, fecha/hábito e impacto
  alt Confirmación explícita
    Usuario->>Guard: Confirma
    Guard-->>UI: Acción autorizada
    UI->>UC: Ejecuta operación
    UC->>Repo: Mutación en transacción
    Repo-->>UC: Resultado
    UC-->>UI: Éxito
  else Cancelar, cerrar o no responder
    Usuario->>Guard: Cancela o cierra
    Guard-->>UI: Acción denegada
    UI-->>Usuario: Datos sin cambios
  end
```

La interfaz no debe llamar directamente al método de repositorio para una operación protegida. El caso de uso recibe la operación solamente tras la confirmación; una cancelación no inicia ninguna mutación.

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
