# Habit Tracker — especificación funcional

## 1. Propósito

Habit Tracker ayuda a una persona a registrar hábitos recurrentes y objetivos puntuales por fecha, revisar el historial y entender su progreso diario y mensual. El MVP es individual y guarda los datos localmente en SQLite. Esta especificación y sus escenarios de aceptación deben guiar la implementación antes de crear o modificar código en `lib/`.

## 2. Usuarios y alcance

El usuario objetivo es una persona que quiere construir o mantener rutinas y cumplir objetivos personales, como estudiantes y adultos interesados en bienestar, aprendizaje o productividad.

El MVP incluye:

- Crear, editar, ordenar y archivar hábitos recurrentes.
- Registrar el cumplimiento de cada hábito activo para una fecha.
- Añadir, editar y marcar como completados objetivos puntuales asociados a una fecha.
- Mostrar el progreso del día, métricas mensuales e historial consultable.
- Proteger el borrado de un track diario, la sobrescritura de una fecha y el archivo de hábitos con confirmación explícita.

Quedan fuera las cuentas, perfiles, sincronización en la nube, colaboración social, notificaciones, gamificación, wearables, analítica predictiva y recomendaciones automatizadas.

## 3. Conceptos y datos

- **Hábito:** actividad recurrente con texto, `orderIndex` y estado activo o archivado. Solo cuenta para fechas en que estaba vigente: desde su creación y hasta su archivo. Un hábito archivado se conserva en el historial, pero deja de contar como activo en fechas posteriores.
- **Track diario:** registro de una fecha que contiene el estado de cumplimiento de los hábitos vigentes y los objetivos puntuales de ese día. Puede haber como máximo un track por fecha.
- **Objetivo puntual:** texto asociado a una fecha y un estado de completado. Solo cuentan los objetivos cuyo texto no está vacío después de aplicar `trim()`.
- **Fecha:** fecha de calendario, sin hora ni desplazamiento horario, almacenada y presentada como `YYYY-MM-DD`. Debe ser una fecha real del calendario gregoriano; por ejemplo, el 29 de febrero solo es válido en un año bisiesto.
- **Mes:** año y mes seleccionados por el usuario. Sus días válidos se obtienen del calendario; no se rellenan ni se presuponen días inexistentes.

Los textos introducidos por el usuario deben rechazarse si `trim().isEmpty` o si superan 100 caracteres. Los objetivos sin texto no se guardan como objetivos válidos ni entran en cálculos; los datos vacíos preexistentes se ignoran en el denominador.

## 4. Reglas de negocio obligatorias

1. Porcentaje diario de hábitos = (hábitos completados en la fecha) / (total de hábitos activos vigentes en esa fecha). Si activos = 0, retornar 0.0.
2. Porcentaje diario de objetivos = (objetivos completados) / (total de objetivos con texto no vacío ese día). Regla crítica: si hay 0 objetivos escritos, retornar `null` (nunca dividir entre cero ni mostrar NaN).
3. Calificación del día (`dailyScore`): si hay objetivos (`objectivesCompletionRate != null`), es `(habitsCompletionRate + objectivesCompletionRate) / 2`; si no hay objetivos (`null`), equivale directamente a `habitsCompletionRate`.
4. Porcentaje mensual por hábito = (días marcados en el mes) / (días válidos del mes: 28, 29 en bisiesto, 30 o 31). Nunca contar días inexistentes como 30 o 31 de febrero.
5. Días completados del mes: días donde `habitsCompletionRate == 1.0`.
6. Mejor y peor hábito del mes: máximo y mínimo porcentaje mensual entre hábitos activos (desempate por `orderIndex` ascendente).
7. Guardrails (acciones delicadas): borrar un track diario o sobrescribir una fecha `YYYY-MM-DD` ya guardada exige confirmación explícita antes de mutar datos.

Las tasas se calculan en la capa de dominio y se exponen como valores numéricos en el rango 0.0–1.0; la presentación puede mostrarlas como porcentajes. Un día sin track equivale a cero hábitos completados y ningún objetivo escrito. Si no hay hábitos activos, su tasa es 0.0 y ese día no cuenta como completado. Si no hay hábitos activos para comparar en el mes, no se muestra mejor ni peor hábito. En un empate para mejor o peor, se elige el `orderIndex` menor.

Para la tasa mensual, un día marcado es un día del mes en que ese hábito quedó registrado como completado. Días sin registro cuentan como no marcados. El denominador siempre es la cantidad real de días del mes, incluso si el hábito fue creado o archivado durante el mes.

## 5. Flujos funcionales

1. El usuario crea un hábito ingresando un texto válido. Puede reordenar hábitos y archivar uno; archivarlo requiere la confirmación protegida por `ActionGuardService`.
2. El usuario abre una fecha normalizada, marca hábitos como completados o no completados y registra objetivos puntuales. La vista diaria presenta las tasas y `dailyScore` calculados para esa fecha.
3. El usuario guarda un track nuevo directamente. Si ya existe un track para esa fecha y la acción lo va a reemplazar, `ActionGuardService` presenta la fecha y el impacto del reemplazo para revisión, y solicita confirmación antes de modificarlo. Si la persona cancela o rechaza, los datos almacenados permanecen iguales.
4. El usuario puede borrar un track diario desde el historial. Antes del borrado, `ActionGuardService` presenta la fecha y el registro que se eliminarán para revisar el impacto, y requiere una confirmación afirmativa. Cancelar no cambia los datos.
5. El usuario consulta un mes para ver el porcentaje por hábito, los días completamente cumplidos y el mejor y peor hábito activo; puede abrir una fecha del historial para revisar su track.

La confirmación debe ser una acción explícita e inequívoca, como pulsar un botón de confirmación identificado con la operación. Cerrar el diálogo, cancelar o no responder nunca autoriza una mutación. Ningún widget ni repositorio debe omitir `ActionGuardService` para estas acciones. El impacto previsto de cada borrado o reemplazo se revisa antes de confirmar y queda registrado en el flujo de trabajo.

## 6. Escenarios BDD de aceptación

### Tasas y calificación diaria

**Escenario: calcular la tasa de hábitos cuando hay hábitos activos**

- **Dado** que en una fecha hay 3 hábitos activos vigentes y 2 están completados
- **Cuando** se calcula `habitsCompletionRate`
- **Entonces** el resultado es `2 / 3` (aproximadamente `0.6667`)

**Escenario: no dividir entre cero cuando no hay hábitos activos**

- **Dado** que en una fecha no hay hábitos activos vigentes
- **Cuando** se calcula `habitsCompletionRate`
- **Entonces** el resultado es `0.0`
- **Y** no se produce una división por cero ni un valor NaN

**Escenario: excluir objetivos sin texto del cálculo**

- **Dado** que un día contiene 2 objetivos con texto no vacío, uno completado, y cualquier cantidad de elementos sin texto
- **Cuando** se calcula `objectivesCompletionRate`
- **Entonces** el resultado es `1 / 2` (`0.5`)
- **Y** los elementos sin texto no alteran numerador ni denominador

**Escenario: devolver null si no hay objetivos escritos**

- **Dado** que una fecha no tiene objetivos con texto no vacío
- **Cuando** se calcula `objectivesCompletionRate`
- **Entonces** el resultado es `null`
- **Y** la aplicación no calcula NaN ni muestra una tasa de objetivos

**Escenario: calificar un día con objetivos**

- **Dado** que `habitsCompletionRate` es `0.8` y `objectivesCompletionRate` es `0.6`
- **Cuando** se calcula `dailyScore`
- **Entonces** el resultado es `(0.8 + 0.6) / 2`, es decir `0.7`

**Escenario: calificar un día sin objetivos**

- **Dado** que `habitsCompletionRate` es `0.75` y `objectivesCompletionRate` es `null`
- **Cuando** se calcula `dailyScore`
- **Entonces** el resultado es `0.75`

### Métricas mensuales

**Escenario: usar el número real de días de un mes**

- **Dado** un hábito con 15 días marcados en enero de 2025, abril de 2025, febrero de 2025 o febrero de 2024
- **Cuando** se calcula su porcentaje mensual para cada mes correspondiente
- **Entonces** los denominadores son respectivamente 31, 30, 28 y 29
- **Y** febrero nunca incluye días inexistentes

**Escenario: contar días mensuales completamente cumplidos**

- **Dado** que el historial del mes contiene días con `habitsCompletionRate` igual a `1.0` y otros con una tasa menor
- **Cuando** se calcula la cantidad de días completados del mes
- **Entonces** solo se cuentan los días cuya tasa es exactamente `1.0`

**Escenario: determinar mejor y peor hábito con desempate estable**

- **Dado** que varios hábitos están activos y dos comparten el porcentaje mensual máximo o mínimo
- **Cuando** se determina el mejor y el peor hábito del mes
- **Entonces** se elige para cada resultado el hábito empatado con menor `orderIndex`
- **Y** ningún hábito archivado se incluye en esos resultados

**Escenario: no mostrar mejor ni peor sin hábitos activos**

- **Dado** que no hay hábitos activos para el mes consultado
- **Cuando** se calculan mejor y peor hábito
- **Entonces** ambos resultados están ausentes

### Guardrails, fechas y validación

**Escenario: cancelar el borrado de un track diario**

- **Dado** que existe un track para `2025-03-08`
- **Cuando** la persona solicita borrarlo y cancela la confirmación de `ActionGuardService`
- **Entonces** el track permanece sin cambios

**Escenario: confirmar el borrado de un track diario**

- **Dado** que existe un track para `2025-03-08` y `ActionGuardService` muestra qué se borrará
- **Cuando** la persona confirma explícitamente el borrado
- **Entonces** se elimina el track de esa fecha

**Escenario: cancelar la sobrescritura de una fecha guardada**

- **Dado** que existe un track guardado para `2025-03-08`
- **Cuando** la persona intenta reemplazarlo y rechaza la confirmación de `ActionGuardService`
- **Entonces** el track original permanece exactamente igual

**Escenario: confirmar la sobrescritura de una fecha guardada**

- **Dado** que existe un track guardado para `2025-03-08`
- **Cuando** la persona confirma explícitamente la operación de reemplazo
- **Entonces** se guarda el track nuevo para esa fecha
- **Y** solo se reemplazan los datos después de obtener la confirmación

**Escenario: archivar un hábito con confirmación**

- **Dado** que un hábito está activo
- **Cuando** la persona solicita archivarlo y confirma explícitamente en `ActionGuardService`
- **Entonces** el hábito deja de estar activo desde la fecha de archivo y su historial anterior se conserva

**Escenario: rechazar fechas inexistentes o no normalizadas**

- **Dado** que se intenta registrar una fecha que no existe en el calendario o no cumple `YYYY-MM-DD`
- **Cuando** se valida la fecha antes de guardarla
- **Entonces** la entrada se rechaza y no se crea ni modifica ningún track

**Escenario: rechazar textos vacíos o mayores de 100 caracteres**

- **Dado** que se ingresa un texto vacío después de `trim()` o de más de 100 caracteres
- **Cuando** se valida el hábito o el objetivo
- **Entonces** se rechaza la entrada con un mensaje de validación y no se guarda

## 7. Criterios generales de aceptación

- Las tasas y reglas de desempate se implementan en lógica de dominio pura; los widgets muestran resultados y no contienen fórmulas ni SQL.
- El acceso y almacenamiento local corresponden a `data/` mediante repositorios SQLite; las entidades y casos de uso del dominio no importan Flutter ni SQLite.
- Las fechas se validan y persisten normalizadas como `YYYY-MM-DD`.
- Todo borrado de track, reemplazo de fecha existente y archivo de hábito pasa por `ActionGuardService`; una cancelación garantiza que no haya mutación parcial.
- El historial conserva la información necesaria para consultar días pasados y los hábitos archivados no se presentan como activos.
- Antes de cerrar la implementación, se ejecutan `flutter analyze` y `flutter test` y se revisan los resultados.
