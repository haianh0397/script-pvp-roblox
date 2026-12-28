# c:\Users\haian\Downloads\pvp mobile\app.py
# Combined 24/7 Web Key System + Discord Member Panel Bot (Render / HuggingFace Spaces / Koyeb / Local)

import os
import threading
import time
from http.server import ThreadingHTTPServer

import key_web
import discord_bot


class CombinedHandler(key_web.KeyWebHandler):
    def do_GET(self) -> None:
        if self.path == "/health":
            self._send_json(200, {"status": "ok"})
            return
        super().do_GET()


def run_web_server() -> None:
    port = int(os.getenv("PORT", os.getenv("KEY_WEB_PORT", "7860")))
    key_web.get_db().close()
    print(f"[WEB] Listening on 0.0.0.0:{port} (/ , /health , /api/verify , /admin)")
    ThreadingHTTPServer(("0.0.0.0", port), CombinedHandler).serve_forever()


def run_discord_bot_forever() -> None:
    token = os.getenv("DISCORD_BOT_TOKEN", "").strip()
    if not token:
        print("[BOT] DISCORD_BOT_TOKEN env var is not set. Web server running without Discord bot.")
        while True:
            time.sleep(60)

    while True:
        try:
            print("[BOT] Starting Discord Member Panel bot...")
            discord_bot.bot.run(token)
        except Exception as exc:
            print(f"[BOT] Crashed/disconnected ({exc}); restarting in 5s...")
            time.sleep(5)


if __name__ == "__main__":
    web_thread = threading.Thread(target=run_web_server, daemon=True)
    web_thread.start()
    run_discord_bot_forever()
