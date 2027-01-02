#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
DICT-MULTI-AUDIT-001 — fixture benchmark (THƯ-61).

Chỉ dùng DỮ LIỆU TỰ TẠO (pseudo-words sinh bằng PRNG hạt giống cố định),
không chứa dữ liệu cá nhân hay dữ liệu bên thứ ba. File .db sinh ra nằm ở
thư mục tạm do người chạy chọn — KHÔNG commit vào Git.

Mục đích: chứng minh (bằng SQLite thật trên máy chạy script, KHÔNG phải
điện thoại):
  1. EXPLAIN QUERY PLAN của schema `dict_entries` hiện tại của In4Up và của
     schema mẫu owner `entries(id, word, word_lower, lemma, ipa, pos,
     meaning, example, source, lang)`;
  2. thời gian import + tra (exact / prefix / lemma) ở các cỡ N khác nhau;
  3. hành vi Unicode của COLLATE NOCASE (ASCII-only) và NFC/NFD;
  4. kích thước staging khi import theo đúng mô hình build-side + promote
     của `DictionaryService._indexAndRegister/_promoteBuiltIndex`.

Cách chạy:
  python3 bench_dict_fixture.py plan --dir /tmp/dictbench
  python3 bench_dict_fixture.py unicode --dir /tmp/dictbench
  python3 bench_dict_fixture.py bench --dir /tmp/dictbench --n 100000
  python3 bench_dict_fixture.py staging --dir /tmp/dictbench --n 50000
"""
import argparse
import os
import platform
import random
import resource
import shutil
import sqlite3
import statistics
import sys
import time
import unicodedata

# ── Sinh dữ liệu giả (deterministic) ──────────────────────────────────────────

SYL_A = "bcdghklmprstv"
SYL_V = "aeiou"

def pseudo_word(rng):
    """Pseudo-word ASCII 3–7 ký tự; không phải từ tiếng Anh/Việt thật."""
    n = rng.randint(2, 3)
    parts = []
    for _ in range(n):
        parts.append(rng.choice(SYL_A))
        parts.append(rng.choice(SYL_V))
    w = "".join(parts)
    if len(w) > 7:
        w = w[:7]
    return w

def filler(rng, lo=40, hi=90):
    return " ".join(pseudo_word(rng) for _ in range(rng.randint(2, 4)))[:rng.randint(lo, hi)]

def build_rows(rng, n, dict_ids=("d1", "d2")):
    """Sinh n dòng (word, definition, phonetic, pos, dict_id) giả lập entry."""
    rows = []
    for _ in range(n):
        w = pseudo_word(rng)
        rows.append((
            w,
            filler(rng),
            "/%s/" % pseudo_word(rng) if rng.random() < 0.5 else None,
            rng.choice(["n", "v", "adj", None]),
            rng.choice(dict_ids),
        ))
    return rows


# ── Schema hiện tại của app (dict_db_service.dart createDb) ───────────────────

APP_SCHEMA = """
CREATE TABLE dict_entries (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  headword TEXT NOT NULL,
  definition TEXT NOT NULL,
  phonetic TEXT,
  audio_path TEXT,
  part_of_speech TEXT,
  dict_id TEXT NOT NULL
);
CREATE INDEX idx_headword ON dict_entries(headword COLLATE NOCASE);
CREATE INDEX idx_dict_id ON dict_entries(dict_id);
"""

APP_LOOKUP_EXACT = ("SELECT id, headword, definition, phonetic, audio_path, "
                    "part_of_speech, dict_id FROM dict_entries "
                    "WHERE headword = ? COLLATE NOCASE ORDER BY id ASC LIMIT 11")
APP_LOOKUP_PREFIX = ("SELECT id, headword, definition, phonetic, audio_path, "
                     "part_of_speech, dict_id FROM dict_entries "
                     "WHERE headword LIKE ? COLLATE NOCASE LIMIT 12")

# ── Schema MẪU owner (chỉ là MẪU so sánh, không phải schema bắt buộc) ─────────

OWNER_SCHEMA = """
CREATE TABLE entries (
  id INTEGER PRIMARY KEY,
  word TEXT,
  word_lower TEXT,
  lemma TEXT,
  ipa TEXT,
  pos TEXT,
  meaning TEXT,
  example TEXT,
  source TEXT,
  lang TEXT
);
CREATE INDEX idx_entries_word_lang ON entries(word_lower, lang);
CREATE INDEX idx_entries_lemma_lang ON entries(lemma, lang);
"""

OWNER_LOOKUP_EXACT = ("SELECT * FROM entries WHERE word_lower = ? AND lang = ? LIMIT 11")
OWNER_LOOKUP_LEMMA = ("SELECT * FROM entries WHERE lemma = ? AND lang = ? LIMIT 11")


def env_line():
    cpu = ""
    try:
        with open("/proc/cpuinfo", "r", encoding="utf-8") as f:
            for line in f:
                if line.startswith("model name"):
                    cpu = line.split(":", 1)[1].strip()
                    break
    except OSError:
        pass
    return ("OS=%s %s | Python %s | SQLite %s | CPU=%s" %
            (platform.system(), platform.release(), platform.python_version(),
             sqlite3.sqlite_version, cpu or "?"))


def rss_kb():
    return resource.getrusage(resource.RUSAGE_SELF).ru_maxrss  # Linux: KB


# ── plan ──────────────────────────────────────────────────────────────────────

def cmd_plan(args):
    db = os.path.join(args.dir, "plan_fixture.db")
    con = sqlite3.connect(db)
    con.executescript(APP_SCHEMA)
    con.executescript(OWNER_SCHEMA)
    con.commit()

    probes = [
        ("APP exact (= COLLATE NOCASE ORDER BY id LIMIT 11)",
         APP_LOOKUP_EXACT, ("kavo",)),
        ("APP prefix (LIKE 'kav%' COLLATE NOCASE LIMIT 12)",
         APP_LOOKUP_PREFIX, ("kav%",)),
        ("OWNER exact (word_lower = ? AND lang = ? LIMIT 11)",
         OWNER_LOOKUP_EXACT, ("kavo", "en")),
        ("OWNER lemma (lemma = ? AND lang = ? LIMIT 11)",
         OWNER_LOOKUP_LEMMA, ("kavo", "en")),
    ]
    print("ENV", env_line())
    for label, sql, params in probes:
        print("PLAN |", label)
        for row in con.execute("EXPLAIN QUERY PLAN " + sql, params):
            print("  |", " | ".join(str(x) for x in row))
    con.close()


# ── unicode ───────────────────────────────────────────────────────────────────

def cmd_unicode(args):
    db = os.path.join(args.dir, "unicode_fixture.db")
    if os.path.exists(db):
        os.remove(db)
    con = sqlite3.connect(db)
    con.executescript(APP_SCHEMA)
    # Thêm cột word_lower chuẩn hoá NFC — mô phỏng hướng schema mẫu owner.
    con.execute("ALTER TABLE dict_entries ADD COLUMN word_lower TEXT")
    con.execute("CREATE INDEX idx_word_lower ON dict_entries(word_lower)")

    nfc = unicodedata.normalize("NFC", "pāḷi đà nhật")
    con.executemany(
        "INSERT INTO dict_entries (headword, definition, dict_id, word_lower) VALUES (?,?,?,?)",
        [
            (unicodedata.normalize("NFC", "Đà"), "demo", "d1",
             unicodedata.normalize("NFC", "đà")),
            (unicodedata.normalize("NFC", "pāḷi"), "demo", "d1",
             unicodedata.normalize("NFC", "pāḷi")),
            (unicodedata.normalize("NFC", "Ésprit"), "demo", "d1",
             unicodedata.normalize("NFC", "esprit")),
        ],
    )
    con.commit()

    nfd = unicodedata.normalize("NFD", "pāḷi đà nhật")

    def count(label, sql, params):
        rows = list(con.execute(sql, params))
        print("UNICODE | %-58s -> %d dòng" % (label, len(rows)))
        return rows

    print("ENV", env_line())
    print("LƯU Ý: COLLATE NOCASE của SQLite chỉ gập hoa/thường ASCII "
          "(tài liệu SQLite 'NOACCENT/NOcase — case folding áp cho ASCII').")
    # 1. NOCASE ASCII-only
    count("lưu 'Đà', tra 'Đà' (= COLLATE NOCASE)",
          "SELECT * FROM dict_entries WHERE headword = ? COLLATE NOCASE", ("Đà",))
    count("lưu 'Đà', tra 'đà' (= COLLATE NOCASE)  [kỳ vọng 0]",
          "SELECT * FROM dict_entries WHERE headword = ? COLLATE NOCASE", ("đà",))
    count("lưu 'Ésprit', tra 'esprit' (= COLLATE NOCASE) [kỳ vọng 0]",
          "SELECT * FROM dict_entries WHERE headword = ? COLLATE NOCASE", ("esprit",))
    # 2. NFC/NFD
    count("lưu NFC 'pāḷi', tra NFC 'pāḷi' (= COLLATE BINARY)",
          "SELECT * FROM dict_entries WHERE headword = ?", (nfc.split()[0],))
    count("lưu NFC 'pāḷi', tra NFD 'pāḷi' (= COLLATE BINARY) [kỳ vọng 0]",
          "SELECT * FROM dict_entries WHERE headword = ?", (nfd.split()[0],))
    count("lưu NFC 'pāḷi', tra NFD 'pāḷi' (= COLLATE NOCASE) [kỳ vọng 0]",
          "SELECT * FROM dict_entries WHERE headword = ? COLLATE NOCASE", (nfd.split()[0],))
    # 3. word_lower chuẩn hoá NFC + tra đã chuẩn hoá
    q = unicodedata.normalize("NFC", "đà")
    count("lưu word_lower NFC 'đà', tra NFC 'đà' (BINARY) [kỳ vọng 1]",
          "SELECT * FROM dict_entries WHERE word_lower = ?", (q,))
    # 4. LIKE prefix với dấu
    count("LIKE 'đà%' COLLATE NOCASE trên 'Đà' [kỳ vọng 0]",
          "SELECT * FROM dict_entries WHERE headword LIKE ? COLLATE NOCASE", ("đà%",))
    count("LIKE 'Đà%' COLLATE NOCASE trên 'Đà' [kỳ vọng 1]",
          "SELECT * FROM dict_entries WHERE headword LIKE ? COLLATE NOCASE", ("Đà%",))
    con.close()


# ── bench ─────────────────────────────────────────────────────────────────────

def make_db(path, schema, rows_iter, label):
    if os.path.exists(path):
        os.remove(path)
    t0 = time.perf_counter()
    con = sqlite3.connect(path)
    con.execute("PRAGMA journal_mode=WAL")
    con.execute("PRAGMA synchronous=NORMAL")
    con.executescript(schema)
    con.commit()
    batch = 2000
    buf = []
    inserted = 0
    for row in rows_iter:
        buf.append(row)
        if len(buf) >= batch:
            con.executemany(INSERT_APP if "dict_entries" in schema else INSERT_OWNER, buf)
            inserted += len(buf)
            buf.clear()
            con.commit()
    if buf:
        con.executemany(INSERT_APP if "dict_entries" in schema else INSERT_OWNER, buf)
        inserted += len(buf)
        con.commit()
    t = time.perf_counter() - t0
    size = os.path.getsize(path) + (os.path.getsize(path + "-wal") if os.path.exists(path + "-wal") else 0)
    print("BENCH | %-10s import %8d dòng trong %7.2fs | file %.1f MB (gồm WAL tạm thời) | %s"
          % (label, inserted, t, size / 1e6, label))
    con.close()
    return t


INSERT_APP = ("INSERT INTO dict_entries (headword, definition, phonetic, "
              "audio_path, part_of_speech, dict_id) VALUES (?,?,?,?,?,?)")
INSERT_OWNER = ("INSERT INTO entries (word, word_lower, lemma, ipa, pos, "
                "meaning, example, source, lang) VALUES (?,?,?,?,?,?,?,?,?)")


def timed(con, sql, probes, repeats):
    samples = []
    for w in probes:
        for _ in range(repeats):
            t0 = time.perf_counter()
            list(con.execute(sql, (w,) if not isinstance(w, tuple) else w))
            samples.append((time.perf_counter() - t0) * 1000.0)
    samples.sort()
    p50 = samples[len(samples) // 2]
    p95 = samples[int(len(samples) * 0.95) - 1]
    return p50, p95, samples[-1], len(samples)


def cmd_bench(args):
    n = args.n
    rng = random.Random(42)
    print("ENV", env_line())
    print("BENCH | N=%d | PRNG seed 42 | dữ liệu tự tạo (pseudo-words)" % n)

    rows = build_rows(rng, n)
    # 15% dạng biến hình (thêm s/ed/ing) cho mẫu owner có lemma khác word.
    owner_rows = []
    for w, d, ph, pos, did in rows[: int(n * 0.8)]:
        owner_rows.append((w, w, w, ph, pos, d, d, did, "en"))
    for w, d, ph, pos, did in rows[int(n * 0.8):]:
        owner_rows.append((w, w.lower(), w, ph, pos, d, d, did, "vi"))
    inflected = []
    for w, d, ph, pos, did in rows[: int(n * 0.2)]:
        inf = w + rng.choice(["s", "ed", "ing"])
        owner_rows.append((inf, inf, w, ph, pos, d, d, did, "en"))

    app_db = os.path.join(args.dir, "app_%d.db" % n)
    own_db = os.path.join(args.dir, "owner_%d.db" % n)
    make_db(app_db, APP_SCHEMA, ((w, d, ph, None, pos, did) for w, d, ph, pos, did in rows), "APP")
    make_db(own_db, OWNER_SCHEMA, owner_rows, "OWNER")

    app_words = [r[0] for r in rng.sample(rows, min(150, len(rows)))]
    app_prefixes = [w[:3] for w in app_words[:60]]
    con = sqlite3.connect(app_db)
    p50, p95, mx, cnt = timed(con, APP_LOOKUP_EXACT, app_words, 3)
    print("BENCH | APP exact        | p50 %8.3f ms | p95 %8.3f ms | max %8.3f ms | %d lần" % (p50, p95, mx, cnt))
    p50, p95, mx, cnt = timed(con, APP_LOOKUP_PREFIX, app_prefixes, 3)
    print("BENCH | APP prefix        | p50 %8.3f ms | p95 %8.3f ms | max %8.3f ms | %d lần" % (p50, p95, mx, cnt))
    con.close()

    con = sqlite3.connect(own_db)
    words = [(r[1], "en") for r in rng.sample(owner_rows, min(150, len(owner_rows)))]
    p50, p95, mx, cnt = timed(con, OWNER_LOOKUP_EXACT, words, 3)
    print("BENCH | OWNER exact       | p50 %8.3f ms | p95 %8.3f ms | max %8.3f ms | %d lần" % (p50, p95, mx, cnt))
    lemmas = [(r[2], "en") for r in rng.sample(owner_rows, min(100, len(owner_rows)))]
    p50, p95, mx, cnt = timed(con, OWNER_LOOKUP_LEMMA, lemmas, 3)
    print("BENCH | OWNER lemma       | p50 %8.3f ms | p95 %8.3f ms | max %8.3f ms | %d lần" % (p50, p95, mx, cnt))
    con.close()
    del owner_rows
    print("BENCH | peak RSS (cả process, gồm mọi bước): %.1f MB" % (rss_kb() / 1024.0))
    if not args.keep:
        os.remove(app_db)
        os.remove(own_db)


# ── staging (mô hình _indexAndRegister → _promoteBuiltIndex) ──────────────────

def cmd_staging(args):
    n = args.n
    rng = random.Random(42)
    print("ENV", env_line())
    base = args.dir
    old_db = os.path.join(base, "staging_current.dict.sqlite")
    new_db = old_db + ".rebuilding-%d" % int(time.time())
    backup = old_db + ".previous-%d" % int(time.time())

    rows = build_rows(rng, n)
    make_db(old_db, APP_SCHEMA, ((w, d, ph, None, pos, did) for w, d, ph, pos, did in rows[:n]), "OLD")

    def size(p):
        total = os.path.getsize(p) if os.path.exists(p) else 0
        for suffix in ("-wal", "-shm"):
            if os.path.exists(p + suffix):
                total += os.path.getsize(p + suffix)
        return total

    s_old = size(old_db)
    print("STAGE | hiện trạng: index đang dùng %.1f MB" % (s_old / 1e6))

    # 1. build side-by-side (app vẫn tra trên bản cũ trong lúc build)
    rows_new = build_rows(rng, int(n * 1.1))
    make_db(new_db, APP_SCHEMA, ((w, d, ph, None, pos, did) for w, d, ph, pos, did in rows_new), "NEW")
    s_new = size(new_db)
    print("STAGE | đang build: đỉnh đĩa = cũ + mới = %.1f MB (cũ %.1f + mới %.1f)"
          % ((s_old + s_new) / 1e6, s_old / 1e6, s_new / 1e6))

    # 2. rename cũ → .previous, mới → chính thức (như _promoteBuiltIndex)
    os.rename(old_db, backup)
    os.rename(new_db, old_db)
    s_backup = size(backup)
    print("STAGE | sau rename: index mới %.1f MB + backup %.1f MB (đỉnh %.1f MB)"
          % (s_new / 1e6, s_backup / 1e6, (s_new + s_backup) / 1e6))

    # 3. xoá backup (best-effort trong app)
    os.remove(backup)
    print("STAGE | sau dọn backup: còn lại %.1f MB" % (size(old_db) / 1e6))
    os.remove(old_db)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("mode", choices=["plan", "unicode", "bench", "staging"])
    ap.add_argument("--dir", required=True)
    ap.add_argument("--n", type=int, default=100000)
    ap.add_argument("--keep", action="store_true")
    args = ap.parse_args()
    os.makedirs(args.dir, exist_ok=True)
    {"plan": cmd_plan, "unicode": cmd_unicode,
     "bench": cmd_bench, "staging": cmd_staging}[args.mode](args)


if __name__ == "__main__":
    main()
