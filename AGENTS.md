# AGENTS.md

Estas reglas son obligatorias para todo cambio en este repositorio.

## Arquitectura

- Mantener tres capas dentro de `lib/`:
  - `domain/`: entidades inmutables y casos de uso puros. El dominio contiene las reglas y fórmulas del negocio. Está prohibido importar Flutter o SQLite desde esta capa.
  - `data/`: persistencia SQLite y repositorios que implementan el acceso a datos.
  - `presentation/`: ViewModels/Controllers y Widgets. La UI no debe contener fórmulas de negocio ni SQL.
- Mantener separadas las responsabilidades de dominio, persistencia, lógica y presentación.

## Datos y validación

- Normalizar todas las fechas —al crear, comparar, guardar o mostrar datos persistidos— al formato `YYYY-MM-DD`.
- Validar todo texto ingresado por el usuario: rechazarlo si `trim().isEmpty` o si supera los 100 caracteres.
- No incluir secretos, rutas absolutas ni datos personales reales en código, documentación, pruebas o datos de ejemplo.
- Mantener `.env` fuera del repositorio y usar `.env.example` únicamente con marcadores sin secretos.

## Acciones delicadas

- Toda acción destructiva —borrar un track, sobrescribir un día existente o archivar un hábito— debe pasar por `ActionGuardService`.
- `ActionGuardService` debe obtener confirmación explícita del usuario antes de permitir la operación. Si no hay confirmación, la operación no se ejecuta.
- Antes de eliminar o sobrescribir registros diarios (`YYYY-MM-DD`) o datos históricos, revisar y registrar el impacto.

## Flujo de trabajo y verificación

- Trabajar en ramas pequeñas y mediante Pull Request; no subir cambios directos a `main` una vez protegida.
- Registrar en el Pull Request las decisiones, dudas o correcciones relevantes del flujo de trabajo.
- Antes de cerrar cualquier tarea, ejecutar `flutter analyze` y `flutter test`; resolver los problemas encontrados y reportar cualquier impedimento.
- Verificar los cambios y obtener revisión humana antes de integrarlos.
