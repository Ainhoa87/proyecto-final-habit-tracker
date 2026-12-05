"""Servidor MCP de solo lectura con tracks sintéticos de demostración."""

from __future__ import annotations

import calendar
import json
import re
from datetime import date
from pathlib import Path
from typing import Any

from mcp.server import MCPServer
from mcp.types import ToolAnnotations


_DATA_PATH = Path(__file__).with_name("demo_tracks.json")
_DEMO_DATA: dict[str, Any] = json.loads(_DATA_PATH.read_text(encoding="utf-8"))
_HABITS: tuple[dict[str, Any], ...] = tuple(
    sorted(_DEMO_DATA["habits"], key=lambda habit: habit["order_index"])
)
_TRACKS: tuple[dict[str, Any], ...] = tuple(_DEMO_DATA["tracks"])
_TRACKS_BY_DATE: dict[str, dict[str, Any]] = {
    track["date"]: track for track in _TRACKS
}
_PERIOD_PATTERN = re.compile(r"^\d{4}-\d{2}$")
_DATE_PATTERN = re.compile(r"^\d{4}-\d{2}-\d{2}$")

mcp = MCPServer(
    name="Ritmo Demo",
    instructions="Consultas de solo lectura para tracks sintéticos de hábitos.",
)
_READ_ONLY = ToolAnnotations(read_only_hint=True, open_world_hint=False)


def _parse_period(periodo: str) -> tuple[int, int]:
    """Valida estrictamente un periodo y devuelve su año y mes."""
    if not isinstance(periodo, str) or _PERIOD_PATTERN.fullmatch(periodo) is None:
        raise ValueError("El periodo debe tener el formato YYYY-MM.")

    year, month = (int(part) for part in periodo.split("-"))
    if year < 1 or not 1 <= month <= 12:
        raise ValueError("El periodo debe contener un año y mes válidos.")
    return year, month


def _parse_date(fecha: str) -> date:
    """Valida una fecha real con el formato YYYY-MM-DD."""
    if not isinstance(fecha, str) or _DATE_PATTERN.fullmatch(fecha) is None:
        raise ValueError("La fecha debe tener el formato YYYY-MM-DD.")
    try:
        return date.fromisoformat(fecha)
    except ValueError as error:
        raise ValueError("La fecha no existe en el calendario.") from error


def _completion_by_habit(track: dict[str, Any] | None) -> dict[int, bool]:
    """Obtiene el estado de cada hábito; los estados ausentes cuentan como no."""
    if track is None:
        return {}
    return {
        log["habit_id"]: bool(log["is_completed"])
        for log in track["habit_logs"]
    }


def _daily_metrics(track: dict[str, Any] | None) -> dict[str, float | None]:
    """Calcula las tasas y calificación con las reglas del dominio de Ritmo."""
    completion = _completion_by_habit(track)
    habits_rate = (
        sum(completion.get(habit["id"], False) for habit in _HABITS) / len(_HABITS)
        if _HABITS
        else 0.0
    )
    objectives = [
        objective
        for objective in (track or {}).get("objectives", [])
        if objective["text"].strip()
    ]
    objectives_rate = (
        sum(bool(objective["is_completed"]) for objective in objectives)
        / len(objectives)
        if objectives
        else None
    )
    score = (
        (habits_rate + objectives_rate) / 2
        if objectives_rate is not None
        else habits_rate
    )
    return {
        "tasa_habitos": habits_rate,
        "tasa_objetivos": objectives_rate,
        "calificacion": score,
    }


@mcp.tool(annotations=_READ_ONLY)
def listar_meses_disponibles() -> list[str]:
    """Lista, en orden cronológico, los meses que tienen tracks registrados."""
    return sorted({track["date"][:7] for track in _TRACKS})


@mcp.tool(annotations=_READ_ONLY)
def consultar_resumen_mensual(periodo: str) -> dict[str, Any]:
    """Resume las métricas del mes YYYY-MM usando todos sus días calendario.

    La calificación está en el rango 0.0–1.0. Los días sin track cuentan con
    calificación cero; las tasas por hábito usan los días reales del mes.
    """
    year, month = _parse_period(periodo)
    month_tracks = {
        track["date"]: track
        for track in _TRACKS
        if track["date"].startswith(f"{periodo}-")
    }
    if not month_tracks:
        raise ValueError(f"No hay tracks registrados para {periodo}.")

    days_in_month = calendar.monthrange(year, month)[1]
    completed_by_habit = {habit["id"]: 0 for habit in _HABITS}
    score_sum = 0.0
    completed_days = 0

    for day in range(1, days_in_month + 1):
        current_date = f"{periodo}-{day:02d}"
        track = month_tracks.get(current_date)
        metrics = _daily_metrics(track)
        score_sum += metrics["calificacion"] or 0.0

        completion = _completion_by_habit(track)
        for habit in _HABITS:
            if completion.get(habit["id"], False):
                completed_by_habit[habit["id"]] += 1
        if _HABITS and metrics["tasa_habitos"] == 1.0:
            completed_days += 1

    habit_rates = {
        habit["id"]: completed_by_habit[habit["id"]] / days_in_month
        for habit in _HABITS
    }
    best_habit = (
        min(
            _HABITS,
            key=lambda habit: (
                -habit_rates[habit["id"]],
                habit["order_index"],
            ),
        )
        if _HABITS
        else None
    )
    worst_habit = (
        min(
            _HABITS,
            key=lambda habit: (
                habit_rates[habit["id"]],
                habit["order_index"],
            ),
        )
        if _HABITS
        else None
    )

    def habit_summary(habit: dict[str, Any] | None) -> dict[str, Any] | None:
        if habit is None:
            return None
        return {
            "nombre": habit["name"],
            "porcentaje": habit_rates[habit["id"]],
        }

    return {
        "periodo": periodo,
        "calificacion_promedio": score_sum / days_in_month,
        "mejor_habito": habit_summary(best_habit),
        "peor_habito": habit_summary(worst_habit),
        "dias_completados": completed_days,
        "dias_registrados": len(month_tracks),
    }


@mcp.tool(annotations=_READ_ONLY)
def consultar_dia(fecha: str) -> dict[str, Any]:
    """Devuelve el track, sus hábitos y objetivos para una fecha YYYY-MM-DD."""
    parsed_date = _parse_date(fecha)
    normalized_date = parsed_date.isoformat()
    track = _TRACKS_BY_DATE.get(normalized_date)
    if track is None:
        raise ValueError(f"No hay un track registrado para {normalized_date}.")

    completion = _completion_by_habit(track)
    return {
        "fecha": normalized_date,
        "habitos": [
            {
                "nombre": habit["name"],
                "completado": completion.get(habit["id"], False),
            }
            for habit in _HABITS
        ],
        "objetivos": [
            {
                "texto": objective["text"],
                "completado": bool(objective["is_completed"]),
            }
            for objective in track["objectives"]
        ],
        **_daily_metrics(track),
    }


if __name__ == "__main__":
    mcp.run(transport="stdio")
