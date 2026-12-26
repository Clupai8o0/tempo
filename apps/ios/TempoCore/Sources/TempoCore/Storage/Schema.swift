import GRDB

/// The migrations: docs/22 "Tables" and "Field rules", plus the food tables and the local cache.
enum Schema {
    /// Synced tables, children before parents so they can be emptied in this order.
    static let syncedTables = [
        "set", "session", "plan_item", "week_slot", "plan", "person", "goal_change", "custom_move", "move_pref",
        "day_flag", "hurt", "break", "meal", "weigh_in", "food_target", "body_profile",
    ]
    static let localTables = ["session_draft", "session_total", "set_pr", "lift_record", "milestone", "next_bump"]
    static let syncTables = ["sync_dirty", "sync_row", "sync_state"]
    static let trackedTables = ["custom_move", "session", "set"]

    static func register(_ migrator: inout DatabaseMigrator) {
        migrator.registerMigration("v1-training") { db in
            try createPeople(db)
            try createPlans(db)
            try createSessions(db)
        }
        migrator.registerMigration("v1-food", migrate: createFood)
        migrator.registerMigration("v1-cache", migrate: createCache)
        migrator.registerMigration("v2-machine") { db in
            try db.alter(table: "move_pref") { t in
                t.add(column: "machine", .text)
            }
        }
        migrator.registerMigration("v3-session-plan-name") { db in
            try db.alter(table: "session") { t in
                t.add(column: "plan_name", .text)
            }
            try db.execute(sql: "UPDATE session SET plan_name = (SELECT name FROM plan WHERE plan.id = session.plan_id)")
        }
        migrator.registerMigration("v4-sync", migrate: createSync)
        migrator.registerMigration("v5-late-pushes") { db in
            try db.execute(sql: "ALTER TABLE sync_row ADD COLUMN late TEXT")
        }
    }

    private static func createSync(_ db: Database) throws {
        try db.execute(sql: """
            CREATE TABLE sync_dirty (
                table_name TEXT NOT NULL, id TEXT NOT NULL, n INTEGER NOT NULL,
                PRIMARY KEY (table_name, id)
            ) WITHOUT ROWID;
            CREATE TABLE sync_row (
                table_name TEXT NOT NULL, id TEXT NOT NULL, rev INTEGER, sent TEXT, problem TEXT,
                locally_hidden INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (table_name, id)
            ) WITHOUT ROWID;
            CREATE TABLE sync_state (
                binding INTEGER PRIMARY KEY,
                account_id TEXT NOT NULL, cursor INTEGER NOT NULL DEFAULT 0, last_synced_at INTEGER
            );
            CREATE UNIQUE INDEX sync_singleton ON sync_state((1));
            """)
        for table in trackedTables {
            for event in ["INSERT", "UPDATE"] {
                // An outer OR clause can override INSERT OR IGNORE inside a trigger.
                try db.execute(sql: """
                    CREATE TRIGGER sync_\(table)_\(event) AFTER \(event) ON "\(table)" BEGIN
                        INSERT INTO sync_dirty VALUES ('\(table)', NEW.id, 1)
                        ON CONFLICT(table_name, id) DO UPDATE SET n = n + 1;
                    END
                    """)
            }
            // Unticking and leaving a draft remove its rows outright.
            try db.execute(sql: """
                CREATE TRIGGER sync_\(table)_delete AFTER DELETE ON "\(table)" BEGIN
                    DELETE FROM sync_dirty WHERE table_name = '\(table)' AND id = OLD.id;
                END
                """)
        }
    }

    private static func synced(_ db: Database, _ name: String, _ columns: (TableDefinition) -> Void) throws {
        try db.create(table: name) { t in
            t.primaryKey("id", .text)
            t.column("owner_id", .text).notNull()
            t.column("created_by", .text).notNull()
            t.column("created_at", .integer).notNull()
            t.column("updated_at", .integer).notNull()
            t.column("deleted_at", .integer)
            columns(t)
        }
    }

    /// A unique key that only live rows take part in, so a deleted row never blocks a new one.
    private static func uniqueLive(_ db: Database, _ table: String, _ columns: [String]) throws {
        try db.create(
            index: "\(table)_key", on: table, columns: columns, options: .unique, condition: Column("deleted_at") == nil
        )
    }

    private static func enteredColumns(_ t: TableDefinition) {
        t.column("entered_weight", .double)
        t.column("entered_unit", .text).check { ["kg", "lb"].contains($0) }
    }

    private static func createPeople(_ db: Database) throws {
        try synced(db, "person") { t in
            t.column("display_name", .text).notNull()
            t.column("pronouns", .text)
            t.column("figures", .text).notNull().check { ["mixed", "like-me"].contains($0) }
            t.column("avatar", .text)
            t.column("train_goal", .text).notNull()
            t.column("kit", .text).notNull()
            t.column("unit", .text).notNull().check { ["kg", "lb"].contains($0) }
            t.column("theme", .text).notNull()
            t.column("ask_rpe", .boolean).notNull()
            t.column("default_plan_id", .text)
        }
        try uniqueLive(db, "person", ["owner_id"])
        try synced(db, "goal_change") { t in
            t.column("local_day", .text).notNull()
            t.column("week_goal", .integer).notNull().check { $0 >= 1 && $0 <= 7 }
        }
        try uniqueLive(db, "goal_change", ["owner_id", "local_day"])
        try createMoves(db)
        try createDays(db)
    }

    private static func createMoves(_ db: Database) throws {
        try synced(db, "custom_move") { t in
            t.column("slug", .text).notNull()
            t.column("name", .text).notNull()
            t.column("muscle", .text).notNull()
            t.column("equipment", .text).notNull()
            t.column("base_kg", .double).notNull().check { $0 >= 0 }
            t.column("reps", .integer).notNull().check { $0 >= 0 }
            t.column("hold", .boolean).notNull()
            t.column("assisted", .boolean).notNull()
            t.column("seated", .boolean).notNull()
            t.column("cues", .text).notNull()
        }
        try uniqueLive(db, "custom_move", ["owner_id", "slug"])
        try synced(db, "move_pref") { t in
            t.column("exercise", .text).notNull()
            t.column("weight_step_kg", .double).check { $0 > 0 }
            t.column("rest_seconds", .integer).check { $0 >= 0 }
        }
        try uniqueLive(db, "move_pref", ["owner_id", "exercise"])
    }

    private static func createDays(_ db: Database) throws {
        try synced(db, "day_flag") { t in
            t.column("local_day", .text).notNull()
            t.column("easy", .boolean).notNull()
            t.column("extra_moves", .text).notNull()
        }
        try uniqueLive(db, "day_flag", ["owner_id", "local_day"])
        try synced(db, "hurt") { t in
            t.column("area", .text).notNull()
            t.column("until_day", .text).notNull()
            t.column("cleared_at", .integer)
        }
        try synced(db, "break") { t in
            t.column("until_day", .text).notNull()
            t.column("cleared_at", .integer)
        }
    }

    private static func createPlans(_ db: Database) throws {
        try synced(db, "plan") { t in
            t.column("name", .text).notNull()
        }
        try synced(db, "plan_item") { t in
            t.column("plan_id", .text).notNull().indexed().references("plan")
            t.column("position", .integer).notNull().check { $0 >= 0 }
            t.column("exercise", .text).notNull()
            t.column("sets", .integer).notNull().check { $0 >= 1 }
            t.column("reps", .integer).check { $0 >= 0 }
            t.column("weight_kg", .double).check { $0 >= 0 }
            enteredColumns(t)
        }
        try synced(db, "week_slot") { t in
            t.column("weekday", .integer).notNull().check { $0 >= 1 && $0 <= 7 }
            t.column("plan_id", .text).notNull().references("plan")
        }
        try uniqueLive(db, "week_slot", ["owner_id", "weekday"])
    }

    private static func createSessions(_ db: Database) throws {
        try synced(db, "session") { t in
            t.column("started_at", .integer).notNull()
            t.column("ended_at", .integer)
            t.column("time_zone", .text).notNull()
            t.column("local_day", .text).notNull()
            t.column("local_hour", .integer).notNull().check { $0 >= 0 && $0 <= 23 }
            t.column("plan_id", .text)
            t.column("quiet", .boolean).notNull()
            t.column("feel", .text)
            t.column("source", .text).notNull().check { ["live", "backfill", "import"].contains($0) }
            t.column("legacy_sets", .integer).check { $0 >= 0 }
            t.column("legacy_volume_kg", .double).check { $0 >= 0 }
            t.column("notes", .text)
        }
        try db.create(
            index: "session_finished", on: "session", columns: ["local_day", "started_at"],
            condition: Column("ended_at") != nil && Column("deleted_at") == nil
        )
        // One open session per person.
        try db.create(
            index: "session_open", on: "session", columns: ["owner_id"], options: .unique,
            condition: Column("ended_at") == nil && Column("deleted_at") == nil
        )
        try createSets(db)
        try db.create(table: "session_draft") { t in
            t.primaryKey("session_id", .text).references("session", onDelete: .cascade)
            t.column("json", .blob).notNull()
            t.column("updated_at", .integer).notNull()
        }
    }

    private static func createSets(_ db: Database) throws {
        try synced(db, "set") { t in
            t.column("session_id", .text).notNull().references("session", onDelete: .cascade)
            t.column("exercise", .text).notNull()
            t.column("block", .integer).notNull().check { $0 >= 0 }
            t.column("seq", .integer).notNull().check { $0 >= 0 }
            t.column("done_at", .integer).notNull()
            t.column("local_day", .text).notNull()
            t.column("weight_kg", .double).notNull().check { $0 >= 0 }
            t.column("reps", .integer).check { $0 >= 0 }
            t.column("hold_seconds", .integer).check { $0 >= 0 }
            t.column("rpe", .double).check(sql: "rpe >= 1 AND rpe <= 10 AND rpe * 2 = CAST(rpe * 2 AS INTEGER)")
            enteredColumns(t)
            t.column("notes", .text)
            // A hold has seconds and no reps.
            t.check(sql: "reps IS NULL OR hold_seconds IS NULL")
        }
        try db.create(index: "set_exercise_session", on: "set", columns: ["exercise", "session_id"])
        try db.create(index: "set_session", on: "set", columns: ["session_id"])
    }

    private static func createFood(_ db: Database) throws {
        try createMeals(db)
        try synced(db, "food_target") { t in
            t.column("effective_from", .text).notNull()
            t.column("kcal", .integer).check { $0 > 0 }
            t.column("set_by_clinician", .boolean).notNull()
        }
        try uniqueLive(db, "food_target", ["owner_id", "effective_from"])
        try synced(db, "body_profile") { t in
            t.column("sex", .text).notNull().check { ["female", "male", "average"].contains($0) }
            t.column("birth_year", .integer).notNull()
            t.column("height_cm", .double).notNull().check { $0 > 0 }
            t.column("weight_kg", .double).notNull().check { $0 > 0 }
            t.column("activity", .integer).notNull().check { $0 >= 1 && $0 <= 4 }
            t.column("goal", .text).notNull().check { ["lose", "keep", "gain", "track"].contains($0) }
            t.column("pace", .text).check { ["gentle", "steady", "faster", "lean"].contains($0) }
            t.column("no_auto_target", .boolean).notNull()
        }
        try uniqueLive(db, "body_profile", ["owner_id"])
    }

    private static func createMeals(_ db: Database) throws {
        try synced(db, "meal") { t in
            t.column("occurred_at", .integer).notNull()
            t.column("time_zone", .text).notNull()
            t.column("local_day", .text).notNull()
            t.column("title", .text).notNull()
            t.column("kcal", .integer).notNull().check { $0 >= 0 && $0 <= 10_000 }
            t.column("estimate_kcal", .integer).notNull().check { $0 >= 0 }
            t.column("items", .text).notNull()
            t.column("questions", .text).notNull()
            t.column("answers", .text).notNull()
            t.column("source", .text).notNull().check { ["typed", "repeat", "photo", "described"].contains($0) }
            t.column("client_request_id", .text).notNull()
            t.column("has_photo", .boolean).notNull()
        }
        // Covers deleted rows too: a retried request must not bring a removed meal back as a new one.
        try db.create(index: "meal_request", on: "meal", columns: ["owner_id", "client_request_id"], options: .unique)
        try db.create(index: "meal_day", on: "meal", columns: ["local_day"])
        try synced(db, "weigh_in") { t in
            t.column("measured_at", .integer).notNull()
            t.column("time_zone", .text).notNull()
            t.column("local_day", .text).notNull()
            t.column("weight_kg", .double).notNull().check { $0 >= 20 && $0 <= 400 }
            enteredColumns(t)
            t.column("source", .text).notNull()
        }
        try db.create(index: "weigh_in_day", on: "weigh_in", columns: ["local_day"])
    }

    private static func createCache(_ db: Database) throws {
        try db.create(table: "session_total") { t in
            t.primaryKey("session_id", .text)
            t.column("exercises", .text).notNull()
            t.column("sets", .integer).notNull()
            t.column("reps", .integer).notNull()
            t.column("volume_kg", .double).notNull()
            t.column("records", .integer).notNull()
        }
        try db.create(table: "set_pr") { t in
            t.primaryKey("set_id", .text)
            t.column("kinds", .text).notNull()
        }
        try db.create(table: "lift_record") { t in
            t.primaryKey("exercise", .text)
            t.column("record", .text).notNull()
            t.column("sessions", .integer).notNull()
            t.column("last_day", .text).notNull()
            t.column("last_sets", .text).notNull()
        }
        try db.create(table: "milestone") { t in
            t.primaryKey("id", .text)
            t.column("day", .text).notNull()
        }
        try db.create(table: "next_bump") { t in
            t.primaryKey("exercise", .text)
            t.column("kg", .double).notNull()
            t.column("why", .text)
        }
    }
}
