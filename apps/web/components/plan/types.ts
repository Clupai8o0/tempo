/**
 * Client-side view model for the plan builder (Phase 14).
 *
 * Deliberately not `PlannedSetCreate[]`. The wire format is a flat list, but a plan is authored as
 * movements holding sets — "back squat, 5 sets" is one decision, not five — so the draft groups by
 * exercise and flattens on save. Each node carries a client id because React keys have to survive
 * reordering, and nothing here has a server id yet.
 */
import type { Exercise, PlannedSetCreate } from "@/lib/types";

/** One prescribed set while it is still a draft. */
export interface DraftLine {
  clientId: string;
  targetRepsMin: number | null;
  targetRepsMax: number | null;
  targetWeightKg: number | null;
  targetRpe: number | null;
  targetHoldSeconds: number | null;
  notes: string | null;
}

/**
 * One movement in the draft, with its lines in prescribed order.
 *
 * `holdMode` is a per-movement choice rather than something inferred from the exercise, because
 * `ExerciseOut` carries no measurement field — the logger's `SetEntryPad` asks the same question
 * with the same Reps/Hold toggle, and answering it differently here would be a second rule for
 * users to learn.
 */
export interface DraftBlock {
  clientId: string;
  exercise: Exercise;
  holdMode: boolean;
  lines: DraftLine[];
}

let counter = 0;

/**
 * Monotonic client id. Not `crypto.randomUUID()`: this runs during render in a client component
 * and a stable, cheap counter is enough for a React key that never leaves the browser.
 */
export function nextClientId(prefix: string): string {
  counter += 1;
  return `${prefix}-${counter}`;
}

/** A line with no targets at all — a real instruction ("do a set of this"), not an empty form. */
export function emptyLine(): DraftLine {
  return {
    clientId: nextClientId("line"),
    targetRepsMin: null,
    targetRepsMax: null,
    targetWeightKg: null,
    targetRpe: null,
    targetHoldSeconds: null,
    notes: null,
  };
}

export function newBlock(exercise: Exercise, setCount: number): DraftBlock {
  return {
    clientId: nextClientId("block"),
    exercise,
    holdMode: false,
    lines: Array.from({ length: setCount }, () => emptyLine()),
  };
}

/**
 * The one rule the service refuses outright, checked here so the user learns it while editing
 * rather than from a 422 after pressing Save. Everything else — no targets at all, weight without
 * reps, a hold with no load — is legitimate.
 */
export function lineIsContradictory(line: DraftLine): boolean {
  return (
    line.targetRepsMin != null &&
    line.targetRepsMax != null &&
    line.targetRepsMax < line.targetRepsMin
  );
}

export function draftIsValid(blocks: DraftBlock[]): boolean {
  return blocks.length > 0 && blocks.every((block) => !block.lines.some(lineIsContradictory));
}

/**
 * Flatten blocks into the wire format.
 *
 * `order_index` is the session-wide position and `set_number` is the index within that movement.
 * They answer different questions, which is why the API carries both: `set_number` cannot order a
 * superset, because A1, B1, A2, B2 are all "set 1" or "set 2" of their own exercise.
 */
export function toPlannedSets(blocks: DraftBlock[]): PlannedSetCreate[] {
  const out: PlannedSetCreate[] = [];
  let order = 0;
  for (const block of blocks) {
    block.lines.forEach((line, index) => {
      out.push({
        exercise_id: block.exercise.id,
        set_number: index + 1,
        order_index: order,
        target_reps_min: line.targetRepsMin,
        target_reps_max: line.targetRepsMax,
        target_weight_kg: line.targetWeightKg,
        target_rpe: line.targetRpe,
        target_hold_seconds: line.targetHoldSeconds,
        notes: line.notes,
      });
      order += 1;
    });
  }
  return out;
}

/** Total prescribed sets, for the header count. */
export function countLines(blocks: DraftBlock[]): number {
  return blocks.reduce((total, block) => total + block.lines.length, 0);
}
