# Ritmo — Habit Tracker

Ritmo es una aplicación Flutter para registrar hábitos y objetivos diarios,
consultar el progreso en una matriz mensual y revisar métricas de cumplimiento.
Los datos de la aplicación se guardan localmente en SQLite. No hay cuentas ni
sincronización con un servicio remoto.

Incluye tres vistas —Hoy, Calendario y Analítica—, siete hábitos iniciales,
administración de hábitos (crear, editar, reordenar y archivar), calificación
diaria y resúmenes por hábito. Borrar un track, sobrescribir una
fecha guardada y archivar un hábito requieren confirmación a través de
`ActionGuardService`. El servidor MCP incluido es independiente de la base de
datos de la aplicación: ofrece tres consultas de solo lectura sobre datos
sintéticos JSON.

## Capturas de pantalla

El repositorio no contiene todavía una carpeta `evidencias/` ni capturas reales
de la interfaz. No se enlazan imágenes ficticias. Cuando se capturen desde la
aplicación, se pueden guardar aquí con estos nombres para incorporarlas a esta
galería:

- `evidencias/hoy.png`
- `evidencias/calendario.png`
- `evidencias/analitica.png`

## Arquitectura

La aplicación mantiene separadas las reglas, la persistencia y la interfaz:

| Capa | Responsabilidad | Ubicación |
| --- | --- | --- |
| Dominio | Entidades inmutables, validación de fechas, métricas y contratos de repositorio. No importa Flutter ni SQLite. | [`lib/domain/`](lib/domain/) |
| Datos | Esquema SQLite, inicialización, transacciones y repositorios. | [`lib/data/`](lib/data/) |
| Presentación | `TrackerViewModel`, vistas, tema y diálogos de confirmación. No contiene SQL ni fórmulas de negocio. | [`lib/presentation/`](lib/presentation/) |
| Composición | Construye las dependencias de SQLite, repositorios, guard y ViewModel. | [`lib/main.dart`](lib/main.dart) |
| Servidor MCP | Herramientas de solo lectura que cargan el archivo de ejemplo local. No acceden a la base SQLite de la app. | [`mcp_server/`](mcp_server/) |

Más detalles: [arquitectura](docs/arquitectura.md), [contratos de datos](docs/api.md),
[seguridad](docs/seguridad.md) e [investigación](docs/investigacion.md).

## Requisitos

- Flutter estable con Dart que satisfaga el SDK `^3.13.1` declarado en
  [`pubspec.yaml`](pubspec.yaml).
- Un destino de Flutter configurado (por ejemplo Chrome, Windows, Android o
  iOS; la instalación de emuladores y toolchains depende del sistema operativo).
- Para el servidor MCP: Python 3.11 o posterior.
- Para probar MCP Inspector: Node.js con `npx`. La configuración alternativa
  para Windows también usa `uv`.
- El repositorio incluye `.env.example`; la aplicación no necesita variables de
  entorno. Los archivos `.env` locales están ignorados por Git.

## Instalar y ejecutar la aplicación

Desde la raíz del repositorio:

```shell
git clone https://github.com/Ainhoa87/proyecto-final-habit-tracker.git
cd proyecto-final-habit-tracker
flutter pub get
flutter devices
flutter run
```

`flutter devices` muestra los destinos disponibles. Si hay varios, selecciona
uno con `flutter run -d DEVICE_ID`, sustituyendo `DEVICE_ID` por el identificador
mostrado. Para Chrome, si está instalado y habilitado en Flutter, también puedes
usar `flutter run -d chrome`.

## Análisis y pruebas Flutter

```shell
flutter analyze
flutter test
```

La CI ejecuta también las pruebas `pytest` del servidor MCP, verifica cobertura
Flutter y compila el APK de depuración:

```shell
flutter test --coverage
flutter build apk --debug
```

Para adjuntar los binarios a una versión ya publicada, abre **Actions →
Publicar APK en una release → Run workflow** en GitHub, ejecútalo desde `main` e
indica la etiqueta (`v1.0` por defecto). El workflow compila el APK y la versión
web, y adjunta `app-release.apk` y `ritmo-web-release.zip` a esa release,
reemplazando adjuntos previos con esos nombres.

## Servidor MCP

El servidor usa Python 3.11+, el SDK oficial `mcp` y `pytest`. Desde la raíz,
crea un entorno e instala las dependencias.

Windows PowerShell:

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r mcp_server/requirements.txt
```

macOS / Linux:

```shell
python3 -m venv .venv
.venv/bin/python -m pip install -r mcp_server/requirements.txt
```

Corre las pruebas del servidor:

```powershell
.\.venv\Scripts\python.exe -m pytest mcp_server/test_server.py
```

En macOS / Linux, usa `.venv/bin/python` en el mismo comando. Para iniciar el
servidor directamente con transporte stdio:

```powershell
.\.venv\Scripts\python.exe mcp_server\server.py
```

En macOS / Linux:

```shell
.venv/bin/python mcp_server/server.py
```

Este proceso espera a un cliente MCP por `stdin`/`stdout`; no sirve una web ni
imprime una URL. Para abrir MCP Inspector (requiere Node.js / `npx`):

```powershell
.\.venv\Scripts\mcp.exe dev mcp_server\server.py
```

En macOS / Linux, el ejecutable es `.venv/bin/mcp`. Si Windows bloquea `mcp.exe`
con Application Control / OS error 4551, instala `uv` y ejecuta desde la raíz:

```powershell
npx @modelcontextprotocol/inspector --config .\mcp-inspector.json
```

La configuración alternativa lanza el servidor con `uv` y Python. Consulta
[docs/mcp.md](docs/mcp.md) para los pasos de conexión y solución de problemas.
Las herramientas disponibles son `listar_meses_disponibles`,
`consultar_resumen_mensual` y `consultar_dia`; no exponen escritura o borrado.

## Integrantes y créditos

Estos nombres de autor y cuentas aparecen en el historial Git y en las revisiones
del repositorio:

- **Damaris** — commits de dominio, persistencia/interfaz, servidor MCP y
  documentación.
- **Ainhoa87** — cambios de CI y revisión humana del PR de cierre.
- **ms8192571-droid** — integración de PRs en `main`.

Ritmo utiliza Flutter/Dart, SQLite mediante `sqflite` y el SDK oficial de MCP
para Python. El conjunto de paquetes y sus versiones se encuentra en
[`pubspec.yaml`](pubspec.yaml) y [`mcp_server/requirements.txt`](mcp_server/requirements.txt).

## Licencia

El proyecto se distribuye bajo [MIT](LICENSE). Conserva el aviso de copyright y
el texto de la licencia en las copias o porciones sustanciales del software.
