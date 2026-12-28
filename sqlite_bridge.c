// Read-only in-process libsqlite3 bridge for Omarchy Recall (OpenCode v1 & v2 sessions).
// Compiled and linked directly by Blood's native FFI (`Package.ffi`).
#include <sqlite3.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct {
  uint8_t *buf;
  uint64_t cap;
  uint64_t len;
  bool overflow;
} OutBuf;

static void out_u32(OutBuf *o, uint32_t v) {
  if (o->len + 4 <= o->cap && !o->overflow) {
    o->buf[o->len + 0] = (uint8_t)(v & 0xFFu);
    o->buf[o->len + 1] = (uint8_t)((v >> 8) & 0xFFu);
    o->buf[o->len + 2] = (uint8_t)((v >> 16) & 0xFFu);
    o->buf[o->len + 3] = (uint8_t)((v >> 24) & 0xFFu);
  } else {
    o->overflow = true;
  }
  o->len += 4;
}

static void out_i64(OutBuf *o, int64_t v) {
  uint64_t u = (uint64_t)v;
  if (o->len + 8 <= o->cap && !o->overflow) {
    for (int i = 0; i < 8; i++) {
      o->buf[o->len + (uint64_t)i] = (uint8_t)((u >> (i * 8)) & 0xFFu);
    }
  } else {
    o->overflow = true;
  }
  o->len += 8;
}

static void out_str(OutBuf *o, const char *s, size_t n) {
  out_u32(o, (uint32_t)n);
  if (n > 0) {
    if (o->len + n <= o->cap && !o->overflow) {
      memcpy(o->buf + o->len, s, n);
    } else {
      o->overflow = true;
    }
    o->len += n;
  }
}

static size_t utf8_clip_len(const char *s, size_t n, size_t max_bytes) {
  if (n <= max_bytes) return n;
  size_t k = max_bytes;
  while (k > 0 && ((unsigned char)s[k] & 0xC0u) == 0x80u) {
    k--;
  }
  return k;
}

// Returns: 1 if table exists, 0 if absent, -1 on SQLite error (busy/corrupt).
static int table_exists(sqlite3 *db, const char *name) {
  sqlite3_stmt *st = NULL;
  const char *sql = "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?1 LIMIT 1";
  if (sqlite3_prepare_v2(db, sql, -1, &st, NULL) != SQLITE_OK) return -1;
  sqlite3_bind_text(st, 1, name, -1, SQLITE_STATIC);
  int rc = sqlite3_step(st);
  sqlite3_finalize(st);
  if (rc == SQLITE_ROW) return 1;
  if (rc == SQLITE_DONE) return 0;
  return -1;
}

// Returns true only when query prepares cleanly and steps all the way to SQLITE_DONE.
static bool run_export_query(sqlite3 *db, const char *sql, OutBuf *out) {
  sqlite3_stmt *st = NULL;
  if (sqlite3_prepare_v2(db, sql, -1, &st, NULL) != SQLITE_OK) return false;

  int rc = SQLITE_OK;
  while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
    const char *sid = (const char *)sqlite3_column_text(st, 0);
    int sid_n = sqlite3_column_bytes(st, 0);
    const char *dir = (const char *)sqlite3_column_text(st, 1);
    int dir_n = sqlite3_column_bytes(st, 1);
    int64_t ts = sqlite3_column_int64(st, 2);
    const char *txt = (const char *)sqlite3_column_text(st, 3);
    int txt_n = sqlite3_column_bytes(st, 3);

    if (!sid || sid_n <= 0 || !txt || txt_n < 8) continue;
    if (ts > 10000000000LL) ts /= 1000;

    size_t clipped = utf8_clip_len(txt, (size_t)txt_n, 1800u);
    out_str(out, sid, (size_t)sid_n);
    out_str(out, dir ? dir : "", dir ? (size_t)dir_n : 0u);
    out_i64(out, ts);
    out_str(out, txt, clipped);
  }
  sqlite3_finalize(st);
  return rc == SQLITE_DONE;
}

// Export OpenCode v1 (`session`/`part`) and v2 (`session_v2`/`session_part`/`session_message`)
// text turns in one read transaction as length-prefixed binary records into `out[0..cap]`.
// Returns:
//   >= 0 : exact bytes written
//   < -1 : buffer too small; required byte count is `-ret`
//   -1   : open, lock, or read failure (caller must NOT cache as empty)
int64_t recall_sqlite_export_opencode(
    const uint8_t *path_ptr, uint64_t path_len,
    uint8_t *out_ptr, uint64_t out_cap) {
  if (!path_ptr || path_len == 0 || path_len > 4096) return -1;

  char *path = (char *)malloc((size_t)path_len + 1u);
  if (!path) return -1;
  memcpy(path, path_ptr, (size_t)path_len);
  path[path_len] = '\0';

  sqlite3 *db = NULL;
  int rc = sqlite3_open_v2(path, &db, SQLITE_OPEN_READONLY, NULL);
  free(path);
  if (rc != SQLITE_OK || !db) {
    if (db) sqlite3_close(db);
    return -1;
  }

  sqlite3_busy_timeout(db, 150);
  if (sqlite3_exec(db, "PRAGMA query_only = ON;", NULL, NULL, NULL) != SQLITE_OK ||
      sqlite3_exec(db, "BEGIN DEFERRED;", NULL, NULL, NULL) != SQLITE_OK) {
    sqlite3_close(db);
    return -1;
  }

  OutBuf out = { .buf = out_ptr, .cap = out_cap, .len = 0, .overflow = false };
  bool ok = true;

  int has_v2_sess = table_exists(db, "session_v2");
  int has_v2_part = table_exists(db, "session_part");
  int has_v2_msg = table_exists(db, "session_message");
  int has_v1_sess = table_exists(db, "session");
  int has_v1_part = table_exists(db, "part");

  if (has_v2_sess < 0 || has_v2_part < 0 || has_v2_msg < 0 ||
      has_v1_sess < 0 || has_v1_part < 0) {
    ok = false;
  }

  // OpenCode v2 (`session_v2` + `session_part` text parts).
  if (ok && has_v2_sess == 1 && has_v2_part == 1) {
    static const char *SQL_V2_PART =
      "SELECT s.id, COALESCE(s.directory, ''), "
      "  COALESCE(p.time_updated, p.time_created, s.time_updated, s.time_created, 0), "
      "  COALESCE(json_extract(p.data, '$.text'), '') "
      "FROM session_part p "
      "JOIN session_v2 s ON s.id = p.session_id "
      "WHERE s.parent_id IS NULL AND s.time_archived IS NULL "
      "  AND p.type = 'text' AND json_valid(p.data) "
      "  AND length(COALESCE(json_extract(p.data, '$.text'), '')) >= 8";
    ok = run_export_query(db, SQL_V2_PART, &out);
  }

  // OpenCode v2 user prompts and inline assistant content stored on `session_message`.
  if (ok && has_v2_sess == 1 && has_v2_msg == 1) {
    static const char *SQL_V2_MSG_USER =
      "SELECT s.id, COALESCE(s.directory, ''), "
      "  COALESCE(m.time_updated, m.time_created, s.time_updated, s.time_created, 0), "
      "  COALESCE(json_extract(m.data, '$.text'), '') "
      "FROM session_message m "
      "JOIN session_v2 s ON s.id = m.session_id "
      "WHERE s.parent_id IS NULL AND s.time_archived IS NULL "
      "  AND m.type = 'user' AND json_valid(m.data) "
      "  AND length(COALESCE(json_extract(m.data, '$.text'), '')) >= 8";
    static const char *SQL_V2_MSG_ASST =
      "SELECT s.id, COALESCE(s.directory, ''), "
      "  COALESCE(m.time_updated, m.time_created, s.time_updated, s.time_created, 0), "
      "  COALESCE(json_extract(je.value, '$.text'), '') "
      "FROM session_message m "
      "JOIN session_v2 s ON s.id = m.session_id "
      "JOIN json_each(m.data, '$.content') je "
      "WHERE s.parent_id IS NULL AND s.time_archived IS NULL "
      "  AND m.type = 'assistant' AND json_valid(m.data) "
      "  AND json_type(m.data, '$.content') = 'array' "
      "  AND json_extract(je.value, '$.type') = 'text' "
      "  AND length(COALESCE(json_extract(je.value, '$.text'), '')) >= 8";
    ok = run_export_query(db, SQL_V2_MSG_USER, &out) &&
         run_export_query(db, SQL_V2_MSG_ASST, &out);
  }

  // OpenCode v1 (`session` + `part`), skipping any session already migrated into `session_v2`.
  if (ok && has_v1_sess == 1 && has_v1_part == 1) {
    static const char *SQL_V1_ONLY =
      "SELECT s.id, COALESCE(s.directory, ''), "
      "  COALESCE(p.time_updated, p.time_created, s.time_updated, s.time_created, 0), "
      "  COALESCE(json_extract(p.data, '$.text'), '') "
      "FROM part p "
      "JOIN session s ON s.id = p.session_id "
      "WHERE s.parent_id IS NULL AND s.time_archived IS NULL "
      "  AND json_valid(p.data) AND json_extract(p.data, '$.type') = 'text' "
      "  AND length(COALESCE(json_extract(p.data, '$.text'), '')) >= 8";
    static const char *SQL_V1_DEDUP =
      "SELECT s.id, COALESCE(s.directory, ''), "
      "  COALESCE(p.time_updated, p.time_created, s.time_updated, s.time_created, 0), "
      "  COALESCE(json_extract(p.data, '$.text'), '') "
      "FROM part p "
      "JOIN session s ON s.id = p.session_id "
      "WHERE s.parent_id IS NULL AND s.time_archived IS NULL "
      "  AND NOT EXISTS (SELECT 1 FROM session_v2 v WHERE v.id = s.id) "
      "  AND json_valid(p.data) AND json_extract(p.data, '$.type') = 'text' "
      "  AND length(COALESCE(json_extract(p.data, '$.text'), '')) >= 8";
    ok = run_export_query(db, has_v2_sess == 1 ? SQL_V1_DEDUP : SQL_V1_ONLY, &out);
  }

  sqlite3_exec(db, ok ? "COMMIT;" : "ROLLBACK;", NULL, NULL, NULL);
  sqlite3_close(db);

  if (!ok) return -1;
  if (out.overflow) {
    if (out.len > (uint64_t)INT64_MAX) return -1;
    return -(int64_t)out.len;
  }
  return (int64_t)out.len;
}
