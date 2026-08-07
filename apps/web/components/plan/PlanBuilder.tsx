"use client";

import { useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";

import { ExercisePicker } from "@/components/log/ExercisePicker";
import { Button, Card, EmptyState, Input } from "@/components/ui";
import { ClientApiError, NetworkError, planSession } from "@/lib/client";
import type { Exercise, UnitPref } from "@/lib/types";
import { PlanLineRow } from "./PlanLineRow";
import type { DraftBlock, DraftLine } from "./types";
import { countLines, draftIsValid, emptyLine, newBlock, toPlannedSets } from "./types";
import styles from "./PlanBuilder.module.css";

const DEFAULT_SETS = 3;

/**
 * Local datetime string for `<input type="datetime-local">`, which wants `YYYY-MM-DDTHH:mm` in the
 * *user's* zone. Built from the local getters rather than `toISOString()`, which would shift the
 * default into UTC and offer a lifter in UTC-8 a plan dated tomorrow.
 */
function toLocalInput(date: Date): string {
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

function defaultWhen(): string {
  const tomorrow = new Date();
  tomorrow.setDate(tomorrow.getDate() + 1);
  tomorrow.setHours(9, 0, 0, 0);
  return toLocalInput(tomorrow);
}

/**
 * Author a workout before it happens (Phase 11N planning, docs/14).
 *
 * The draft is local and saved in **one** `plan_session` call, because the service validates every
 * line before writing any — so a rejected line aborts the request instead of leaving half a workout
 * in the session for the next read to autoflush. Editing an existing plan is the opposite shape
 * (per-line PATCH/DELETE) and lives in the edit route.
 */
export function PlanBuilder({ unitPref }: { unitPref: UnitPref }) {
  const router = useRouter();
  const [when, setWhen] = useState(defaultWhen);
  const [title, setTitle] = useState("");
  const [blocks, setBlocks] = useState<DraftBlock[]>([]);
  const [pickerOpen, setPickerOpen] = useState(false);
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Minted on first save, not during render: `crypto.randomUUID()` is impure and React 19's purity
  // rule rejects it in a render path (the same reason `SessionLogger` mints set ids inside its
  // handler). Held in a ref so a retry — or an impatient second click — sends the *same* key and
  // the service returns the session it already wrote instead of writing the workout twice.
  const clientKey = useRef<string | null>(null);

  const addedIds = useMemo(() => new Set(blocks.map((block) => block.exercise.id)), [blocks]);
  const total = countLines(blocks);
  const canSave = draftIsValid(blocks) && when !== "" && !saving;

  const addExercise = (exercise: Exercise) => {
    setBlocks((prev) => [...prev, newBlock(exercise, DEFAULT_SETS)]);
    setPickerOpen(false);
  };

  const mutateBlock = (blockId: string, fn: (block: DraftBlock) => DraftBlock) => {
    setBlocks((prev) => prev.map((b) => (b.clientId === blockId ? fn(b) : b)));
  };

  const changeLine = (blockId: string, lineId: string, changes: Partial<DraftLine>) => {
    mutateBlock(blockId, (block) => ({
      ...block,
      lines: block.lines.map((l) => (l.clientId === lineId ? { ...l, ...changes } : l)),
    }));
  };

  const removeLine = (blockId: string, lineId: string) => {
    setBlocks((prev) =>
      prev
        .map((b) =>
          b.clientId === blockId
            ? { ...b, lines: b.lines.filter((l) => l.clientId !== lineId) }
            : b,
        )
        // A movement with no sets prescribes nothing, so it leaves with its last line.
        .filter((b) => b.lines.length > 0),
    );
  };

  const addLine = (blockId: string) => {
    mutateBlock(blockId, (block) => ({ ...block, lines: [...block.lines, emptyLine()] }));
  };

  /** Reorder whole movements. `order_index` is session-wide, so moving a block moves its lines. */
  const move = (index: number, delta: number) => {
    setBlocks((prev) => {
      const target = index + delta;
      if (target < 0 || target >= prev.length) return prev;
      const next = [...prev];
      [next[index], next[target]] = [next[target], next[index]];
      return next;
    });
  };

  const save = async () => {
    setSaving(true);
    setError(null);
    clientKey.current ??= crypto.randomUUID();
    try {
      const plan = await planSession({
        // `datetime-local` has no zone; the Date constructor reads it as local time, which is what
        // the lifter meant, and `toISOString` hands the API the correct instant.
        performed_at: new Date(when).toISOString(),
        title: title.trim() || null,
        planned_sets: toPlannedSets(blocks),
        client_key: clientKey.current,
      });
      router.push(`/log/plan/${plan.session_id}`);
    } catch (cause) {
      if (cause instanceof NetworkError) {
        setError("Could not reach the server. Your plan is still here — try again.");
      } else if (cause instanceof ClientApiError) {
        setError(`The plan was refused (${cause.status}). ${cause.message}`);
      } else {
        setError("Something went wrong saving the plan.");
      }
      setSaving(false);
    }
  };

  return (
    <div className={styles.builder}>
      <Card padded className={styles.meta}>
        <label className={styles.field}>
          <span className={styles.fieldLabel}>When</span>
          <Input
            type="datetime-local"
            value={when}
            onChange={(e) => setWhen(e.target.value)}
            required
          />
        </label>
        <label className={styles.field}>
          <span className={styles.fieldLabel}>Name (optional)</span>
          <Input
            type="text"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            placeholder="Lower A"
          />
        </label>
      </Card>

      {blocks.length === 0 ? (
        <EmptyState
          title="Nothing prescribed yet"
          description="Add a movement, then say how many sets and what to aim for. Every target is optional: “work up to something heavy” is a real instruction."
          action={
            <Button variant="primary" onClick={() => setPickerOpen(true)}>
              Add a movement
            </Button>
          }
        />
      ) : (
        <>
          <ul className={styles.blocks}>
            {blocks.map((block, index) => {
              const { holdMode } = block;
              return (
                <li key={block.clientId}>
                  <Card padded className={styles.block}>
                    <div className={styles.blockHead}>
                      <h2 className={styles.blockTitle}>{block.exercise.name}</h2>
                      <div className={styles.blockControls}>
                        {/* Same Reps/Hold question the entry pad asks, asked the same way. */}
                        <div className={styles.modes} role="group" aria-label="Prescribe by">
                          <button
                            type="button"
                            className={styles.mode}
                            aria-pressed={!holdMode}
                            onClick={() =>
                              mutateBlock(block.clientId, (b) => ({ ...b, holdMode: false }))
                            }
                          >
                            Reps
                          </button>
                          <button
                            type="button"
                            className={styles.mode}
                            aria-pressed={holdMode}
                            onClick={() =>
                              mutateBlock(block.clientId, (b) => ({ ...b, holdMode: true }))
                            }
                          >
                            Hold
                          </button>
                        </div>
                        <button
                          type="button"
                          className={styles.moveBtn}
                          onClick={() => move(index, -1)}
                          disabled={index === 0}
                          aria-label={`Move ${block.exercise.name} earlier`}
                        >
                          ↑
                        </button>
                        <button
                          type="button"
                          className={styles.moveBtn}
                          onClick={() => move(index, 1)}
                          disabled={index === blocks.length - 1}
                          aria-label={`Move ${block.exercise.name} later`}
                        >
                          ↓
                        </button>
                      </div>
                    </div>
                    <ul className={styles.lines}>
                      {block.lines.map((line, lineIndex) => (
                        <PlanLineRow
                          key={line.clientId}
                          line={line}
                          setNumber={lineIndex + 1}
                          unitPref={unitPref}
                          holdMode={holdMode}
                          onChange={(changes) => changeLine(block.clientId, line.clientId, changes)}
                          onRemove={() => removeLine(block.clientId, line.clientId)}
                        />
                      ))}
                    </ul>
                    <Button variant="ghost" size="sm" onClick={() => addLine(block.clientId)}>
                      + Add set
                    </Button>
                  </Card>
                </li>
              );
            })}
          </ul>

          <Button variant="outline" onClick={() => setPickerOpen(true)}>
            + Add a movement
          </Button>
        </>
      )}

      {error && (
        <p className={styles.error} role="alert">
          {error}
        </p>
      )}

      <div className={styles.actions}>
        <span className={styles.count}>
          {total} {total === 1 ? "set" : "sets"} prescribed
        </span>
        <Button variant="primary" onClick={save} disabled={!canSave} loading={saving}>
          Save plan
        </Button>
      </div>

      <ExercisePicker
        open={pickerOpen}
        onClose={() => setPickerOpen(false)}
        onAdd={addExercise}
        addedIds={addedIds}
      />
    </div>
  );
}
