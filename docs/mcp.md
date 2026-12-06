# Servidor MCP de Ritmo

## Arquitectura

El agente actúa como cliente MCP y lanza `mcp_server/server.py` como un proceso
local. El cliente envía solicitudes JSON-RPC por la entrada estándar (`stdin`)
y recibe respuestas por la salida estándar (`stdout`). El SDK oficial administra
el protocolo; el servidor publica tres herramientas de consulta.

`MCPServer` registra las herramientas con sus tipos, docstrings en español y
anotaciones `read_only_hint`. El servidor solo carga `demo_tracks.json`, ubicado
junto a `server.py`, y no consulta SQLite, la red ni otras rutas. No expone
herramientas para crear, actualizar o borrar datos. `stdout` queda reservado al
protocolo MCP: el código del servidor no usa `print()`.

El formato de las fechas se valida estrictamente (`YYYY-MM` y `YYYY-MM-DD`) y
también se comprueba que correspondan a periodos y fechas reales. Los errores de
formato y las consultas sin resultados producen `ValueError`.

## Herramientas

- `listar_meses_disponibles()` devuelve los meses con tracks, ordenados de forma
  ascendente.
- `consultar_resumen_mensual(periodo)` devuelve `calificacion_promedio`,
  `mejor_habito`, `peor_habito`, `dias_completados` y `dias_registrados`.
- `consultar_dia(fecha)` devuelve hábitos, objetivos y métricas diarias.

El conjunto sintético incluye datos de `2026-12`, además de los periodos de 2025.
Por ejemplo, `consultar_resumen_mensual("2026-12")` devuelve el resumen y
`consultar_dia("2026-12-05")` devuelve un track de demostración. Una fecha válida
sin track continúa produciendo `ValueError`.

Las calificaciones y tasas son números entre `0.0` y `1.0`. El resumen mensual
promedia los días reales del calendario; un día sin track cuenta como cero. Los
porcentajes por hábito usan como denominador la cantidad real de días del mes.
Los empates se resuelven por `order_index`, igual que en el dominio de la app.
El archivo JSON contiene únicamente hábitos y objetivos ficticios.

## Instalación

Se requiere Python 3.11 o posterior. Desde la raíz del repositorio, crea un
entorno virtual e instala las dependencias del servidor y sus pruebas:

```shell
python -m venv .venv
```

En Windows:

```shell
.\.venv\Scripts\python.exe -m pip install -r mcp_server/requirements.txt
```

En macOS o Linux:

```shell
.venv/bin/python -m pip install -r mcp_server/requirements.txt
```

El extra `cli` instala `mcp dev`, que abre MCP Inspector para probar las
herramientas interactivamente. Ese inspector requiere Node.js y `npx`.

## Pruebas y ejecución local

Desde la raíz del repositorio:

```shell
.\.venv\Scripts\python.exe -m pytest mcp_server/test_server.py
```

En macOS o Linux, sustituye `.venv\Scripts\python.exe` por
`.venv/bin/python`.

Mantén los comandos separados: `-q` es una opción de `pytest`, no de `mcp dev`.
En Windows, ejecuta las pruebas como módulo de Python (`python -m pytest`); así
no dependes de lanzar `pytest.exe`, que algunas políticas de Control de
aplicaciones bloquean. `mcp dev` se ejecuta únicamente con el archivo del
servidor y abre el Inspector; no le agregues opciones de pytest. Si Windows
bloquea `mcp.exe`, usa la configuración alternativa descrita abajo.

El Inspector permite llamar a las herramientas y comprobar sus parámetros y
respuestas. Para ejecutar el servidor directamente, usa el Python del entorno:

```shell
.\.venv\Scripts\python.exe mcp_server\server.py
```

El proceso queda esperando solicitudes MCP por stdio; no imprime un banner ni
una URL.

### MCP Inspector en Windows con Control de aplicaciones

Si Windows muestra `Application Control` / `OS error 4551` al iniciar
`mcp.exe`, `mcp dev` no puede arrancar el servidor en ese equipo: ese comando
lanza `mcp run` por medio del ejecutable bloqueado. Usa `mcp-inspector.json`
desde la raíz del repositorio. Esta configuración ejecuta `server.py` con
Python a través de `uv`, sin iniciar `mcp.exe`:

```powershell
npx @modelcontextprotocol/inspector --config .\mcp-inspector.json
```

Detén la sesión anterior del Inspector y abre una nueva con ese comando. La
sesión cargará el servidor `ritmo-demo` como STDIO. Al usar `--config`, la lista
aparece como solo lectura en la interfaz; los cambios de conexión se hacen en
`mcp-inspector.json`. Si Control de aplicaciones también bloquea `uv` o
Python, la política del equipo debe permitir esos ejecutables; esta
configuración evita el ejecutable `mcp.exe` indicado en el error.

El formato `mcpServers`, `type`, `command`, `args` y `cwd` sigue la
[configuración oficial de MCP Inspector](https://github.com/modelcontextprotocol/inspector/blob/main/docs/mcp-server-configuration.md).

## Conectar un agente

En la configuración MCP del agente, agrega un servidor de transporte `stdio`.
Este ejemplo es una plantilla: reemplaza el marcador por la ruta local del
repositorio en tu equipo y no guardes una ruta personal en el repositorio:

```json
{
  "mcpServers": {
    "ritmo-demo": {
      "command": "<python-del-entorno-virtual>",
      "args": ["<ruta-local-del-repo>/mcp_server/server.py"]
    }
  }
}
```

El agente inicia ese proceso y descubre las tres herramientas disponibles. Para
VS Code u otro host que tenga su propio formato de configuración, conserva el
comando y los argumentos y adapta únicamente la estructura externa.

Referencias: [SDK oficial MCP para Python](https://py.sdk.modelcontextprotocol.io/),
[ejecución y transporte stdio](https://py.sdk.modelcontextprotocol.io/run/) y
[herramientas y anotaciones](https://py.sdk.modelcontextprotocol.io/servers/tools/).
