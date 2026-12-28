// Read-only libsqlite3 bridge for OpenCode and Kilo sessions (v1 and v2 schemas).
// Compiled and linked by Blood's native FFI (`Package.ffi`).
#include <sqlite3.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

#define MAX_TEXT 66000 // a little over MAX_BODY_LEN, since cleaning shortens the text

typedef struct {
  uint8_t *buf;
  uint64_t cap, len; // `len` keeps counting past `cap`, giving the size a retry needs
} OutBuf;

static void put(OutBuf *o, const void *data, uint64_t n) {
  if (n > 0 && o->len + n <= o->cap) memcpy(o->buf + o->len, data, n);
  o->len += n;
}

static void put_str(OutBuf *o, const char *s, uint32_t n) {
  put(o, &n, sizeof n);
  put(o, s, n);
}

// 1 if the table exists, 0 if absent, -1 on error (busy or corrupt).
static int has_table(sqlite3 *db, const char *name) {
  sqlite3_stmt *st = NULL;
  if (sqlite3_prepare_v2(db, "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?1", -1, &st, NULL) != SQLITE_OK) return -1;
  sqlite3_bind_text(st, 1, name, -1, SQLITE_STATIC);
  int rc = sqlite3_step(st);
  sqlite3_finalize(st);
  return rc == SQLITE_ROW ? 1 : rc == SQLITE_DONE ? 0 : -1;
}

// Text turns of top-level, unarchived sessions. `x` is the row holding the turn, `s` its session.
#define TURNS(FROM, ROLE, TEXT, WHERE)                                                          \
  "SELECT s.id, COALESCE(s.directory, ''),"                                               \
  " COALESCE(x.time_updated, x.time_created, s.time_updated, s.time_created, 0), " ROLE ", " TEXT   \
  " FROM " FROM " WHERE s.parent_id IS NULL AND s.time_archived IS NULL"                  \
  " AND json_valid(x.data) AND " WHERE " AND length(" TEXT ") >= 8"

#define DATA_TEXT "json_extract(x.data, '$.text')"
#define ITEM_TEXT "json_extract(item.value, '$.text')"
#define V1_PARTS "part x JOIN session s ON s.id = x.session_id"
#define V1_ROLE "(SELECT json_extract(m.data, '$.role') FROM message m WHERE m.id = x.message_id)"
#define V2_PART_ROLE "(SELECT m.type FROM session_message m WHERE m.id = x.message_id)"
#define V1_TEXT "json_extract(x.data, '$.type') = 'text'"

// True only when the query runs to completion.
static bool export_turns(sqlite3 *db, OutBuf *out, const char *sql) {
  sqlite3_stmt *st = NULL;
  if (sqlite3_prepare_v2(db, sql, -1, &st, NULL) != SQLITE_OK) return false;
  int rc;
  while ((rc = sqlite3_step(st)) == SQLITE_ROW) {
    const char *id = (const char *)sqlite3_column_text(st, 0);
    const char *dir = (const char *)sqlite3_column_text(st, 1);
    int64_t ts = sqlite3_column_int64(st, 2);
    const char *role = (const char *)sqlite3_column_text(st, 3);
    const char *text = (const char *)sqlite3_column_text(st, 4);
    if (!id || !*id || !dir || !text) continue;
    if (ts > 10000000000LL) ts /= 1000; // milliseconds

    int n = sqlite3_column_bytes(st, 4);
    if (n > MAX_TEXT) {
      n = MAX_TEXT;
      while (n > 0 && ((unsigned char)text[n] & 0xC0) == 0x80) n--; // UTF-8 boundary
    }
    put_str(out, id, (uint32_t)sqlite3_column_bytes(st, 0));
    put_str(out, dir, (uint32_t)sqlite3_column_bytes(st, 1));
    put(out, &ts, sizeof ts);
    put_str(out, role, role ? (uint32_t)sqlite3_column_bytes(st, 3) : 0);
    put_str(out, text, (uint32_t)n);
  }
  sqlite3_finalize(st);
  return rc == SQLITE_DONE;
}

static bool export_all(sqlite3 *db, OutBuf *out) {
  int v2 = has_table(db, "session_v2"), v2_parts = has_table(db, "session_part"),
      v2_messages = has_table(db, "session_message"), v1 = has_table(db, "session"),
      v1_parts = has_table(db, "part");
  if (v2 < 0 || v2_parts < 0 || v2_messages < 0 || v1 < 0 || v1_parts < 0) return false;

  bool ok = true;
  if (v2 && v2_parts) {
    ok = export_turns(db, out, TURNS("session_part x JOIN session_v2 s ON s.id = x.session_id", V2_PART_ROLE, DATA_TEXT, "x.type = 'text'"));
  }
  if (ok && v2 && v2_messages) {
    ok = export_turns(db, out, TURNS("session_message x JOIN session_v2 s ON s.id = x.session_id", "x.type", DATA_TEXT, "x.type = 'user'")) &&
         export_turns(db, out, TURNS("session_message x JOIN session_v2 s ON s.id = x.session_id JOIN json_each(x.data, '$.content') item", "x.type", ITEM_TEXT,
             "x.type = 'assistant' AND json_type(x.data, '$.content') = 'array' AND json_extract(item.value, '$.type') = 'text'"));
  }
  if (ok && v1 && v1_parts) { // skip sessions already migrated to v2
    ok = export_turns(db, out, v2 ? TURNS(V1_PARTS, V1_ROLE, DATA_TEXT, V1_TEXT " AND NOT EXISTS (SELECT 1 FROM session_v2 v WHERE v.id = s.id)")
                                  : TURNS(V1_PARTS, V1_ROLE, DATA_TEXT, V1_TEXT));
  }
  return ok;
}

// Write every text turn into `out` as length-prefixed little-endian records, from one read
// transaction. Returns the bytes written, `-needed` when `out` is too small, or -1 on any
// open, lock, or read failure (which the caller must not cache as empty).
int64_t recall_sqlite_export_opencode(const uint8_t *path, uint64_t path_len, uint8_t *out, uint64_t cap) {
  char name[4097];
  if (path_len == 0 || path_len >= sizeof name) return -1;
  snprintf(name, sizeof name, "%.*s", (int)path_len, (const char *)path);

  sqlite3 *db = NULL;
  OutBuf buf = {.buf = out, .cap = cap};
  bool ok = sqlite3_open_v2(name, &db, SQLITE_OPEN_READONLY, NULL) == SQLITE_OK &&
            sqlite3_busy_timeout(db, 150) == SQLITE_OK &&
            sqlite3_exec(db, "BEGIN", NULL, NULL, NULL) == SQLITE_OK && export_all(db, &buf);
  sqlite3_close(db);
  if (!ok) return -1;
  return buf.len > cap ? -(int64_t)buf.len : (int64_t)buf.len;
}
