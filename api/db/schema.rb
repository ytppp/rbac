# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2026_12_09_000007) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_trgm"
  enable_extension "plpgsql"

  create_table "admin_audit_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "action", null: false
    t.string "target_type", null: false
    t.bigint "target_id"
    t.string "target_label"
    t.jsonb "changeset", default: {}, null: false
    t.string "ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["action", "created_at"], name: "index_admin_audit_logs_on_action_created"
    t.index ["created_at"], name: "index_admin_audit_logs_on_created_at"
    t.index ["target_type", "target_id"], name: "index_admin_audit_logs_on_target_type_and_target_id"
    t.index ["user_id"], name: "index_admin_audit_logs_on_user_id"
  end

  create_table "announcements", force: :cascade do |t|
    t.string "title", null: false
    t.text "body", null: false
    t.integer "target", default: 0, null: false
    t.bigint "user_id"
    t.bigint "sender_id", null: false
    t.integer "recipients_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sender_id"], name: "index_announcements_on_sender_id"
    t.index ["user_id"], name: "index_announcements_on_user_id"
  end

  create_table "channels", force: :cascade do |t|
    t.string "name", null: false
    t.string "icon", default: "", null: false
    t.integer "sort", default: 0, null: false
    t.integer "status", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_channels_on_name", unique: true
    t.index ["sort"], name: "index_channels_on_sort"
  end

  create_table "comment_likes", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "comment_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["comment_id"], name: "index_comment_likes_on_comment_id"
    t.index ["user_id", "comment_id"], name: "index_comment_likes_on_user_id_and_comment_id", unique: true
    t.index ["user_id"], name: "index_comment_likes_on_user_id"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "note_id", null: false
    t.bigint "user_id", null: false
    t.bigint "parent_id"
    t.text "content", null: false
    t.integer "likes_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id", "created_at"], name: "index_comments_on_note_id_and_created_at"
    t.index ["note_id", "parent_id", "likes_count", "created_at"], name: "index_comments_on_note_parent_likes"
    t.index ["note_id"], name: "index_comments_on_note_id"
    t.index ["parent_id", "created_at", "id"], name: "index_comments_on_parent_created"
    t.index ["parent_id"], name: "index_comments_on_parent_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "login_logs", force: :cascade do |t|
    t.bigint "user_id"
    t.string "email"
    t.string "ip"
    t.text "user_agent"
    t.boolean "success", default: false, null: false
    t.string "failure_reason"
    t.boolean "abnormal", default: false, null: false
    t.string "abnormal_reason"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "handled_at"
    t.bigint "handled_by_id"
    t.string "sid"
    t.index ["abnormal", "handled_at"], name: "index_login_logs_on_abnormal_and_handled_at"
    t.index ["abnormal"], name: "index_login_logs_on_abnormal"
    t.index ["email"], name: "index_login_logs_on_email"
    t.index ["sid"], name: "index_login_logs_on_sid"
    t.index ["user_id", "created_at"], name: "index_login_logs_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_login_logs_on_user_id"
  end

  create_table "media_assets", force: :cascade do |t|
    t.string "url", null: false
    t.string "storage_key", null: false
    t.string "filename"
    t.string "content_type"
    t.bigint "byte_size", default: 0, null: false
    t.integer "width"
    t.integer "height"
    t.string "scope", default: "notes", null: false
    t.bigint "uploader_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_at"], name: "index_media_assets_on_created_at"
    t.index ["uploader_id"], name: "index_media_assets_on_uploader_id"
    t.index ["url"], name: "index_media_assets_on_url", unique: true
  end

  create_table "note_favorites", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "note_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id"], name: "index_note_favorites_on_note_id"
    t.index ["user_id", "created_at"], name: "index_note_favorites_on_user_created"
    t.index ["user_id", "note_id"], name: "index_note_favorites_on_user_id_and_note_id", unique: true
    t.index ["user_id"], name: "index_note_favorites_on_user_id"
  end

  create_table "note_likes", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "note_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id"], name: "index_note_likes_on_note_id"
    t.index ["user_id", "created_at"], name: "index_note_likes_on_user_created"
    t.index ["user_id", "note_id"], name: "index_note_likes_on_user_id_and_note_id", unique: true
  end

  create_table "note_reviews", force: :cascade do |t|
    t.bigint "note_id", null: false
    t.integer "from_status", null: false
    t.integer "to_status", null: false
    t.string "action", null: false
    t.text "reason"
    t.bigint "reviewer_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id", "created_at"], name: "index_note_reviews_on_note_id_and_created_at"
    t.index ["note_id"], name: "index_note_reviews_on_note_id"
    t.index ["reviewer_id"], name: "index_note_reviews_on_reviewer_id"
  end

  create_table "note_tags", force: :cascade do |t|
    t.bigint "note_id", null: false
    t.bigint "tag_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["note_id", "tag_id"], name: "index_note_tags_on_note_id_and_tag_id", unique: true
    t.index ["note_id"], name: "index_note_tags_on_note_id"
    t.index ["tag_id"], name: "index_note_tags_on_tag_id"
  end

  create_table "notes", force: :cascade do |t|
    t.string "title", null: false
    t.string "cover_url", null: false
    t.decimal "cover_ratio", precision: 6, scale: 4, default: "1.0", null: false
    t.string "author_name", null: false
    t.string "avatar_color", default: "#ff6b6b", null: false
    t.integer "likes_count", default: 0, null: false
    t.string "channel", null: false
    t.integer "sort", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.text "content", default: "", null: false
    t.jsonb "sections", default: [], null: false
    t.integer "status", default: 2, null: false
    t.bigint "channel_id"
    t.boolean "recommended", default: false, null: false
    t.boolean "pinned", default: false, null: false
    t.boolean "featured", default: false, null: false
    t.datetime "scheduled_at"
    t.index ["author_name"], name: "index_notes_on_author_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["channel"], name: "index_notes_on_channel"
    t.index ["channel"], name: "index_notes_on_channel_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["channel_id", "status"], name: "index_notes_on_channel_status"
    t.index ["channel_id"], name: "index_notes_on_channel_id"
    t.index ["pinned", "recommended"], name: "index_notes_on_pinned_and_recommended"
    t.index ["scheduled_at"], name: "index_notes_on_scheduled_at"
    t.index ["sort"], name: "index_notes_on_sort"
    t.index ["status", "pinned", "recommended", "sort", "id"], name: "index_notes_on_feed_order", order: { pinned: :desc, recommended: :desc }
    t.index ["status"], name: "index_notes_on_status"
    t.index ["title"], name: "index_notes_on_title_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["user_id", "status", "sort", "id"], name: "index_notes_on_user_status_sort"
    t.index ["user_id"], name: "index_notes_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "actor_id"
    t.string "action", null: false
    t.bigint "note_id"
    t.bigint "comment_id"
    t.datetime "read_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "title"
    t.text "body"
    t.bigint "announcement_id"
    t.index ["announcement_id"], name: "index_notifications_on_announcement_id"
    t.index ["note_id"], name: "index_notifications_on_note_id"
    t.index ["user_id", "created_at"], name: "index_notifications_on_user_created"
    t.index ["user_id", "read_at"], name: "index_notifications_on_user_id_and_read_at"
    t.index ["user_id"], name: "index_notifications_on_user_id"
  end

  create_table "permissions", force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.integer "type", default: 0, null: false
    t.bigint "parent_id"
    t.string "path"
    t.string "component"
    t.string "icon"
    t.integer "sort", default: 0, null: false
    t.integer "status", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_permissions_on_code", unique: true
    t.index ["parent_id"], name: "index_permissions_on_parent_id"
    t.index ["type", "status"], name: "index_permissions_on_type_and_status"
  end

  create_table "reports", force: :cascade do |t|
    t.bigint "note_id"
    t.bigint "user_id", null: false
    t.string "reason", null: false
    t.text "detail"
    t.integer "status", default: 0, null: false
    t.bigint "handled_by"
    t.datetime "handled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "comment_id"
    t.index ["comment_id", "user_id"], name: "index_reports_on_comment_id_and_user_id", unique: true
    t.index ["comment_id"], name: "index_reports_on_comment_id"
    t.index ["created_at"], name: "index_reports_on_created_at"
    t.index ["note_id", "user_id"], name: "index_reports_on_note_only", unique: true, where: "(comment_id IS NULL)"
    t.index ["note_id"], name: "index_reports_on_note_id"
    t.index ["status", "created_at"], name: "index_reports_on_status_created"
    t.index ["status"], name: "index_reports_on_status"
    t.index ["user_id"], name: "index_reports_on_user_id"
  end

  create_table "role_permissions", force: :cascade do |t|
    t.bigint "role_id", null: false
    t.bigint "permission_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["permission_id"], name: "index_role_permissions_on_permission_id"
    t.index ["role_id", "permission_id"], name: "index_role_permissions_on_role_id_and_permission_id", unique: true
    t.index ["role_id"], name: "index_role_permissions_on_role_id"
  end

  create_table "roles", force: :cascade do |t|
    t.string "name", null: false
    t.string "code", null: false
    t.string "description"
    t.integer "status", default: 1, null: false
    t.boolean "built_in", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_roles_on_code", unique: true
    t.index ["status"], name: "index_roles_on_status"
  end

  create_table "security_events", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "action", null: false
    t.string "detail"
    t.string "ip"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "detail_code"
    t.index ["user_id", "created_at"], name: "index_security_events_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_security_events_on_user_id"
  end

  create_table "sensitive_words", force: :cascade do |t|
    t.string "word", null: false
    t.boolean "enabled", default: true, null: false
    t.bigint "created_by"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["enabled"], name: "index_sensitive_words_on_enabled"
    t.index ["word"], name: "index_sensitive_words_on_word", unique: true
  end

  create_table "tags", force: :cascade do |t|
    t.string "name", null: false
    t.integer "notes_count", default: 0, null: false
    t.integer "sort", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_tags_on_name", unique: true
  end

  create_table "user_roles", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "role_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["role_id"], name: "index_user_roles_on_role_id"
    t.index ["user_id", "role_id"], name: "index_user_roles_on_user_id_and_role_id", unique: true
    t.index ["user_id"], name: "index_user_roles_on_user_id"
  end

  create_table "user_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "sid", null: false
    t.string "ip"
    t.string "user_agent"
    t.datetime "last_seen_at"
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "refresh_token_digest"
    t.index ["sid"], name: "index_user_sessions_on_sid", unique: true
    t.index ["user_id", "revoked_at"], name: "index_user_sessions_on_user_id_and_revoked_at"
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", null: false
    t.string "name", null: false
    t.string "password_digest", null: false
    t.integer "status", default: 1, null: false
    t.datetime "last_login_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "avatar_url"
    t.string "ban_reason"
    t.datetime "banned_until"
    t.string "mute_reason"
    t.datetime "muted_until"
    t.integer "token_version", default: 0, null: false
    t.string "otp_secret"
    t.datetime "otp_enabled_at"
    t.datetime "otp_last_used_at"
    t.text "otp_recovery_codes"
    t.index "lower((email)::text)", name: "index_users_on_lower_email", unique: true
    t.index ["banned_until"], name: "index_users_on_banned_until"
    t.index ["muted_until"], name: "index_users_on_muted_until"
    t.index ["status"], name: "index_users_on_status"
  end

  create_table "webauthn_credentials", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "external_id", null: false
    t.text "public_key", null: false
    t.bigint "sign_count", default: 0, null: false
    t.string "nickname"
    t.datetime "last_used_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["external_id"], name: "index_webauthn_credentials_on_external_id", unique: true
    t.index ["user_id", "created_at"], name: "index_webauthn_credentials_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_webauthn_credentials_on_user_id"
  end

  add_foreign_key "admin_audit_logs", "users", on_delete: :nullify
  add_foreign_key "comment_likes", "comments", on_delete: :cascade
  add_foreign_key "comment_likes", "users", on_delete: :cascade
  add_foreign_key "comments", "comments", column: "parent_id", on_delete: :cascade
  add_foreign_key "comments", "notes", on_delete: :cascade
  add_foreign_key "comments", "users", on_delete: :cascade
  add_foreign_key "login_logs", "users", on_delete: :nullify
  add_foreign_key "note_favorites", "notes", on_delete: :cascade
  add_foreign_key "note_favorites", "users", on_delete: :cascade
  add_foreign_key "note_likes", "notes", on_delete: :cascade
  add_foreign_key "note_likes", "users", on_delete: :cascade
  add_foreign_key "note_reviews", "notes"
  add_foreign_key "note_reviews", "users", column: "reviewer_id"
  add_foreign_key "note_tags", "notes", on_delete: :cascade
  add_foreign_key "note_tags", "tags", on_delete: :cascade
  add_foreign_key "notes", "channels"
  add_foreign_key "notes", "users", on_delete: :nullify
  add_foreign_key "notifications", "notes", on_delete: :cascade
  add_foreign_key "notifications", "users", column: "actor_id", on_delete: :nullify
  add_foreign_key "notifications", "users", on_delete: :cascade
  add_foreign_key "permissions", "permissions", column: "parent_id", on_delete: :restrict
  add_foreign_key "reports", "comments", on_delete: :cascade
  add_foreign_key "reports", "notes", on_delete: :cascade
  add_foreign_key "reports", "users", column: "handled_by", on_delete: :nullify
  add_foreign_key "reports", "users", on_delete: :cascade
  add_foreign_key "role_permissions", "permissions", on_delete: :cascade
  add_foreign_key "role_permissions", "roles", on_delete: :cascade
  add_foreign_key "security_events", "users"
  add_foreign_key "user_roles", "roles", on_delete: :cascade
  add_foreign_key "user_roles", "users", on_delete: :cascade
  add_foreign_key "user_sessions", "users"
  add_foreign_key "webauthn_credentials", "users"
end
