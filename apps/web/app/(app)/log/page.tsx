import Link from "next/link";
import type { Metadata } from "next";

// Deep imports, not the `@/components/log` barrel: `SessionLogger` drags the `motion` runtime
// (~42 KB gz) in with it, and this route never animates. See the ESLint guard on the group.
import { SessionStarter } from "@/components/log/SessionStarter";
import { SessionSummaryCard } from "@/components/log/SessionSummaryCard";
import { UpcomingList } from "@/components/plan/UpcomingList";
import { Button, Card, LocalTime } from "@/components/ui";
import { getActiveSession, listSessions, listUpcomingSessions } from "@/lib/api";
import styles from "./page.module.css";

export const metadata: Metadata = {
  title: "Log",
  description: "Start a workout and log your sets — fast, one-handed, offline-ready.",
};

type RawParams = Record<string, string | string[] | undefined>;

function one(value: string | string[] | undefined): string {
  return (Array.isArray(value) ? value[0] : value) ?? "";
}

export default async function LogPage({ searchParams }: { searchParams: Promise<RawParams> }) {
  const params = await searchParams;
  const exerciseSlug = one(params.exercise) || undefined;

  // "In progress" comes from the server's lifecycle flag (`ended_at IS NULL`), never from a
  // date comparison — that used to evaluate in the server's timezone (Phase 11A).
  const [{ items }, { session: active }, upcoming] = await Promise.all([
    listSessions(20),
    getActiveSession(),
    listUpcomingSessions(),
  ]);
  // Excluded from Recent as well as the Continue card: `listSessions` returns everything the user
  // has, and since Phase 11N that includes workouts dated ahead of now. A plan appearing under
  // "Recent workouts" would read as training already done.
  const upcomingIds = new Set(upcoming.map((session) => session.id));
  const recent = items.filter(
    (session) => session.id !== active?.id && !upcomingIds.has(session.id),
  );
  const continueHref = active
    ? `/log/${active.id}${exerciseSlug ? `?add=${encodeURIComponent(exerciseSlug)}` : ""}`
    : null;

  return (
    <div className={styles.page}>
      <header className={styles.head}>
        <p className="eyebrow">Log a workout</p>
        <h1 className={styles.title}>{active ? "Today’s workout" : "Start training"}</h1>
        <p className={styles.lede}>
          {active
            ? "Pick up where you left off, or start a fresh session."
            : "Start a session, add your movements, and log sets as you go. Personal records celebrate themselves."}
        </p>
      </header>

      {active && continueHref ? (
        <div className={styles.activeArea}>
          <Link href={continueHref} className={styles.continueLink}>
            <Card interactive padded className={styles.continue}>
              <div>
                <p className="eyebrow">In progress</p>
                <p className={styles.continueTitle}>{active.title ?? "Workout"}</p>
                <p className={styles.continueSub}>
                  Started <LocalTime iso={active.performed_at} format="time" />
                </p>
              </div>
              <span className={styles.continueCta} aria-hidden>
                Continue →
              </span>
            </Card>
          </Link>
          <SessionStarter exerciseSlug={exerciseSlug} compact />
        </div>
      ) : (
        <Card padded className={styles.starterCard}>
          <SessionStarter exerciseSlug={exerciseSlug} />
        </Card>
      )}

      <UpcomingList sessions={upcoming} />

      {/* Below the plans it acts on, above the history it has nothing to do with. Secondary to
          the "start training now" path above, which is what most visits to /log are for. */}
      <div className={styles.planCta}>
        <Link href="/log/plan/new">
          <Button variant="outline">Plan a workout</Button>
        </Link>
      </div>

      {recent.length > 0 && (
        <section className={styles.recent} aria-labelledby="recent-heading">
          <h2 id="recent-heading" className={styles.recentHeading}>
            Recent workouts
          </h2>
          <div className={styles.recentList}>
            {recent.map((session) => (
              <SessionSummaryCard key={session.id} session={session} />
            ))}
          </div>
        </section>
      )}
    </div>
  );
}
