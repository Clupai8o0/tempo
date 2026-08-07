"use client";

import { NumberField } from "@/components/log/NumberField";
import type { DraftLine } from "./types";
import { lineIsContradictory } from "./types";
import styles from "./TargetFields.module.css";

export interface TargetFieldsProps {
  line: DraftLine;
  unitPref: string;
  /** Hold movements swap the rep pair for a duration — a plank has no reps. */
  holdMode: boolean;
  onChange: (changes: Partial<DraftLine>) => void;
}

/**
 * The targets for one prescribed set.
 *
 * Every field starts empty and `null` means "not prescribed" rather than zero. A line may
 * legitimately carry no target at all: "bench press, three sets, work up to something heavy" is a
 * real instruction, and inventing a number would be worse than carrying none. The service accepts
 * that and only refuses a self-contradicting target, which is the single case flagged here.
 */
export function TargetFields({ line, unitPref, holdMode, onChange }: TargetFieldsProps) {
  const contradictory = lineIsContradictory(line);

  return (
    <div className={styles.wrap}>
      <div className={styles.grid}>
        {holdMode ? (
          <NumberField
            label="Hold"
            unit="s"
            step={5}
            value={line.targetHoldSeconds}
            onChange={(v) => onChange({ targetHoldSeconds: v })}
          />
        ) : (
          <>
            <NumberField
              label="Reps"
              value={line.targetRepsMin}
              onChange={(v) => onChange({ targetRepsMin: v })}
            />
            <NumberField
              label="up to"
              value={line.targetRepsMax}
              onChange={(v) => onChange({ targetRepsMax: v })}
            />
          </>
        )}
        <NumberField
          label="Weight"
          unit={unitPref}
          decimal
          step={2.5}
          value={line.targetWeightKg}
          onChange={(v) => onChange({ targetWeightKg: v })}
        />
        <NumberField
          label="RPE"
          decimal
          step={0.5}
          min={1}
          max={10}
          value={line.targetRpe}
          onChange={(v) => onChange({ targetRpe: v })}
        />
      </div>
      {contradictory && (
        <p className={styles.error} role="alert">
          The rep range counts down. Set the second number at or above the first.
        </p>
      )}
    </div>
  );
}
