# API local y esquema SQLite

Esta API es interna a la aplicación; no es una API HTTP. `data/` implementa los repositorios de almacenamiento local y `domain/` declara las entidades y contratos que usan los casos de uso. Los nombres de tabla se muestran tal como se crearán en SQLite.

## Relaciones

```mermaid
erDiagram
  Habit ||--o{ HabitLog : registra
  DailyTrack ||--o{ HabitLog : contiene
  DailyTrack ||--o{ DailyObjective : contiene

  Habit {
    INTEGER id PK
    TEXT name
    INTEGER order_index
    TEXT created_date
    TEXT archived_date
  }
  DailyTrack {
    INTEGER id PK
    TEXT date UK
  }
  HabitLog {
    INTEGER id PK
    INTEGER daily_track_id FK
    INTEGER habit_id FK
    INTEGER is_completed
  }
  DailyObjective {
    INTEGER id PK
    INTEGER daily_track_id FK
    TEXT text
    INTEGER is_completed
  }
```

`HabitLog` guarda el estado de un hábito en un track diario. `DailyObjective` guarda cada objetivo puntual de la fecha de su track. La fecha de un objetivo se obtiene mediante la relación con `DailyTrack`, evitando duplicar el valor.

## Esquema relacional

Los campos de fecha guardan texto con forma `YYYY-MM-DD`. SQLite verifica la forma básica; el dominio también valida que sea una fecha real del calendario. Los booleanos se almacenan como `INTEGER` (`0` = falso, `1` = verdadero). La validación de textos en la aplicación rechaza `trim().isEmpty` y más de 100 caracteres.

```sql
CREATE TABLE Habit (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 100),
  order_index INTEGER NOT NULL DEFAULT 0,
  created_date TEXT NOT NULL
    CHECK (created_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  archived_date TEXT
    CHECK (archived_date IS NULL OR archived_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  CHECK (archived_date IS NULL OR archived_date >= created_date)
);

CREATE TABLE DailyTrack (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  "date" TEXT NOT NULL UNIQUE
    CHECK ("date" GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]')
);

CREATE TABLE HabitLog (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  daily_track_id INTEGER NOT NULL,
  habit_id INTEGER NOT NULL,
  is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
  UNIQUE (daily_track_id, habit_id),
  FOREIGN KEY (daily_track_id) REFERENCES DailyTrack(id) ON DELETE CASCADE,
  FOREIGN KEY (habit_id) REFERENCES Habit(id) ON DELETE RESTRICT
);

CREATE TABLE DailyObjective (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  daily_track_id INTEGER NOT NULL,
  text TEXT NOT NULL CHECK (length(trim(text)) BETWEEN 1 AND 100),
  is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
  FOREIGN KEY (daily_track_id) REFERENCES DailyTrack(id) ON DELETE CASCADE
);

CREATE INDEX HabitLog_habit_id_idx ON HabitLog(habit_id);
CREATE INDEX DailyObjective_track_id_idx ON DailyObjective(daily_track_id);
```

La unicidad de `(daily_track_id, habit_id)` evita registrar dos estados para el mismo hábito en la misma fecha. `order_index` no es único: los empates se resuelven por el menor índice según la regla de dominio. Los hábitos se archivan con `archived_date` y se conservan para el historial; no se borran físicamente en el flujo normal. El borrado confirmado de un `DailyTrack` elimina sus logs y objetivos relacionados mediante `ON DELETE CASCADE`.

Un hábito está vigente en la fecha `d` cuando `created_date <= d` y (`archived_date IS NULL` o `d < archived_date`). El caso de uso valida esta vigencia al escribir `HabitLog`; un log ausente equivale a hábito no completado. La tasa mensual usa el número real de días del mes como denominador, tal como establece `spec/spec.md`; los registros no cambian ese denominador.

En la inicialización de SQLite se debe activar `PRAGMA foreign_keys = ON`. Las versiones del esquema se gestionan con migraciones incrementales; una migración no debe borrar tracks o historial existentes.

## Contratos de repositorio

Los siguientes contratos son descriptivos y pertenecen a la API interna; no son código implementado todavía. `DateOnly` representa una fecha ya validada y normalizada. `DailyTrackSnapshot` agrupa el track y sus logs/objetivos para guardarlos atómicamente.

```dart
abstract interface class HabitRepository {
  Future<List<Habit>> listOrdered();
  Future<List<Habit>> listActiveFor(DateOnly date);
  Future<Habit> create(HabitDraft draft);
  Future<void> update(Habit habit);
  Future<void> archive(int habitId, DateOnly archivedDate);
}

abstract interface class DailyTrackRepository {
  Future<DailyTrackSnapshot?> getByDate(DateOnly date);
  Future<List<DailyTrackSummary>> getBetween(DateOnly start, DateOnly end);
  Future<UpsertResult> upsertByDate(
    DailyTrackSnapshot snapshot, {
    required ExistingDatePolicy existingDatePolicy,
  });
  Future<void> deleteByDate(DateOnly date);
}

abstract interface class HabitLogRepository {
  Future<List<HabitLog>> listForTrack(int dailyTrackId);
  Future<void> setCompletion(int dailyTrackId, int habitId, bool completed);
}

abstract interface class DailyObjectiveRepository {
  Future<List<DailyObjective>> listForTrack(int dailyTrackId);
  Future<DailyObjective> add(int dailyTrackId, ObjectiveDraft draft);
  Future<void> update(DailyObjective objective);
}
```

- Los casos de uso acceden a estos contratos; solo `data/` contiene SQL y depende de `sqflite`.
- `upsertByDate` inserta si no hay fecha. Si ya existe una instantánea idéntica, devuelve `unchanged` sin escribir. Si los datos difieren y la política es `preserveExisting`, devuelve `dateAlreadyExists` sin mutación. La política `replaceConfirmed` solo se utiliza después de una confirmación afirmativa de `ActionGuardService`; el reemplazo de track y filas relacionadas ocurre en una transacción.
- `deleteByDate` se invoca únicamente después de la confirmación protegida. El archivado también pasa por `ActionGuardService`; conserva la fila de `Habit` y registra `archived_date`.
- El caso de uso diario puede combinar track, logs y objetivos en una operación transaccional para que un error no deje un día parcialmente guardado.
- La tasa diaria/mensual y `dailyScore` son cálculos de dominio, no métodos de almacenamiento.

## Asincronía y errores

Todas las operaciones de almacenamiento retornan `Future`; las consultas y escrituras no bloquean la UI. Los ViewModels/Controllers esperan el resultado, exponen estado de carga y convierten los fallos en mensajes claros. Las métricas puras se calculan con los datos ya obtenidos.

Los repositorios devuelven `null` para una búsqueda opcional sin resultado y listas vacías para colecciones vacías. Fallos de escritura o lectura se propagan como errores tipados de repositorio (`StorageException` o subtipos), conservando la causa técnica en `data/` sin mostrar SQL ni trazas al usuario. Como mínimo se distinguen:

- **Conflicto de fecha (`dateAlreadyExists`):** resultado esperado al intentar crear sobre una fecha existente; no muta datos y permite solicitar confirmación antes de reintentar como reemplazo.
- **Validación o restricción:** entrada inválida o violación de `UNIQUE`, `CHECK` o clave foránea; no se informa como guardado exitoso.
- **Fallo de almacenamiento/transacción:** error de apertura, lectura, escritura, migración o commit; la transacción se revierte y se ofrece reintentar sin perder el estado previo.
- **Registro inexistente:** una operación que requiere una entidad existente devuelve un resultado tipado de no encontrado; las lecturas opcionales siguen usando `null`.

Las operaciones que escriben varias tablas usan transacciones SQLite. Si falla cualquier paso, se revierte el conjunto completo. La presentación nunca interpreta errores mediante mensajes específicos de SQLite ni hace reintentos que puedan eludir `ActionGuardService`.
