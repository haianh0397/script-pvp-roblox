# c:\Users\haian\Downloads\pvp mobile\key_web.py
# Language: Python 3.10+ | Zero external dependencies (stdlib http.server + sqlite3) | Key Generator & Verification Web Server

import html
import json
import os
import secrets
import sqlite3
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

HOST = os.getenv("KEY_WEB_HOST", "0.0.0.0")
PORT = int(os.getenv("KEY_WEB_PORT", "8080"))
ADMIN_TOKEN = os.getenv("KEY_ADMIN_TOKEN", "admin123")
FREE_KEY_HOURS = int(os.getenv("FREE_KEY_HOURS", "24"))
SCRIPT_RAW_URL = os.getenv(
    "SCRIPT_RAW_URL",
    "https://raw.githubusercontent.com/YOUR_USER/YOUR_REPO/main/bloxfruits_pvp.lua",
)
DB_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "whitelist.db")


def get_db() -> sqlite3.Connection:
    conn = sqlite3.connect(DB_PATH)
    conn.row_factory = sqlite3.Row
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS keys (
            key_value TEXT PRIMARY KEY,
            discord_id INTEGER NOT NULL,
            hwid TEXT,
            expires_at INTEGER,
            last_hwid_reset INTEGER DEFAULT 0,
            created_at INTEGER NOT NULL
        )
        """
    )
    conn.execute(
        """
        CREATE TABLE IF NOT EXISTS codes (
            code TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            duration_hours INTEGER DEFAULT 24,
            used_by INTEGER
        )
        """
    )
    conn.commit()
    return conn


def gen_token(prefix: str = "KEY") -> str:
    return f"{prefix}-{secrets.token_hex(6).upper()}"


def render_login(error_msg: str = "") -> str:
    err_html = f"<p style='color:#ff6b7a;margin-top:10px;'>{html.escape(error_msg)}</p>" if error_msg else ""
    return f"""<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Blox Fruits PvP — Admin Only</title>
<style>
  :root {{ color-scheme: dark; }}
  body {{ margin:0; font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif; background:#0d1017; color:#e6edf7; display:flex; justify-content:center; padding:48px 16px; }}
  .card {{ width:100%; max-width:400px; background:#151924; border:1px solid #293145; border-radius:14px; padding:22px; }}
  h1 {{ margin:0 0 8px; font-size:20px; }}
  p {{ margin:0 0 16px; color:#9aa7c2; font-size:14px; }}
  input {{ width:100%; box-sizing:border-box; padding:11px 12px; border-radius:10px; border:1px solid #293145; background:#0d1017; color:#fff; font-size:14px; margin-bottom:10px; }}
  button {{ width:100%; padding:12px 16px; border:0; border-radius:10px; background:#3773c8; color:#fff; font-weight:700; font-size:14px; cursor:pointer; }}
</style>
</head>
<body>
<div class="card">
  <h1>Blox Fruits PvP — Admin</h1>
  <p>Trang tạo key chỉ dành cho Admin. Reset HWID thực hiện trên Discord Bot.</p>
  <form method="GET" action="/">
    <input type="password" name="token" placeholder="Nhập mật khẩu Admin..." required>
    <button type="submit">Đăng Nhập Admin</button>
  </form>
  {err_html}
</div>
</body>
</html>"""


def render_home(token: str, generated_key: str = "", generated_label: str = "", is_reset_code: bool = False) -> str:
    key_block = ""
    if generated_key:
        safe_key = html.escape(generated_key)
        lbl = html.escape(generated_label or f"Key ({FREE_KEY_HOURS}h)")
        if is_reset_code:
            key_block = f"""
            <div class="card result">
                <div class="label">{lbl}</div>
                <div class="code-row">
                    <code id="keyVal">{safe_key}</code>
                    <button type="button" onclick="copyText('keyVal', this)">Copy Code</button>
                </div>
                <p style="margin:10px 0 0;font-size:12px;">Dán mã này vào nút <b>Redeem Reset HWID Code</b> trên Discord Bot để reset HWID ngay.</p>
            </div>
            """
        else:
            loader = (
                "repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer\n"
                f'getgenv().Key = "{safe_key}"\n'
                'getgenv().AutoTeam = "Pirates"\n'
                f'return loadstring(game:HttpGet("{html.escape(SCRIPT_RAW_URL)}"))()'
            )
            key_block = f"""
            <div class="card result">
                <div class="label">{lbl}</div>
                <div class="code-row">
                    <code id="keyVal">{safe_key}</code>
                    <button type="button" onclick="copyText('keyVal', this)">Copy Key</button>
                </div>
                <div class="label" style="margin-top:14px;">Loader Script</div>
                <pre id="loaderVal">{html.escape(loader)}</pre>
                <button type="button" class="secondary" onclick="copyText('loaderVal', this)">Copy Loader</button>
            </div>
            """

    return f"""<!doctype html>
<html lang="vi">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Blox Fruits PvP — Admin Key Generator</title>
<style>
  :root {{ color-scheme: dark; }}
  body {{ margin:0; font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif; background:#0d1017; color:#e6edf7; display:flex; justify-content:center; padding:36px 16px; }}
  .wrap {{ width:100%; max-width:520px; }}
  .card {{ background:#151924; border:1px solid #293145; border-radius:14px; padding:22px; margin-bottom:16px; }}
  h1 {{ margin:0 0 8px; font-size:20px; }}
  p {{ margin:0 0 18px; color:#9aa7c2; font-size:14px; line-height:1.5; }}
  button {{ width:100%; padding:12px 16px; border:0; border-radius:10px; background:#3773c8; color:#fff; font-weight:700; font-size:14px; cursor:pointer; }}
  button:hover {{ background:#4482db; }}
  button.secondary {{ background:#262d3f; margin-top:8px; }}
  .code-row {{ display:flex; gap:8px; align-items:center; }}
  .code-row code {{ flex:1; background:#0d1017; border:1px solid #293145; padding:10px 12px; border-radius:8px; font-size:14px; color:#5aeb9f; word-break:break-all; }}
  .code-row button {{ width:auto; white-space:nowrap; padding:10px 14px; }}
  pre {{ background:#0d1017; border:1px solid #293145; padding:12px; border-radius:8px; font-size:12px; overflow:auto; margin:6px 0 0; color:#b8d4ff; }}
  .label {{ font-size:12px; color:#9aa7c2; margin-bottom:6px; text-transform:uppercase; letter-spacing:.04em; }}
  a.link {{ color:#7db2ff; font-size:13px; text-decoration:none; display:inline-block; margin-top:12px; }}
</style>
</head>
<body>
<div class="wrap">
  <div class="card">
    <h1>Blox Fruits PvP — Admin Key Generator</h1>
    <p>Tạo Key Ngày / Key Tháng / Key Vĩnh Viễn / Key Reset HWID (chỉ Admin).</p>
    <form method="POST" action="/generate?token={html.escape(token)}" style="display:flex;gap:8px;flex-wrap:wrap;">
      <select name="plan" style="flex:1;min-width:160px;padding:12px;border-radius:10px;border:1px solid #293145;background:#0d1017;color:#fff;font-size:14px;">
        <option value="day">Key Ngày (24 Giờ)</option>
        <option value="month">Key Tháng (30 Ngày)</option>
        <option value="lifetime">Key Vĩnh Viễn (Lifetime)</option>
        <option value="reset_hwid">Key Reset HWID</option>
      </select>
      <button type="submit" style="flex:1;min-width:160px;">Tạo Key Ngay</button>
    </form>
    <a class="link" href="/admin?token={html.escape(token)}">Mở Bảng Quản Lý Keys & Codes →</a>
  </div>
  {key_block}
</div>
<script>
function copyText(id, btn) {{
  const el = document.getElementById(id);
  navigator.clipboard.writeText(el.innerText).then(() => {{
    const old = btn.innerText;
    btn.innerText = 'Copied!';
    setTimeout(() => btn.innerText = old, 1200);
  }});
}}
</script>
</body>
</html>"""


def render_admin(token: str, message: str = "") -> str:
    db = get_db()
    keys = db.execute(
        "SELECT * FROM keys ORDER BY created_at DESC LIMIT 25"
    ).fetchall()
    codes = db.execute("SELECT * FROM codes LIMIT 25").fetchall()
    db.close()

    key_rows = "".join(
        f"<tr><td><code>{html.escape(r['key_value'])}</code></td>"
        f"<td>{r['discord_id']}</td>"
        f"<td>{html.escape(r['hwid'] or 'Unbound')}</td>"
        f"<td>{'Lifetime' if r['expires_at'] is None else time.strftime('%Y-%m-%d %H:%M', time.localtime(r['expires_at']))}</td>"
        f"<td><a href='/admin/revoke?token={html.escape(token)}&key={html.escape(r['key_value'])}'>Revoke</a></td></tr>"
        for r in keys
    )
    code_rows = "".join(
        f"<tr><td><code>{html.escape(r['code'])}</code></td>"
        f"<td>{html.escape(r['kind'])}</td>"
        f"<td>{r['duration_hours']}h</td>"
        f"<td>{'Used' if r['used_by'] else 'Available'}</td></tr>"
        for r in codes
    )
    msg_html = f"<div class='msg'>{html.escape(message)}</div>" if message else ""

    return f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Key Admin Panel</title>
<style>
  body {{ font-family:system-ui,sans-serif; background:#0d1017; color:#e6edf7; padding:24px; max-width:900px; margin:auto; }}
  .card {{ background:#151924; border:1px solid #293145; border-radius:12px; padding:18px; margin-bottom:16px; }}
  .msg {{ background:#193429; border:1px solid #358962; padding:10px 14px; border-radius:8px; margin-bottom:14px; color:#8ef0be; }}
  input, select, button {{ padding:8px 10px; border-radius:8px; border:1px solid #2d364d; background:#0d1017; color:#fff; }}
  button {{ background:#3773c8; border:0; font-weight:700; cursor:pointer; }}
  table {{ width:100%; border-collapse:collapse; font-size:13px; }}
  th, td {{ text-align:left; padding:8px; border-bottom:1px solid #232a3b; }}
  a {{ color:#ff6b7a; text-decoration:none; }}
</style>
</head>
<body>
  <h2>Admin Key & Code Manager</h2>
  {msg_html}
  <div class="card">
    <form method="POST" action="/admin/create?token={html.escape(token)}" style="display:flex;gap:8px;flex-wrap:wrap;">
      <select name="type">
        <option value="key_life">Lifetime Key</option>
        <option value="key_temp">Timed Key</option>
        <option value="code_perm">Redeem Code (Perm)</option>
        <option value="code_temp">Redeem Code (Temp)</option>
        <option value="code_reset">Redeem Code (Reset HWID)</option>
      </select>
      <input type="number" name="hours" value="24" min="1" style="width:90px;" title="Hours">
      <button type="submit">Create</button>
    </form>
  </div>
  <div class="card">
    <h3>Recent Keys</h3>
    <table><tr><th>Key</th><th>Discord ID</th><th>HWID</th><th>Expires</th><th>Action</th></tr>{key_rows}</table>
  </div>
  <div class="card">
    <h3>Recent Codes</h3>
    <table><tr><th>Code</th><th>Kind</th><th>Duration</th><th>Status</th></tr>{code_rows}</table>
  </div>
</body>
</html>"""


class KeyWebHandler(BaseHTTPRequestHandler):
    def _send_html(self, status: int, body: str) -> None:
        data = body.encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _send_json(self, status: int, payload: dict) -> None:
        data = json.dumps(payload).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_HEAD(self) -> None:
        self.send_response(200)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.end_headers()

    def do_GET(self) -> None:
        parsed = urlparse(self.path)
        qs = parse_qs(parsed.query)

        if parsed.path == "/":
            token = (qs.get("token") or [""])[0]
            if not token:
                self._send_html(200, render_login())
                return
            if token != ADMIN_TOKEN:
                self._send_html(403, render_login("Sai mật khẩu Admin!"))
                return
            self._send_html(200, render_home(token))
            return

        if parsed.path == "/api/verify":
            key_val = (qs.get("key") or [""])[0].strip()
            hwid = (qs.get("hwid") or [""])[0].strip()
            if not key_val or not hwid:
                self._send_json(400, {"valid": False, "reason": "missing_key_or_hwid"})
                return

            db = get_db()
            row = db.execute("SELECT * FROM keys WHERE key_value = ?", (key_val,)).fetchone()
            if not row:
                db.close()
                self._send_json(200, {"valid": False, "reason": "invalid_key"})
                return

            now = int(time.time())
            if row["expires_at"] is not None and int(row["expires_at"]) <= now:
                db.close()
                self._send_json(200, {"valid": False, "reason": "expired"})
                return

            if row["hwid"] is None:
                db.execute("UPDATE keys SET hwid = ? WHERE key_value = ?", (hwid, key_val))
                db.commit()
            elif row["hwid"] != hwid:
                db.close()
                self._send_json(200, {"valid": False, "reason": "hwid_mismatch"})
                return

            db.close()
            self._send_json(
                200,
                {
                    "valid": True,
                    "expires_at": row["expires_at"],
                    "server_time": now,
                },
            )
            return

        if parsed.path == "/admin":
            token = (qs.get("token") or [""])[0]
            if token != ADMIN_TOKEN:
                self._send_html(403, "Forbidden: invalid ?token=...")
                return
            self._send_html(200, render_admin(token))
            return

        if parsed.path == "/admin/revoke":
            token = (qs.get("token") or [""])[0]
            if token != ADMIN_TOKEN:
                self._send_html(403, "Forbidden")
                return
            key_val = (qs.get("key") or [""])[0]
            db = get_db()
            db.execute("DELETE FROM keys WHERE key_value = ?", (key_val,))
            db.commit()
            db.close()
            self._send_html(200, render_admin(token, f"Revoked {key_val}"))
            return

        self._send_html(404, "Not Found")

    def do_POST(self) -> None:
        parsed = urlparse(self.path)
        qs = parse_qs(parsed.query)
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length).decode("utf-8", errors="ignore")
        form = parse_qs(body)

        if parsed.path == "/generate":
            token = (qs.get("token") or [""])[0]
            if token != ADMIN_TOKEN:
                self._send_html(403, render_login("Sai mật khẩu Admin!"))
                return
            now = int(time.time())
            plan = (form.get("plan") or ["day"])[0]
            db = get_db()
            if plan == "reset_hwid":
                new_code = gen_token("PVP-RESET")
                db.execute(
                    "INSERT INTO codes (code, kind, duration_hours, used_by) VALUES (?, 'reset_hwid', 0, NULL)",
                    (new_code,),
                )
                db.commit()
                db.close()
                self._send_html(200, render_home(token, new_code, "Key Reset HWID", is_reset_code=True))
                return

            if plan == "lifetime":
                prefix = "PVP-LIFE"
                label = "Key Vĩnh Viễn (Lifetime)"
                expires_at = None
            elif plan == "month":
                prefix = "PVP-MONTH"
                label = "Key Tháng (30 Ngày)"
                expires_at = now + (720 * 3600)
            else:
                prefix = "PVP-DAY"
                label = f"Key Ngày ({FREE_KEY_HOURS}h)"
                expires_at = now + (FREE_KEY_HOURS * 3600)
            new_key = gen_token(prefix)
            db.execute(
                "INSERT INTO keys (key_value, discord_id, hwid, expires_at, created_at) VALUES (?, 0, NULL, ?, ?)",
                (new_key, expires_at, now),
            )
            db.commit()
            db.close()
            self._send_html(200, render_home(token, new_key, label))
            return

        if parsed.path == "/admin/create":
            token = (qs.get("token") or [""])[0]
            if token != ADMIN_TOKEN:
                self._send_html(403, "Forbidden")
                return
            kind = (form.get("type") or ["key_life"])[0]
            hours = int((form.get("hours") or ["24"])[0])
            now = int(time.time())
            db = get_db()
            created = ""

            if kind in ("key_life", "key_temp"):
                created = gen_token("KEY")
                exp = None if kind == "key_life" else now + (hours * 3600)
                db.execute(
                    "INSERT INTO keys (key_value, discord_id, hwid, expires_at, created_at) VALUES (?, 0, NULL, ?, ?)",
                    (created, exp, now),
                )
            else:
                created = gen_token("CODE")
                code_kind = {"code_perm": "perm", "code_temp": "temp", "code_reset": "reset_hwid"}[kind]
                db.execute(
                    "INSERT INTO codes (code, kind, duration_hours, used_by) VALUES (?, ?, ?, NULL)",
                    (created, code_kind, hours),
                )
            db.commit()
            db.close()
            self._send_html(200, render_admin(token, f"Created: {created}"))
            return

        self._send_html(404, "Not Found")


if __name__ == "__main__":
    get_db().close()
    print(f"Key Web Server running at http://127.0.0.1:{PORT}/  |  Admin: http://127.0.0.1:{PORT}/admin?token={ADMIN_TOKEN}")
    ThreadingHTTPServer((HOST, PORT), KeyWebHandler).serve_forever()
