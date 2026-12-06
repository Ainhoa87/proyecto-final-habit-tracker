"""Pruebas unitarias de las herramientas MCP de solo lectura."""

from __future__ import annotations

import asyncio
import sys
from pathlib import Path

import pytest
from mcp import Client, StdioServerParameters

from mcp_server.server import (
    consultar_dia,
    consultar_resumen_mensual,
    listar_meses_disponibles,
    mcp,
)


def test_lista_solo_meses_con_tracks_en_orden() -> None:
    assert listar_meses_disponibles() == [
        "2025-01",
        "2025-02",
        "2025-03",
        "2026-12",
    ]


def test_resumen_mensual_calcula_metricas_del_mes_completo() -> None:
    resumen = consultar_resumen_mensual("2025-03")

    assert resumen["periodo"] == "2025-03"
    assert resumen["calificacion_promedio"] == pytest.approx(3 / 31)
    assert resumen["mejor_habito"] == {
        "nombre": "Lectura diaria",
        "porcentaje": pytest.approx(4 / 31),
    }
    assert resumen["peor_habito"] == {
        "nombre": "Hidratación",
        "porcentaje": pytest.approx(2 / 31),
    }
    assert resumen["dias_completados"] == 1
    assert resumen["dias_registrados"] == 4


@pytest.mark.parametrize("periodo", ["2025-3", "2025-13", "0000-03", " 2025-03"])
def test_resumen_rechaza_periodos_invalidos(periodo: str) -> None:
    with pytest.raises(ValueError, match="periodo|año|mes"):
        consultar_resumen_mensual(periodo)


def test_resumen_rechaza_mes_sin_tracks() -> None:
    with pytest.raises(ValueError, match="No hay tracks"):
        consultar_resumen_mensual("2024-12")


def test_consultar_periodo_de_demostracion_2026_12() -> None:
    resumen = consultar_resumen_mensual("2026-12")

    assert resumen["periodo"] == "2026-12"
    assert resumen["dias_registrados"] == 2
    assert resumen["dias_completados"] == 0

    detalle = consultar_dia("2026-12-05")
    assert detalle["fecha"] == "2026-12-05"
    assert detalle["objetivos"][0]["texto"] == "Revisar el plan semanal"


def test_consultar_dia_devuelve_habitos_objetivos_y_metricas() -> None:
    detalle = consultar_dia("2025-03-01")

    assert detalle["fecha"] == "2025-03-01"
    assert len(detalle["habitos"]) == 4
    assert detalle["habitos"][0] == {
        "nombre": "Lectura diaria",
        "completado": True,
    }
    assert detalle["tasa_habitos"] == pytest.approx(0.75)
    assert detalle["tasa_objetivos"] == pytest.approx(0.5)
    assert detalle["calificacion"] == pytest.approx(0.625)


@pytest.mark.parametrize("fecha", ["2025-2-03", "2025-02-30", "2025-13-01", ""])
def test_consultar_dia_rechaza_fechas_invalidas(fecha: str) -> None:
    with pytest.raises(ValueError, match="fecha|calendario"):
        consultar_dia(fecha)


def test_consultar_dia_rechaza_fecha_sin_track() -> None:
    with pytest.raises(ValueError, match="No hay un track"):
        consultar_dia("2025-03-04")


def test_servidor_publica_exactamente_tres_herramientas_de_solo_lectura() -> None:
    tools = asyncio.run(mcp.list_tools())

    assert {tool.name for tool in tools} == {
        "listar_meses_disponibles",
        "consultar_resumen_mensual",
        "consultar_dia",
    }
    assert all(tool.annotations.read_only_hint is True for tool in tools)
    assert all(tool.annotations.open_world_hint is False for tool in tools)


def test_resultados_son_copias_y_no_modifican_datos_de_demostracion() -> None:
    resultado = consultar_dia("2025-03-02")
    resultado["habitos"].clear()
    resultado["objetivos"].clear()

    nuevo_resultado = consultar_dia("2025-03-02")
    assert len(nuevo_resultado["habitos"]) == 4
    assert len(nuevo_resultado["objetivos"]) == 1


def test_transporte_stdio_expone_y_ejecuta_herramientas() -> None:
    async def consultar_servidor() -> None:
        server_path = Path(__file__).with_name("server.py")
        parameters = StdioServerParameters(
            command=sys.executable,
            args=[str(server_path)],
        )
        async with Client(parameters) as client:
            tools = await client.list_tools()
            assert {tool.name for tool in tools.tools} == {
                "listar_meses_disponibles",
                "consultar_resumen_mensual",
                "consultar_dia",
            }

            result = await client.call_tool(
                "consultar_dia",
                {"fecha": "2025-03-01"},
            )
            assert result.structured_content["fecha"] == "2025-03-01"

    asyncio.run(consultar_servidor())
