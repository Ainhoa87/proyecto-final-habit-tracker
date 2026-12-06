# API local y esquema SQLite

Esta es una API interna de Dart para persistencia local; no expone endpoints HTTP.
Las interfaces de `lib/domain/repositories/repository_contracts.dart` las implementan
los repositorios en `lib/data/repositories/`. El esquema de esta página refleja
las tablas creadas por `DatabaseHelper` en `lib/data/database_helper.dart`.

## Tablas y relaciones

```mermaid
erDiagram
  habits ||--o{ habit_logs : tiene
  daily_tracks ||--o{ habit_logs : contiene
  daily_tracks ||--o{ daily_objectives : contiene

  habits {
    INTEGER id PK
    TEXT name
    INTEGER order_index
    TEXT created_date
    TEXT archived_date
  }
  daily_tracks {
    INTEGER id PK
    TEXT date UK
  }
  habit_logs {
    INTEGER id PK
    INTEGER daily_track_id FK
    INTEGER habit_id FK
    INTEGER is_completed
  }
  daily_objectives {
    INTEGER id PK
    INTEGER daily_track_id FK
    TEXT text
    INTEGER is_completed
  }
```

Los nombres anteriores son los nombres literales de las tablas y columnas de SQLite.
`daily_tracks.date` es único y se valida como una fecha real `YYYY-MM-DD`.
Los campos booleanos usan `INTEGER` (`0` = falso, `1` = verdadero).
Textos de hábitos y objetivos admiten entre 1 y 100 caracteres después de `trim()`.
Las claves foráneas están habilitadas y los índices son `habits_order_index_idx`,
`habit_logs_habit_id_idx` y `daily_objectives_track_id_idx`.

El borrado confirmado de un track elimina sus registros relacionados mediante
`ON DELETE CASCADE`. Un hábito se archiva con `archived_date` y se conserva para
el historial; sus registros anteriores no se eliminan. Los siete hábitos iniciales
se insertan solo si `habits` está vacía.

## Contratos implementados

```dart
abstract interface class HabitRepository {
  Future<List<Habit>> listOrdered();
  Future<List<Habit>> listActiveFor(DateOnly date);
  Future<Habit> create(HabitDraft draft);
  Future<void> update(Habit habit);
  Future<void> reorder(List<int> orderedHabitIds);
  Future<void> archive(
    int habitId,
    DateOnly archivedDate, {
    required ActionGuardResult authorization,
  });
}

abstract interface class DailyTrackRepository {
  Future<DailyTrackSnapshot?> getByDate(DateOnly date);
  Future<List<DailyTrackSummary>> getBetween(DateOnly start, DateOnly end);
  Future<UpsertResult> upsertByDate(
    DailyTrackSnapshot snapshot, {
    required ExistingDatePolicy existingDatePolicy,
    ActionGuardResult? authorization,
  });
  Future<void> deleteByDate(
    DateOnly date, {
    required ActionGuardResult authorization,
  });
}
```

`HabitDraft` valida y normaliza el nombre. `DailyTrackSnapshot` envuelve un
`DailyTrack` con sus `HabitLog` y `DailyObjective`. En esta versión no hay
repositorios separados para logs u objetivos: el repositorio de tracks guarda y
lee el agregado completo de forma transaccional.

`ManageHabits` coordina crear, renombrar, reordenar y archivar usando
`HabitRepository`. Para archivar, evalúa la confirmación con
`ActionGuardService` y entrega la autorización al repositorio.

`listActiveFor(date)` devuelve hábitos cuya fecha de creación ya llegó y que
no se habían archivado todavía en esa fecha. `listOrdered()` incluye los hábitos
archivados y ordena por `order_index, id` para poder conservar el historial y
presentar un orden estable.

## Escritura protegida y resultados

`upsertByDate` inserta el track si la fecha no existe. Si ya existe el mismo
contenido devuelve `unchanged`. Cuando el contenido difiere y la política es
`preserveExisting` devuelve `dateAlreadyExists` sin modificar la base.
Reemplazar un día requiere `replaceConfirmed` junto con una autorización afirmativa
emitida por `ActionGuardService`. El track, logs y objetivos se actualizan dentro
de una transacción.

`deleteByDate` y `archive` también exigen una autorización válida del
`ActionGuardService`. El repositorio comprueba y consume cada autorización una sola
vez antes de iniciar la mutación. El archivado registra su fecha y conserva el historial.
`ActionAuditEntry` registra acción, decisión, impacto y hora, sin incluir nombres,
objetivos u otros datos personales.

Las métricas diarias y mensuales se calculan en `lib/domain/usecases/` con datos ya
leídos; SQL permanece en `lib/data/`. Las consultas opcionales devuelven
`null` si no hay track y las colecciones vacías se representan con listas vacías.
Errores de almacenamiento se encapsulan en `StorageException`; un fallo dentro de
una transacción revierte el conjunto de cambios.
