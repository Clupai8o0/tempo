import type { Metadata } from "next";

import { PlanBuilder } from "@/components/plan/PlanBuilder";
import { requireUser } from "@/lib/auth";
import type { UnitPref } from "@/lib/types";
import styles from "./page.module.css";

export const metadata: Metadata = {
  title: "Plan a workout",
  description: "Write a workout before you do it: movements, sets, and what to aim for.",
};

export default async function NewPlanPage() {
  const me = await requireUser("/log/plan/new");
  const unit = me.unit_pref as UnitPref;

  return (
    <div className={styles.page}>
      <header className={styles.head}>
        <p className="eyebrow">Plan</p>
        <h1 className={styles.title}>Write a workout</h1>
        <p className={styles.lede}>
          Nothing here counts as training. A plan sits in its own place until you work through it,
          so it never moves your volume, tonnage or records.
        </p>
      </header>

      <PlanBuilder unitPref={unit} />
    </div>
  );
}
