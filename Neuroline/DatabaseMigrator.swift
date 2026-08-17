import Foundation
import GRDB

enum NeurolineDatabaseMigrator {
    static func makeMigrator() -> DatabaseMigrator {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("create_initial_memory_schema") { db in
            try db.create(table: "thoughts") { table in
                table.column("id", .text).primaryKey()
                table.column("content", .text).notNull()
                table.column("source", .text).notNull()
                table.column("type", .text).notNull()
                table.column("summary", .text)
                table.column("tags", .text).notNull()
                table.column("created_at", .integer).notNull()
                table.column("updated_at", .integer).notNull()
            }

            try db.create(table: "voice_notes") { table in
                table.column("id", .text).primaryKey()
                table.column("thought_id", .text).notNull()
                    .references("thoughts", onDelete: .cascade)
                table.column("local_audio_path", .text)
                table.column("duration_seconds", .double)
                table.column("created_at", .integer).notNull()
            }

            try db.create(table: "memory_links") { table in
                table.column("id", .text).primaryKey()
                table.column("source_thought_id", .text).notNull()
                table.column("target_thought_id", .text).notNull()
                table.column("reason", .text)
                table.column("confidence", .double)
                table.column("created_at", .integer).notNull()
            }

            try db.create(table: "memory_insights") { table in
                table.column("id", .text).primaryKey()
                table.column("insight_type", .text).notNull()
                table.column("title", .text).notNull()
                table.column("summary", .text).notNull()
                table.column("evidence_thought_ids", .text).notNull()
                table.column("confidence", .double)
                table.column("created_at", .integer).notNull()
            }

            try db.create(index: "idx_thoughts_created_at", on: "thoughts", columns: ["created_at"])
            try db.create(index: "idx_thoughts_type", on: "thoughts", columns: ["type"])
            try db.create(index: "idx_voice_notes_thought_id", on: "voice_notes", columns: ["thought_id"])
            try db.create(index: "idx_memory_links_source_thought_id", on: "memory_links", columns: ["source_thought_id"])
            try db.create(index: "idx_memory_links_target_thought_id", on: "memory_links", columns: ["target_thought_id"])
            try db.create(index: "idx_memory_insights_created_at", on: "memory_insights", columns: ["created_at"])
        }

        migrator.registerMigration("add_thought_embeddings_table") { db in
            try db.create(table: "thought_embeddings") { table in
                table.column("thought_id", .text).primaryKey()
                    .references("thoughts", onDelete: .cascade)
                table.column("embedding", .blob).notNull()
                table.column("model", .text).notNull()
                table.column("dimensions", .integer).notNull()
                table.column("created_at", .integer).notNull()
            }

            try db.create(index: "idx_thought_embeddings_model", on: "thought_embeddings", columns: ["model"])
            try db.create(index: "idx_thought_embeddings_created_at", on: "thought_embeddings", columns: ["created_at"])
        }

        migrator.registerMigration("add_unique_memory_links_index") { db in
            try db.create(
                index: "idx_memory_links_source_target_unique",
                on: "memory_links",
                columns: ["source_thought_id", "target_thought_id"],
                unique: true
            )
        }

        migrator.registerMigration("add_memory_insights_type_index") { db in
            try db.create(index: "idx_memory_insights_insight_type", on: "memory_insights", columns: ["insight_type"])
        }

        migrator.registerMigration("add_thought_memory_processing_state") { db in
            try db.alter(table: "thoughts") { table in
                table.add(column: "memory_processing_state", .text)
                    .notNull()
                    .defaults(to: ThoughtMemoryProcessingState.complete.rawValue)
            }
        }

        migrator.registerMigration("add_thought_attachment_columns") { db in
            try db.alter(table: "thoughts") { table in
                table.add(column: "attachment_local_relative_path", .text)
                table.add(column: "attachment_kind", .text)
            }
        }

        migrator.registerMigration("add_feynman_reflection_tables") { db in
            try db.create(table: "feynman_question_sets") { table in
                table.column("id", .text).primaryKey()
                table.column("insight_id", .text).notNull().unique()
                table.column("questions_json", .text).notNull()
                table.column("provider_name", .text).notNull()
                table.column("created_at", .integer).notNull()
            }

            try db.create(table: "feynman_answers") { table in
                table.column("id", .text).primaryKey()
                table.column("insight_id", .text).notNull()
                table.column("question_text", .text).notNull()
                table.column("answer_thought_id", .text).notNull()
                    .references("thoughts", onDelete: .cascade)
                table.column("created_at", .integer).notNull()
            }

            try db.create(
                index: "idx_feynman_answers_insight_id",
                on: "feynman_answers",
                columns: ["insight_id"]
            )
            try db.create(
                index: "idx_feynman_answers_insight_question_unique",
                on: "feynman_answers",
                columns: ["insight_id", "question_text"],
                unique: true
            )
        }

        migrator.registerMigration("add_detected_intentions_table") { db in
            try db.create(table: "detected_intentions") { table in
                table.column("id", .text).primaryKey()
                table.column("original_memory_id", .text).notNull().unique()
                    .references("thoughts", onDelete: .cascade)
                table.column("intention_text", .text).notNull()
                table.column("created_at", .integer).notNull()
                table.column("suggested_follow_up_date", .integer).notNull()
                table.column("status", .text).notNull()
            }

            try db.create(
                index: "idx_detected_intentions_status_follow_up",
                on: "detected_intentions",
                columns: ["status", "suggested_follow_up_date"]
            )
        }

        migrator.registerMigration("cleanup_demo_thought_content_v1") { db in
            let replacements: [(match: String, content: String)] = [
                ("hey, how are you", "Need to think through the product roadmap"),
                ("hey how are you", "Need to think through the product roadmap"),
                ("how are you", "Feeling scattered today, too many open loops"),
                ("how are you?", "Feeling scattered today, too many open loops"),
                ("hey, how are you?", "Need to think through the product roadmap")
            ]

            for item in replacements {
                try db.execute(
                    sql: """
                    UPDATE thoughts
                    SET content = ?, updated_at = CAST(strftime('%s','now') AS INTEGER) * 1000
                    WHERE lower(trim(content)) = ?
                    """,
                    arguments: [item.content, item.match]
                )
            }

            try db.execute(
                sql: """
                DELETE FROM thoughts
                WHERE lower(trim(content)) IN ('hi', 'hello', 'hey')
                """
            )
        }

        migrator.registerMigration("add_thought_remind_me_tables") { db in
            try db.create(table: "thought_reminders") { table in
                table.column("id", .text).primaryKey()
                table.column("thought_id", .text).notNull().unique()
                    .references("thoughts", onDelete: .cascade)
                table.column("notification_id", .text).notNull()
                table.column("scheduled_at", .integer).notNull()
                table.column("priority", .text).notNull()
                table.column("privacy_mode", .text).notNull()
                table.column("created_at", .integer).notNull()
                table.column("updated_at", .integer).notNull()
            }

            try db.create(
                index: "idx_thought_reminders_scheduled_at",
                on: "thought_reminders",
                columns: ["scheduled_at"]
            )

            try db.create(table: "widget_pins") { table in
                table.column("thought_id", .text).primaryKey()
                    .references("thoughts", onDelete: .cascade)
                table.column("pinned_at", .integer).notNull()
            }

            try db.create(
                index: "idx_widget_pins_pinned_at",
                on: "widget_pins",
                columns: ["pinned_at"]
            )
        }

        migrator.registerMigration("lock_screen_single_persistent_reminder") { db in
            try db.alter(table: "widget_pins") { table in
                table.add(column: "privacy_mode", .text)
                    .notNull()
                    .defaults(to: ReminderPrivacyMode.hideText.rawValue)
            }

            try db.execute(
                sql: """
                DELETE FROM widget_pins
                WHERE thought_id NOT IN (
                    SELECT thought_id FROM (
                        SELECT thought_id FROM widget_pins ORDER BY pinned_at DESC LIMIT 1
                    )
                )
                """
            )
        }

        migrator.registerMigration("add_thought_live_reminders") { db in
            try db.create(table: "thought_live_reminders") { table in
                table.column("thought_id", .text).primaryKey()
                    .references("thoughts", onDelete: .cascade)
                table.column("activity_id", .text).notNull()
                table.column("privacy_mode", .text).notNull()
                table.column("started_at", .integer).notNull()
            }
        }

        return migrator
    }
}
