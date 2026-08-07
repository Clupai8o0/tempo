"use client";

import { TargetFields } from "./TargetFields";
import type { DraftLine } from "./types";
import styles from "./PlanLineRow.module.css";

export interface PlanLineRowProps {
  line: DraftLine;
  setNumber: number;
  unitPref: string;
  holdMode: boolean;
  /** Removing the last line of a movement removes the movement, so the caller labels it. */
  onRemove: () => void;
  onChange: (changes: Partial<DraftLine>) => void;
}

/** One prescribed set: its number within the movement, its targets, and a way to drop it. */
export function PlanLineRow({
  line,
  setNumber,
  unitPref,
  holdMode,
  onRemove,
  onChange,
}: PlanLineRowProps) {
  return (
    <li className={styles.row}>
      <span className={styles.setNumber} aria-hidden>
        {setNumber}
      </span>
      <div className={styles.fields}>
        <TargetFields line={line} unitPref={unitPref} holdMode={holdMode} onChange={onChange} />
      </div>
      <button
        type="button"
        className={styles.remove}
        onClick={onRemove}
        aria-label={`Remove set ${setNumber}`}
      >
        ×
      </button>
    </li>
  );
}
