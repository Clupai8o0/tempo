"""Device wire format from docs/24. Times are UTC milliseconds."""

from __future__ import annotations

import uuid
from datetime import date
from typing import Annotated, Literal, Self

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, model_validator

# A chat has no length limits, and a phone sends back what a chat wrote. So these only stop nonsense:
# one row over a limit refuses its whole batch. TempoCore's SyncLimits holds the same numbers.
Name = Annotated[str, StringConstraints(min_length=1, max_length=5_000, pattern=r"^[^\x00]*$")]
Note = Annotated[str, StringConstraints(max_length=100_000, pattern=r"^[^\x00]*$")]
Word = Annotated[str, StringConstraints(max_length=5_000, pattern=r"^[^\x00]*$")]
Count = Annotated[int, Field(ge=0, le=2147483647, strict=True)]
Revision = Annotated[int, Field(ge=0, le=9223372036854775807, strict=True)]
Millis = Annotated[int, Field(ge=-2208988800000, le=4102444800000, strict=True)]  # 1900 to 2100
Weight = Annotated[float, Field(ge=0, le=1e9, allow_inf_nan=False)]
Muscle = Literal["Arms", "Back", "Chest", "Core", "Glutes", "Legs", "Shoulders"]
Equipment = Literal[
    "Bands", "Barbell", "Bodyweight", "Cable", "Dumbbell", "Kettlebell", "Machine", "Other"
]


class Wire(BaseModel):
    model_config = ConfigDict(extra="forbid")


class MoveFields(Wire):
    id: uuid.UUID
    deleted: bool = False
    name: Name
    muscle: Muscle
    equipment: Equipment
    base_kg: Weight = 0
    reps: Count = 10
    hold: bool = False
    assisted: bool = False
    seated: bool = False
    cues: list[Note] = Field(default_factory=list, max_length=1_000)


class MoveIn(MoveFields):
    base_rev: Revision | None = None


class MoveOut(Wire):
    # Older chat data predates device input limits and must remain readable.
    id: uuid.UUID
    rev: int
    deleted: bool
    name: str
    muscle: str
    equipment: str
    base_kg: float
    reps: int
    hold: bool
    assisted: bool
    seated: bool
    cues: list[str]


class SessionFields(Wire):
    id: uuid.UUID
    deleted: bool = False
    started_at: Millis
    ended_at: Millis
    time_zone: Word | None = None
    local_day: date | None = None
    local_hour: Annotated[int, Field(ge=0, le=23, strict=True)] | None = None
    title: Word | None = None
    quiet: bool = False
    feel: Word | None = None
    source: Literal["live", "backfill", "import"]
    legacy_sets: Count | None = None
    legacy_volume_kg: Weight | None = None
    notes: Note | None = None

    @model_validator(mode="after")
    def ordered_times(self) -> Self:
        if self.ended_at < self.started_at:
            raise ValueError("ended_at must not precede started_at")
        return self


class SessionIn(SessionFields):
    base_rev: Revision | None = None


class SyncSessionOut(Wire):
    id: uuid.UUID
    rev: int
    deleted: bool
    started_at: int
    ended_at: int
    time_zone: str | None
    local_day: date | None
    local_hour: int | None
    title: str | None
    quiet: bool
    feel: str | None
    source: Literal["live", "backfill", "import"]
    legacy_sets: int | None
    legacy_volume_kg: float | None
    notes: str | None


class SetFields(Wire):
    id: uuid.UUID
    deleted: bool = False
    exercise: Word
    block: Count
    seq: Count
    done_at: Millis
    local_day: date | None = None
    weight_kg: Weight
    reps: Count | None = None
    hold_seconds: Count | None = None
    rpe: Annotated[float, Field(ge=1, le=10, allow_inf_nan=False)] | None = None
    entered_weight: Weight | None = None
    entered_unit: Literal["kg", "lb"] | None = None
    notes: Note | None = None


class SetIn(SetFields):
    base_rev: Revision | None = None
    set_number: Annotated[int, Field(ge=1, le=2147483647, strict=True)]


class SyncSetOut(Wire):
    id: uuid.UUID
    rev: int
    deleted: bool
    exercise: str
    block: int
    seq: int
    done_at: int
    local_day: date | None
    weight_kg: float
    reps: int | None
    hold_seconds: int | None
    rpe: float | None
    entered_weight: float | None
    entered_unit: Literal["kg", "lb"] | None
    notes: str | None


class WorkoutIn(Wire):
    id: uuid.UUID
    session: SessionIn | None = None
    sets: list[SetIn] = Field(default_factory=list, max_length=2000)

    @model_validator(mode="after")
    def matching_session(self) -> Self:
        if self.session is not None and self.session.id != self.id:
            raise ValueError("workout and session ids must match")
        return self


class WorkoutOut(Wire):
    id: uuid.UUID
    session: SyncSessionOut
    sets: list[SyncSetOut]


class PushIn(Wire):
    moves: list[MoveIn] = Field(default_factory=list, max_length=200)
    workouts: list[WorkoutIn] = Field(default_factory=list, max_length=100)

    @model_validator(mode="after")
    def bounded_unique_rows(self) -> Self:
        if sum(len(w.sets) for w in self.workouts) > 2000:
            raise ValueError("at most 2000 sets")
        groups = (
            [m.id for m in self.moves],
            [w.id for w in self.workouts],
            [s.id for w in self.workouts for s in w.sets],
        )
        if any(len(ids) != len(set(ids)) for ids in groups):
            raise ValueError("duplicate row ids")
        return self


class PushResult(Wire):
    kind: Literal["move", "session", "set"]
    id: uuid.UUID
    status: Literal["ok", "conflict", "rejected"]
    rev: int | None = None
    reason: Literal["id_taken", "unknown_exercise", "no_session"] | None = None


class PushOut(Wire):
    results: list[PushResult]


class PullOut(Wire):
    moves: list[MoveOut]
    workouts: list[WorkoutOut]
    next: int
    more: bool
