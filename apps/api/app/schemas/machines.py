"""Machine photo I/O. Photo sizes and pairings are checked without echoing the input."""

from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict

MachineKind = Literal["stack", "dumbbells", "unmarked", "plates", "none"]
MachineUnit = Literal["kg", "lb"]


class ReadMachineRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    image_base64: str | None = None
    media_type: str | None = None
    prefer_unit: MachineUnit = "kg"


class MachineReadingOut(BaseModel):
    kind: MachineKind
    unit: MachineUnit | None
    weights: list[float]
    add_on: float | None
    sure: bool
