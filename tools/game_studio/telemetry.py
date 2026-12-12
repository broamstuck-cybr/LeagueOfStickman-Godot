#!/usr/bin/env python3
"""Local SQLite telemetry, Langfuse Cloud sync, Obsidian reports, and local web viewer."""

from __future__ import annotations

import base64
import html
import json
import os
import sqlite3
import urllib.error
import urllib.request
import uuid
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple


SCHEMA_SQL = """
CREATE TABLE IF NOT EXISTS runs (
    id TEXT PRIMARY KEY,
    ts_utc TEXT NOT NULL,
    day_utc TEXT NOT NULL,
    start_ts_utc TEXT NOT NULL,
    end_ts_utc TEXT NOT NULL,
    task_name TEXT NOT NULL,
    role TEXT NOT NULL,
    requested_model TEXT NOT NULL,
    resolved_model TEXT NOT NULL,
    provider TEXT NOT NULL,
    fallback_used INTEGER NOT NULL DEFAULT 0,
    prompt_preview TEXT NOT NULL DEFAULT '',
    response_preview TEXT NOT NULL DEFAULT '',
    prompt_chars INTEGER NOT NULL DEFAULT 0,
    response_chars INTEGER NOT NULL DEFAULT 0,
    est_input_tokens INTEGER NOT NULL DEFAULT 0,
    est_output_tokens INTEGER NOT NULL DEFAULT 0,
    duration_ms INTEGER NOT NULL DEFAULT 0,
    status TEXT NOT NULL,
    exit_code INTEGER NOT NULL DEFAULT 0,
    error_note TEXT NOT NULL DEFAULT '',
    langfuse_synced INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_runs_day ON runs(day_utc);
CREATE INDEX IF NOT EXISTS idx_runs_sync ON runs(langfuse_synced);
"""


def get_repo_root() -> Path:
    return Path(__file__).resolve().parents[2]


def load_env(repo_root: Optional[Path] = None) -> Dict[str, str]:
    root = repo_root or get_repo_root()
    env: Dict[str, str] = {}
    env_file = root / ".env"
    if env_file.is_file():
        for raw_line in env_file.read_text(encoding="utf-8", errors="ignore").splitlines():
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, val = line.split("=", 1)
            key = key.strip()
            val = val.strip()
            if (val.startswith('"') and val.endswith('"')) or (val.startswith("'") and val.endswith("'")):
                val = val[1:-1]
            env[key] = val
    for k, v in os.environ.items():
        if v:
            env[k] = v
    return env


def load_config(repo_root: Optional[Path] = None) -> Dict[str, Any]:
    root = repo_root or get_repo_root()
    cfg_path = root / "tools" / "game_studio" / "config.json"
    return json.loads(cfg_path.read_text(encoding="utf-8"))


def get_telemetry_dir(repo_root: Optional[Path] = None) -> Path:
    root = repo_root or get_repo_root()
    tdir = root / ".studio" / "telemetry"
    tdir.mkdir(parents=True, exist_ok=True)
    return tdir


def get_db_path(repo_root: Optional[Path] = None) -> Path:
    return get_telemetry_dir(repo_root) / "telemetry.sqlite"


def init_db(db_path: Path) -> sqlite3.Connection:
    db_path.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(db_path))
    conn.row_factory = sqlite3.Row
    conn.executescript(SCHEMA_SQL)
    return conn


def utc_now_iso() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def utc_today_str() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d")


def langfuse_configured(env: Dict[str, str]) -> bool:
    return bool(env.get("LANGFUSE_PUBLIC_KEY", "").strip() and env.get("LANGFUSE_SECRET_KEY", "").strip())


def colab_configured(env: Dict[str, str]) -> bool:
    return bool(env.get("COLAB_LLM_BASE_URL", "").strip())


def send_to_langfuse(run_record: Dict[str, Any], env: Dict[str, str]) -> Tuple[bool, str]:
    if not langfuse_configured(env):
        return False, "Langfuse keys not set"

    host = (env.get("LANGFUSE_HOST") or "https://cloud.langfuse.com").rstrip("/")
    pub = env["LANGFUSE_PUBLIC_KEY"].strip()
    sec = env["LANGFUSE_SECRET_KEY"].strip()
    token = base64.b64encode(f"{pub}:{sec}".encode("utf-8")).decode("ascii")

    trace_id = run_record["id"]
    gen_id = str(uuid.uuid4())
    total_tok = int(run_record["est_input_tokens"]) + int(run_record["est_output_tokens"])
    level = "ERROR" if run_record["status"] != "OK" else "DEFAULT"

    payload = {
        "batch": [
            {
                "id": str(uuid.uuid4()),
                "type": "trace-create",
                "timestamp": run_record["end_ts_utc"],
                "body": {
                    "id": trace_id,
                    "timestamp": run_record["start_ts_utc"],
                    "name": f"game-studio:{run_record['task_name']}",
                    "userId": "solo-director",
                    "tags": [
                        "los-game-studio",
                        run_record["role"],
                        run_record["provider"],
                    ],
                    "metadata": {
                        "task": run_record["task_name"],
                        "requested_model": run_record["requested_model"],
                        "resolved_model": run_record["resolved_model"],
                        "fallback_used": bool(run_record["fallback_used"]),
                        "status": run_record["status"],
                        "duration_ms": int(run_record["duration_ms"]),
                    },
                    "input": run_record["prompt_preview"],
                    "output": run_record["response_preview"],
                },
            },
            {
                "id": str(uuid.uuid4()),
                "type": "generation-create",
                "timestamp": run_record["end_ts_utc"],
                "body": {
                    "id": gen_id,
                    "traceId": trace_id,
                    "name": run_record["resolved_model"],
                    "startTime": run_record["start_ts_utc"],
                    "endTime": run_record["end_ts_utc"],
                    "model": run_record["resolved_model"],
                    "input": run_record["prompt_preview"],
                    "output": run_record["response_preview"],
                    "usageDetails": {
                        "input": int(run_record["est_input_tokens"]),
                        "output": int(run_record["est_output_tokens"]),
                        "total": total_tok,
                    },
                    "level": level,
                    "statusMessage": run_record["error_note"][:200] if run_record["error_note"] else None,
                },
            },
        ]
    }

    req = urllib.request.Request(
        f"{host}/api/public/ingestion",
        data=json.dumps(payload).encode("utf-8"),
        headers={
            "Authorization": f"Basic {token}",
            "Content-Type": "application/json",
            "User-Agent": "los-game-studio/1.0",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=12) as resp:
            status_code = resp.getcode()
            raw = resp.read().decode("utf-8", errors="ignore")
            if status_code not in (200, 201, 207):
                return False, f"HTTP {status_code}"
            if raw:
                try:
                    parsed = json.loads(raw)
                    errs = parsed.get("errors") or []
                    if errs:
                        return False, str(errs[0])[:180]
                except json.JSONDecodeError:
                    pass
            return True, "synced"
    except urllib.error.HTTPError as exc:
        return False, f"HTTP {exc.code}: {str(exc.reason)[:120]}"
    except Exception as exc:
        return False, str(exc)[:160]


def sync_pending_langfuse(db_path: Path, env: Dict[str, str]) -> Tuple[int, int, str]:
    if not langfuse_configured(env):
        return 0, 0, "Langfuse keys not configured in .env"
    conn = init_db(db_path)
    try:
        rows = conn.execute("SELECT * FROM runs WHERE langfuse_synced = 0 ORDER BY ts_utc ASC LIMIT 100").fetchall()
        synced = 0
        failed = 0
        last_err = ""
        for row in rows:
            rec = dict(row)
            ok, msg = send_to_langfuse(rec, env)
            if ok:
                conn.execute("UPDATE runs SET langfuse_synced = 1 WHERE id = ?", (rec["id"],))
                synced += 1
            else:
                failed += 1
                last_err = msg
        conn.commit()
        return synced, failed, last_err
    finally:
        conn.close()


def send_langfuse_health_ping(env: Dict[str, str]) -> Tuple[bool, str]:
    now = utc_now_iso()
    sample = {
        "id": str(uuid.uuid4()),
        "start_ts_utc": now,
        "end_ts_utc": now,
        "task_name": "langfuse-health-check",
        "role": "system",
        "provider": "studio-check",
        "requested_model": "studio-check",
        "resolved_model": "studio-check",
        "fallback_used": 0,
        "prompt_preview": "Health ping from League of Stickman FM Game Studio",
        "response_preview": "LANGFUSE_OK",
        "est_input_tokens": 10,
        "est_output_tokens": 4,
        "duration_ms": 1,
        "status": "OK",
        "error_note": "",
    }
    return send_to_langfuse(sample, env)


def record_run(
    *,
    task_name: str,
    role: str,
    requested_model: str,
    resolved_model: str,
    provider: str,
    fallback_used: bool,
    prompt_text: str,
    response_text: str,
    est_input_tokens: int,
    est_output_tokens: int,
    duration_ms: int,
    status: str,
    exit_code: int,
    error_note: str = "",
    start_ts_utc: Optional[str] = None,
    end_ts_utc: Optional[str] = None,
    repo_root: Optional[Path] = None,
) -> Dict[str, Any]:
    root = repo_root or get_repo_root()
    env = load_env(root)
    config = load_config(root)
    db_path = get_db_path(root)

    end_iso = end_ts_utc or utc_now_iso()
    start_iso = start_ts_utc or end_iso
    day_str = end_iso[:10]

    rec: Dict[str, Any] = {
        "id": str(uuid.uuid4()),
        "ts_utc": end_iso,
        "day_utc": day_str,
        "start_ts_utc": start_iso,
        "end_ts_utc": end_iso,
        "task_name": task_name,
        "role": role,
        "requested_model": requested_model,
        "resolved_model": resolved_model,
        "provider": provider,
        "fallback_used": 1 if fallback_used else 0,
        "prompt_preview": prompt_text[:500],
        "response_preview": response_text[:800],
        "prompt_chars": len(prompt_text),
        "response_chars": len(response_text),
        "est_input_tokens": max(0, int(est_input_tokens)),
        "est_output_tokens": max(0, int(est_output_tokens)),
        "duration_ms": max(0, int(duration_ms)),
        "status": status,
        "exit_code": int(exit_code),
        "error_note": error_note[:300],
        "langfuse_synced": 0,
    }

    if langfuse_configured(env):
        ok, _ = send_to_langfuse(rec, env)
        if ok:
            rec["langfuse_synced"] = 1

    conn = init_db(db_path)
    try:
        conn.execute(
            """
            INSERT INTO runs (
                id, ts_utc, day_utc, start_ts_utc, end_ts_utc, task_name, role,
                requested_model, resolved_model, provider, fallback_used,
                prompt_preview, response_preview, prompt_chars, response_chars,
                est_input_tokens, est_output_tokens, duration_ms, status, exit_code,
                error_note, langfuse_synced
            ) VALUES (
                :id, :ts_utc, :day_utc, :start_ts_utc, :end_ts_utc, :task_name, :role,
                :requested_model, :resolved_model, :provider, :fallback_used,
                :prompt_preview, :response_preview, :prompt_chars, :response_chars,
                :est_input_tokens, :est_output_tokens, :duration_ms, :status, :exit_code,
                :error_note, :langfuse_synced
            )
            """,
            rec,
        )
        conn.commit()
    finally:
        conn.close()

    vault_dir = env.get("OBSIDIAN_VAULT_DIR", "").strip()
    if vault_dir and Path(vault_dir).is_dir():
        export_obsidian_report(db_path, Path(vault_dir), config, env, root)

    return rec


def get_today_usage(db_path: Path, day_str: Optional[str] = None) -> Dict[str, int]:
    day = day_str or utc_today_str()
    conn = init_db(db_path)
    try:
        row = conn.execute(
            """
            SELECT
                COUNT(*) AS calls,
                SUM(CASE WHEN LOWER(resolved_model) LIKE '%claude%' OR LOWER(requested_model) LIKE '%claude%' THEN 1 ELSE 0 END) AS claude_calls,
                SUM(est_input_tokens + est_output_tokens) AS est_tokens,
                SUM(CASE WHEN status IN ('FAIL', 'TIMEOUT') THEN 1 ELSE 0 END) AS errors
            FROM runs
            WHERE day_utc = ?
            """,
            (day,),
        ).fetchone()
        return {
            "calls": int(row["calls"] or 0),
            "claude_calls": int(row["claude_calls"] or 0),
            "est_tokens": int(row["est_tokens"] or 0),
            "errors": int(row["errors"] or 0),
        }
    finally:
        conn.close()


def _format_health_lines(repo_root: Path) -> List[str]:
    health_file = get_telemetry_dir(repo_root) / "model_health.json"
    if not health_file.is_file():
        return ["- Chưa chạy kiểm tra sức khỏe model (`python3 tools/game_studio/dispatch.py probe`)."]
    try:
        data = json.loads(health_file.read_text(encoding="utf-8"))
        lines = [f"- Lần kiểm tra gần nhất: `{data.get('checked_at', 'unknown')}`"]
        for item in data.get("models", []):
            lines.append(
                f"  - `{item.get('model_id')}` ({item.get('provider')}): **{item.get('status')}** — {item.get('latency_ms', 0)} ms"
            )
        return lines
    except Exception:
        return ["- Không đọc được tệp sức khỏe model."]


def export_obsidian_report(
    db_path: Path,
    vault_dir: Path,
    config: Dict[str, Any],
    env: Dict[str, str],
    repo_root: Optional[Path] = None,
) -> Path:
    root = repo_root or get_repo_root()
    report_dir = vault_dir / "06-Theo-Doi-Token-Langfuse"
    report_dir.mkdir(parents=True, exist_ok=True)
    report_path = report_dir / "Bao-Cao-Token-Hom-Nay.md"

    today = utc_today_str()
    usage = get_today_usage(db_path, today)
    budgets = config.get("budgets", {})
    calls_cap = int(budgets.get("daily_worker_calls_cap", 60))
    tok_cap = int(budgets.get("daily_est_tokens_cap", 300000))
    claude_cap = int(budgets.get("daily_claude_calls_cap", 2))

    conn = init_db(db_path)
    try:
        by_model = conn.execute(
            """
            SELECT
                resolved_model,
                COUNT(*) AS calls,
                SUM(CASE WHEN status = 'OK' THEN 1 ELSE 0 END) AS ok_calls,
                ROUND(AVG(duration_ms), 0) AS avg_ms,
                SUM(est_input_tokens + est_output_tokens) AS tokens
            FROM runs
            WHERE day_utc = ?
            GROUP BY resolved_model
            ORDER BY calls DESC
            """,
            (today,),
        ).fetchall()

        recent = conn.execute(
            """
            SELECT ts_utc, task_name, role, resolved_model, status, duration_ms,
                   (est_input_tokens + est_output_tokens) AS total_tok, langfuse_synced
            FROM runs
            ORDER BY ts_utc DESC
            LIMIT 15
            """
        ).fetchall()
    finally:
        conn.close()

    lf_status = (
        f"Đã nối tới `{env.get('LANGFUSE_HOST', 'https://cloud.langfuse.com')}`"
        if langfuse_configured(env)
        else "Chưa điền khóa (`LANGFUSE_PUBLIC_KEY` / `LANGFUSE_SECRET_KEY` trong `.env`)"
    )
    colab_status = (
        f"Sẵn sàng (`{env.get('COLAB_LLM_MODEL') or 'chưa đặt tên model'}`)"
        if colab_configured(env)
        else "Chưa bật (điền `COLAB_LLM_BASE_URL` trong `.env` khi nối Colab)"
    )
    muse_status = "Chưa kích hoạt (chạy `muse-pool login 1` hoặc `muse-pool set-key 1`)"
    try:
        from muse_runner import get_muse_readiness

        mst = get_muse_readiness(env)
        if mst.get("any_ready"):
            ready_slots = [a["slot"] for a in mst.get("accounts", []) if a.get("ready")]
            muse_status = f"Sẵn sàng (`{', '.join(ready_slots)}` · `muse-spark-1.3`)"
        elif mst.get("any_authenticated"):
            muse_status = "Đã nối tài khoản nhưng đang nghỉ hồi hạn mức (tự chuyển sang OpenCode/Colab)"
    except Exception:
        pass

    lines: List[str] = [
        "---",
        "tags: [telemetry, langfuse, budget]",
        f"updated: {utc_now_iso()}",
        "---",
        "# Báo Cáo Token & Hoạt Động Model Hôm Nay",
        "",
        "Tệp này tự động cập nhật sau mỗi lần gọi `tools/game_studio/dispatch.py`.",
        "",
        "## Tổng Quan Ngân Sách (UTC Hôm Nay: `" + today + "`)",
        "",
        "| Chỉ số | Đã dùng | Giới hạn ngày | Ghi chú |",
        "|---|---:|---:|---|",
        f"| Lượt gọi worker | {usage['calls']} | {calls_cap} | Còn {max(0, calls_cap - usage['calls'])} lượt |",
        f"| Lượng token ước tính | {usage['est_tokens']:,} | {tok_cap:,} | Tự ngắt khi chạm ngưỡng |",
        f"| Quỹ dự phòng Claude | {usage['claude_calls']} | {claude_cap} | Chỉ mở khi truyền `--allow-claude` |",
        f"| Lượt lỗi / timeout | {usage['errors']} | — | Tự chuyển sang model dự phòng |",
        "",
        "## Trạng Thái Kết Nối Bên Ngoài",
        f"- **Meta Muse Pool (2 tài khoản):** {muse_status}",
        f"- **Langfuse Cloud:** {lf_status}",
        f"- **Google Colab Remote:** {colab_status}",
        "- **Model bị khóa cứng:** `argon`, `carbon`",
        "",
        "## Thống Kê Theo Model (Hôm Nay)",
        "",
        "| Model | Số lượt | Thành công | Trung bình (ms) | Token ước tính |",
        "|---|---:|---:|---:|---:|",
    ]

    if by_model:
        for row in by_model:
            lines.append(
                f"| `{row['resolved_model']}` | {row['calls']} | {row['ok_calls']} | {int(row['avg_ms'] or 0)} | {int(row['tokens'] or 0):,} |"
            )
    else:
        lines.append("| *(chưa có lượt chạy hôm nay)* | 0 | 0 | 0 | 0 |")

    lines.extend([
        "",
        "## Sức Khỏe Model Gần Nhất",
        "",
        *_format_health_lines(root),
        "",
        "## 15 Lượt Chạy Gần Nhất",
        "",
        "| Thời gian (UTC) | Tác vụ | Vai | Model | Kết quả | Thời gian (ms) | Token | Langfuse |",
        "|---|---|---|---|---|---:|---:|---|",
    ])

    if recent:
        for row in recent:
            lf_mark = "Đã đồng bộ" if row["langfuse_synced"] else "Lưu máy"
            lines.append(
                f"| `{row['ts_utc'][:19]}` | `{row['task_name']}` | `{row['role']}` | `{row['resolved_model']}` | {row['status']} | {row['duration_ms']} | {row['total_tok']} | {lf_mark} |"
            )
    else:
        lines.append("| — | — | — | — | — | 0 | 0 | — |")

    lines.append("")
    report_path.write_text("\n".join(lines), encoding="utf-8")
    return report_path


def render_dashboard_html(db_path: Path, env: Dict[str, str], config: Dict[str, Any]) -> str:
    today = utc_today_str()
    usage = get_today_usage(db_path, today)
    budgets = config.get("budgets", {})
    conn = init_db(db_path)
    try:
        recent = conn.execute(
            "SELECT ts_utc, task_name, role, resolved_model, provider, status, duration_ms, est_input_tokens, est_output_tokens, langfuse_synced, error_note FROM runs ORDER BY ts_utc DESC LIMIT 30"
        ).fetchall()
    finally:
        conn.close()

    rows_html: List[str] = []
    for r in recent:
        tot = int(r["est_input_tokens"]) + int(r["est_output_tokens"])
        status_cls = "ok" if r["status"] == "OK" else "err"
        rows_html.append(
            "<tr>"
            f"<td>{html.escape(r['ts_utc'][:19])}</td>"
            f"<td>{html.escape(r['task_name'])}</td>"
            f"<td>{html.escape(r['role'])}</td>"
            f"<td><code>{html.escape(r['resolved_model'])}</code></td>"
            f"<td class='{status_cls}'>{html.escape(r['status'])}</td>"
            f"<td>{int(r['duration_ms'])} ms</td>"
            f"<td>{tot}</td>"
            f"<td>{'Synced' if r['langfuse_synced'] else 'Local'}</td>"
            "</tr>"
        )

    lf_badge = "Connected" if langfuse_configured(env) else "Not configured (.env)"
    colab_badge = env.get("COLAB_LLM_MODEL") or "Inactive"

    return f"""<!doctype html>
<html lang="vi">
<head>
  <meta charset="utf-8">
  <title>LoS FM Game Studio Telemetry</title>
  <style>
    body {{ font-family: system-ui, -apple-system, sans-serif; background: #0e1014; color: #e6e8ec; margin: 0; padding: 24px; }}
    .wrap {{ max-width: 1120px; margin: 0 auto; }}
    h1 {{ font-size: 20px; margin: 0 0 6px; letter-spacing: 0.02em; }}
    .sub {{ color: #9aa3b2; font-size: 13px; margin-bottom: 20px; }}
    .grid {{ display: grid; grid-template-columns: repeat(4, minmax(0, 1fr)); gap: 12px; margin-bottom: 22px; }}
    .card {{ background: #161a22; border: 1px solid #262c38; border-radius: 10px; padding: 14px; }}
    .label {{ color: #9aa3b2; font-size: 12px; margin-bottom: 6px; }}
    .val {{ font-size: 22px; font-weight: 700; color: #f4f6fa; }}
    table {{ width: 100%; border-collapse: collapse; background: #161a22; border: 1px solid #262c38; border-radius: 10px; overflow: hidden; font-size: 13px; }}
    th, td {{ padding: 10px 12px; border-bottom: 1px solid #222733; text-align: left; }}
    th {{ background: #1c212b; color: #b8c0ce; font-weight: 600; }}
    code {{ background: #101319; padding: 2px 6px; border-radius: 4px; color: #7dd3fc; }}
    .ok {{ color: #4ade80; font-weight: 600; }}
    .err {{ color: #f87171; font-weight: 600; }}
  </style>
</head>
<body>
  <div class="wrap">
    <h1>League of Stickman FM — Studio Telemetry</h1>
    <div class="sub">Day: {html.escape(today)} | Langfuse: {html.escape(lf_badge)} | Colab: {html.escape(colab_badge)} | Argon/Carbon locked</div>
    <div class="grid">
      <div class="card"><div class="label">Worker Calls Today</div><div class="val">{usage['calls']} / {int(budgets.get('daily_worker_calls_cap', 60))}</div></div>
      <div class="card"><div class="label">Est. Tokens Today</div><div class="val">{usage['est_tokens']:,}</div></div>
      <div class="card"><div class="label">Claude Reserve Used</div><div class="val">{usage['claude_calls']} / {int(budgets.get('daily_claude_calls_cap', 2))}</div></div>
      <div class="card"><div class="label">Failures Today</div><div class="val">{usage['errors']}</div></div>
    </div>
    <table>
      <thead>
        <tr><th>Time (UTC)</th><th>Task</th><th>Role</th><th>Model</th><th>Status</th><th>Latency</th><th>Tokens</th><th>Langfuse</th></tr>
      </thead>
      <tbody>{''.join(rows_html) if rows_html else '<tr><td colspan="8">No runs recorded yet.</td></tr>'}</tbody>
    </table>
  </div>
</body>
</html>"""


def serve_dashboard(port: int = 8787, repo_root: Optional[Path] = None) -> None:
    root = repo_root or get_repo_root()
    db_path = get_db_path(root)
    init_db(db_path).close()

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            env = load_env(root)
            cfg = load_config(root)
            body = render_dashboard_html(db_path, env, cfg).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, format: str, *args: Any) -> None:
            return

    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    print(f"Studio telemetry viewer listening on http://127.0.0.1:{port} (Ctrl+C to stop)")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
