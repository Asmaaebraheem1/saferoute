"""Deterministic hex-ish grid used for hotspot cells.

Resolution is a plain lat/lng lattice (~0.43 km2 per cell around London), which
keeps the key stable across releases and needs no third-party geo library.
"""

from __future__ import annotations

CELL_DEGREES = 0.0075


def _bin(value: float) -> float:
    return round(round(value / CELL_DEGREES) * CELL_DEGREES, 4)


def cell_id_for(lat: float, lng: float) -> str:
    return f"{_bin(lat):.4f}:{_bin(lng):.4f}"


def cell_center(cell_id: str) -> tuple[float, float]:
    lat_raw, lng_raw = cell_id.split(":")
    return float(lat_raw), float(lng_raw)


def cell_bounds(cell_id: str) -> tuple[float, float, float, float]:
    lat, lng = cell_center(cell_id)
    half = CELL_DEGREES / 2
    return (lat - half, lng - half, lat + half, lng + half)


def cell_ring(cell_id: str) -> list[list[float]]:
    """Closed ring as [lng, lat] pairs (GeoJSON order)."""
    lat0, lng0, lat1, lng1 = cell_bounds(cell_id)
    return [
        [lng0, lat0],
        [lng1, lat0],
        [lng1, lat1],
        [lng0, lat1],
        [lng0, lat0],
    ]
