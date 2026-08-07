import Link from "next/link";

import { Card, LocalTime } from "@/components/ui";
import type { Session } from "@/lib/types";
import styles from "./UpcomingList.module.css";

/**
 * Workouts written but not yet trained (Phase 11N planning).
 *
 * Kept separate from the Continue card on purpose. A future-dated session is not "in progress" —
 * `get_active_session` refuses to return it until its start time passes (D36) — so the two
 * sections read different sources and can never both claim the same workout. That separation is
 * the whole reason the scheduling-skew rule exists.
 *
 * Renders nothing when there is no plan: an empty "Upcoming" heading above an already-empty page
 * is noise, not an empty state.
 */
export function UpcomingList({ sessions }: { sessions: Session[] }) {
  if (sessions.length === 0) return null;

  return (
    <section className={styles.section} aria-labelledby="upcoming-heading">
      <h2 id="upcoming-heading" className={`eyebrow ${styles.heading}`}>
        Upcoming
      </h2>
      <ul className={styles.list}>
        {sessions.map((session) => (
          <li key={session.id}>
            <Link href={`/log/plan/${session.id}`} className={styles.link}>
              <Card interactive padded className={styles.card}>
                <span className={styles.when}>
                  <LocalTime iso={session.performed_at} format="day" />
                </span>
                <span className={styles.title}>{session.title ?? "Planned workout"}</span>
                {session.type ? <span className={styles.type}>{session.type}</span> : null}
              </Card>
            </Link>
          </li>
        ))}
      </ul>
    </section>
  );
}
