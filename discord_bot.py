# c:\Users\haian\Downloads\pvp mobile\discord_bot.py
# Language: Python 3.10+ | Dependency: pip install -U discord.py | Persistent SQLite Member Panel Bot

import os
import secrets
import time
import discord
from discord import app_commands
from discord.ext import commands

from db import get_db

# ============================================================================
# 1. CONFIGURATION (Fill in your Bot Token, Buyer Role ID, and Script Raw URL)
# ============================================================================
BOT_TOKEN = os.getenv("DISCORD_BOT_TOKEN", "YOUR_BOT_TOKEN_HERE")
BUYER_ROLE_ID = int(os.getenv("BUYER_ROLE_ID", "0"))  # Set your Discord Buyer Role ID
SCRIPT_RAW_URL = os.getenv(
    "SCRIPT_RAW_URL",
    "https://raw.githubusercontent.com/haianh0397/script-pvp-roblox/main/bloxfruits_pvp.lua",
)
KEY_SERVER_URL = os.getenv("KEY_SERVER_URL", "https://script-pvp-roblox.onrender.com")
HWID_RESET_COOLDOWN_SEC = 86400  # 24 hours


# ============================================================================
# 2. PERSISTENT DATABASE PROXY (PostgreSQL via DATABASE_URL or SQLite fallback)
# ============================================================================
class _DBProxy:
    def __init__(self):
        self._db = None

    def _ensure(self):
        if self._db is None:
            self._db = get_db()
        return self._db

    def execute(self, sql: str, params: tuple = ()):
        try:
            return self._ensure().execute(sql, params)
        except Exception:
            self._db = get_db()
            return self._db.execute(sql, params)

    def commit(self) -> None:
        if self._db is not None:
            self._db.commit()


DB = _DBProxy()


def generate_token(prefix: str = "BFPVP") -> str:
    return f"{prefix}-{secrets.token_hex(6).upper()}"


def format_expiry(expires_at: int | None) -> str:
    if expires_at is None:
        return "Lifetime"
    remaining = expires_at - int(time.time())
    if remaining <= 0:
        return "Expired"
    hours = remaining // 3600
    days = hours // 24
    if days > 0:
        return f"{days}d {hours % 24}h left"
    return f"{hours}h {(remaining % 3600) // 60}m left"


# ============================================================================
# 3. MODALS (Redeem Code / Temp Code / Reset HWID Code)
# ============================================================================
class RedeemKeyModal(discord.ui.Modal, title="Redeem Key"):
    key_input = discord.ui.TextInput(
        label="Paste Your Key (Day / Month / Lifetime)",
        placeholder="e.g. DAY-XXXXXX or KEY-XXXXXX...",
        required=True,
        max_length=64,
    )

    async def on_submit(self, interaction: discord.Interaction) -> None:
        key_val = self.key_input.value.strip()
        row = DB.execute("SELECT * FROM keys WHERE key_value = ?", (key_val,)).fetchone()
        if not row:
            await interaction.response.send_message("Key not found.", ephemeral=True)
            return

        now = int(time.time())
        if row["expires_at"] is not None and int(row["expires_at"]) <= now:
            await interaction.response.send_message("This key has expired.", ephemeral=True)
            return

        owner_id = int(row["discord_id"] or 0)
        if owner_id != 0 and owner_id != interaction.user.id:
            await interaction.response.send_message(
                "This key is already bound to another Discord account.", ephemeral=True
            )
            return

        DB.execute(
            "UPDATE keys SET discord_id = ? WHERE key_value = ?",
            (interaction.user.id, key_val),
        )
        DB.commit()
        await interaction.response.send_message(
            f"Key `{key_val}` linked (**{format_expiry(row['expires_at'])}**)! Click **Get Script / Keys** to get your script.",
            ephemeral=True,
        )


class RedeemCodeModal(discord.ui.Modal):
    def __init__(self, expected_kind: str, title: str):
        super().__init__(title=title)
        self.expected_kind = expected_kind
        self.code_input = discord.ui.TextInput(
            label="Enter Code",
            placeholder="Paste your code here...",
            required=True,
            max_length=64,
        )
        self.add_item(self.code_input)

    async def on_submit(self, interaction: discord.Interaction) -> None:
        code = self.code_input.value.strip()
        row = DB.execute("SELECT * FROM codes WHERE code = ?", (code,)).fetchone()
        if not row or row["used_by"] is not None or row["kind"] != self.expected_kind:
            await interaction.response.send_message(
                "Invalid, expired, or already used code.", ephemeral=True
            )
            return

        now = int(time.time())
        DB.execute(
            "UPDATE codes SET used_by = ? WHERE code = ?",
            (interaction.user.id, code),
        )

        if self.expected_kind == "reset_hwid":
            DB.execute(
                "UPDATE keys SET hwid = NULL, last_hwid_reset = ? WHERE discord_id = ?",
                (now, interaction.user.id),
            )
            DB.commit()
            await interaction.response.send_message(
                "HWID has been reset for your keys.", ephemeral=True
            )
            return

        expires_at = None
        if self.expected_kind == "temp":
            expires_at = now + (int(row["duration_hours"]) * 3600)

        new_key = generate_token("KEY")
        DB.execute(
            "INSERT INTO keys (key_value, discord_id, hwid, expires_at, created_at) VALUES (?, ?, NULL, ?, ?)",
            (new_key, interaction.user.id, expires_at, now),
        )
        DB.commit()

        await interaction.response.send_message(
            f"Redeemed successfully! Your key:\n```text\n{new_key}\n```",
            ephemeral=True,
        )


# ============================================================================
# 4. PERSISTENT MEMBER PANEL VIEW & RESET HWID SELECT
# ============================================================================
class ResetHWIDSelect(discord.ui.Select):
    def __init__(self, rows: list[dict]):
        now = int(time.time())
        options = []
        for r in rows[:25]:
            exp_text = format_expiry(r["expires_at"])
            last_reset = int(r["last_hwid_reset"] or 0)
            if last_reset > 0 and (now - last_reset) < HWID_RESET_COOLDOWN_SEC:
                rem = HWID_RESET_COOLDOWN_SEC - (now - last_reset)
                h, m = rem // 3600, (rem % 3600) // 60
                status = f"Reset HWID cooldown: {h}h {m}m"
            else:
                status = "Ready to reset HWID"
            options.append(
                discord.SelectOption(
                    label=r["key_value"][:100],
                    value=r["key_value"][:100],
                    description=f"({exp_text}) | {status}"[:100],
                )
            )
        super().__init__(
            placeholder=f"Select a key to reset HWID | Page (1/1) 1-{len(options)}",
            min_values=1,
            max_values=1,
            options=options,
        )

    async def callback(self, interaction: discord.Interaction) -> None:
        key_val = self.values[0]
        row = DB.execute(
            "SELECT * FROM keys WHERE key_value = ? AND discord_id = ?",
            (key_val, interaction.user.id),
        ).fetchone()
        if not row:
            await interaction.response.edit_message(content="Key not found.", view=None)
            return

        now = int(time.time())
        last_reset = int(row["last_hwid_reset"] or 0)
        if last_reset > 0 and (now - last_reset) < HWID_RESET_COOLDOWN_SEC:
            rem = HWID_RESET_COOLDOWN_SEC - (now - last_reset)
            await interaction.response.edit_message(
                content=f"Reset HWID cooldown: {rem // 3600}h {(rem % 3600) // 60}m left.",
                view=None,
            )
            return

        DB.execute(
            "UPDATE keys SET hwid = NULL, last_hwid_reset = ? WHERE key_value = ?",
            (now, key_val),
        )
        DB.commit()
        await interaction.response.edit_message(
            content="HWID has been reset.",
            view=None,
        )


class ResetHWIDSelectView(discord.ui.View):
    def __init__(self, rows: list[dict]):
        super().__init__(timeout=120)
        self.add_item(ResetHWIDSelect(rows))


class ResetHWIDSelect(discord.ui.Select):
    def __init__(self, rows: list[dict]):
        now = int(time.time())
        options = []
        for r in rows[:25]:
            exp_text = format_expiry(r["expires_at"])
            last_reset = int(r["last_hwid_reset"] or 0)
            if last_reset > 0 and (now - last_reset) < HWID_RESET_COOLDOWN_SEC:
                rem = HWID_RESET_COOLDOWN_SEC - (now - last_reset)
                h, m = rem // 3600, (rem % 3600) // 60
                status = f"Reset HWID cooldown: {h}h {m}m"
            else:
                status = "Ready to reset HWID"
            options.append(
                discord.SelectOption(
                    label=r["key_value"][:100],
                    value=r["key_value"][:100],
                    description=f"({exp_text}) | {status}"[:100],
                )
            )
        super().__init__(
            placeholder=f"Select a key to reset HWID | Page (1/1) 1-{len(options)}",
            min_values=1,
            max_values=1,
            options=options,
        )

    async def callback(self, interaction: discord.Interaction) -> None:
        key_val = self.values[0]
        row = DB.execute(
            "SELECT * FROM keys WHERE key_value = ? AND discord_id = ?",
            (key_val, interaction.user.id),
        ).fetchone()
        if not row:
            await interaction.response.edit_message(content="Key not found.", view=None)
            return

        now = int(time.time())
        last_reset = int(row["last_hwid_reset"] or 0)
        if last_reset > 0 and (now - last_reset) < HWID_RESET_COOLDOWN_SEC:
            rem = HWID_RESET_COOLDOWN_SEC - (now - last_reset)
            await interaction.response.edit_message(
                content=f"Reset HWID cooldown: {rem // 3600}h {(rem % 3600) // 60}m left.",
                view=None,
            )
            return

        DB.execute(
            "UPDATE keys SET hwid = NULL, last_hwid_reset = ? WHERE key_value = ?",
            (now, key_val),
        )
        DB.commit()
        await interaction.response.edit_message(
            content="HWID has been reset.",
            view=None,
        )


class ResetHWIDSelectView(discord.ui.View):
    def __init__(self, rows: list[dict]):
        super().__init__(timeout=120)
        self.add_item(ResetHWIDSelect(rows))


class MemberPanelView(discord.ui.View):
    def __init__(self):
        super().__init__(timeout=None)

    @discord.ui.button(
        label="Redeem Key",
        emoji="🔑",
        style=discord.ButtonStyle.success,
        custom_id="bfpvp:redeem_key",
        row=0,
    )
    async def redeem_key(self, interaction: discord.Interaction, _: discord.ui.Button):
        await interaction.response.send_modal(RedeemKeyModal())

    @discord.ui.button(
        label="Redeem Code",
        emoji="🎟️",
        style=discord.ButtonStyle.primary,
        custom_id="bfpvp:redeem_perm",
        row=0,
    )
    async def redeem_perm(self, interaction: discord.Interaction, _: discord.ui.Button):
        await interaction.response.send_modal(
            RedeemCodeModal("perm", "Redeem Whitelist Code")
        )

    @discord.ui.button(
        label="Redeem Temp Code",
        emoji="⏳",
        style=discord.ButtonStyle.primary,
        custom_id="bfpvp:redeem_temp",
        row=0,
    )
    async def redeem_temp(self, interaction: discord.Interaction, _: discord.ui.Button):
        await interaction.response.send_modal(
            RedeemCodeModal("temp", "Redeem Temporary Code")
        )

    @discord.ui.button(
        label="Redeem Reset HWID Code",
        emoji="🔄",
        style=discord.ButtonStyle.primary,
        custom_id="bfpvp:redeem_reset",
        row=0,
    )
    async def redeem_reset(self, interaction: discord.Interaction, _: discord.ui.Button):
        await interaction.response.send_modal(
            RedeemCodeModal("reset_hwid", "Redeem HWID Reset Code")
        )

    @discord.ui.button(
        label="Reset HWID",
        emoji="🖥️",
        style=discord.ButtonStyle.secondary,
        custom_id="bfpvp:reset_hwid",
        row=1,
    )
    async def reset_hwid(self, interaction: discord.Interaction, _: discord.ui.Button):
        rows = DB.execute(
            "SELECT * FROM keys WHERE discord_id = ?", (interaction.user.id,)
        ).fetchall()
        if not rows:
            await interaction.response.send_message(
                "You do not own any key.", ephemeral=True
            )
            return

        await interaction.response.send_message(
            view=ResetHWIDSelectView(rows), ephemeral=True
        )

    @discord.ui.button(
        label="Get Script / Keys",
        emoji="📜",
        style=discord.ButtonStyle.secondary,
        custom_id="bfpvp:get_script",
        row=1,
    )
    async def get_script(self, interaction: discord.Interaction, _: discord.ui.Button):
        rows = DB.execute(
            "SELECT * FROM keys WHERE discord_id = ?", (interaction.user.id,)
        ).fetchall()
        now = int(time.time())
        active = [
            r for r in rows if r["expires_at"] is None or int(r["expires_at"]) > now
        ]
        if not active:
            await interaction.response.send_message(
                "You need an active key first. Use **Redeem Code**.", ephemeral=True
            )
            return

        key_val = active[0]["key_value"]
        expiry_str = format_expiry(active[0]["expires_at"])
        loader = (
            "repeat task.wait() until game:IsLoaded() and game.Players.LocalPlayer\n"
            f'getgenv().KeyServerUrl = "{KEY_SERVER_URL}"\n'
            f'getgenv().Key = "{key_val}"\n'
            'getgenv().AutoTeam = "Pirates"\n'
            f'return loadstring(game:HttpGet("{SCRIPT_RAW_URL}"))()'
        )
        await interaction.response.send_message(
            f"**Active Key:** `{key_val}` ({expiry_str})\n**Your Loader:**\n```lua\n{loader}\n```",
            ephemeral=True,
        )

    @discord.ui.button(
        label="My Keys Status",
        emoji="📊",
        style=discord.ButtonStyle.secondary,
        custom_id="bfpvp:my_keys",
        row=2,
    )
    async def my_keys(self, interaction: discord.Interaction, _: discord.ui.Button):
        rows = DB.execute(
            "SELECT * FROM keys WHERE discord_id = ?", (interaction.user.id,)
        ).fetchall()
        if not rows:
            await interaction.response.send_message(
                "No keys linked to your Discord account.", ephemeral=True
            )
            return

        lines = []
        for r in rows:
            hwid_state = "Bound" if r["hwid"] else "Unbound"
            lines.append(
                f"• `{r['key_value']}` — **{format_expiry(r['expires_at'])}** | HWID: `{hwid_state}`"
            )
        embed = discord.Embed(
            title="Your Keys Status",
            description="\n".join(lines),
            color=discord.Color.green(),
        )
        await interaction.response.send_message(embed=embed, ephemeral=True)

    @discord.ui.button(
        label="Get Buyer Role",
        emoji="👤",
        style=discord.ButtonStyle.secondary,
        custom_id="bfpvp:get_role",
        row=2,
    )
    async def get_role(self, interaction: discord.Interaction, _: discord.ui.Button):
        if not interaction.guild:
            await interaction.response.send_message(
                "This button only works inside a server.", ephemeral=True
            )
            return

        rows = DB.execute(
            "SELECT * FROM keys WHERE discord_id = ?", (interaction.user.id,)
        ).fetchall()
        now = int(time.time())
        active = [
            r for r in rows if r["expires_at"] is None or int(r["expires_at"]) > now
        ]
        if not active:
            await interaction.response.send_message(
                "You do not have an active whitelist key.", ephemeral=True
            )
            return

        role = interaction.guild.get_role(BUYER_ROLE_ID) if BUYER_ROLE_ID != 0 else None
        if role is None:
            role = discord.utils.get(interaction.guild.roles, name="Buyer")
        if role is None:
            try:
                role = await interaction.guild.create_role(
                    name="Buyer",
                    color=discord.Color.from_rgb(65, 210, 120),
                    reason="Auto-created Buyer role for Blox Fruits PvP Hub",
                )
            except discord.Forbidden:
                await interaction.response.send_message(
                    "Bot lacks Manage Roles permission to create the Buyer role.",
                    ephemeral=True,
                )
                return

        member = interaction.guild.get_member(interaction.user.id) or await interaction.guild.fetch_member(interaction.user.id)
        if not member:
            await interaction.response.send_message(
                "Could not find your server member record.", ephemeral=True
            )
            return

        try:
            await member.add_roles(role, reason="Whitelist verified")
            await interaction.response.send_message(
                f"Granted role **{role.name}**!", ephemeral=True
            )
        except discord.Forbidden:
            await interaction.response.send_message(
                "Bot lacks Manage Roles permission (or role is above bot).",
                ephemeral=True,
            )


def build_panel_embed() -> discord.Embed:
    desc = (
        "Welcome to **Blox Fruits PvP Hub**!\n\n"
        "Tools for members. Click the corresponding button to use it.\n\n"
        "🔑 **Redeem Key** — paste an existing key to link it to your account\n"
        "🎟️ **Redeem Code** — redeem a code to get a whitelist key\n"
        "⏳ **Redeem Temp Code** — redeem a temporary code\n"
        "🔄 **Redeem Reset HWID Code** — redeem a HWID reset code\n"
        "🖥️ **Reset HWID** — reset HWID for your key\n"
        "📜 **Get Script / Keys** — get script + your keys\n"
        "📊 **My Keys Status** — view your key status\n"
        "👤 **Get Buyer Role** — get buyer role if whitelisted"
    )
    embed = discord.Embed(
        title="⚔️ Blox Fruits PvP — Member Panel",
        description=desc,
        color=discord.Color.from_rgb(65, 210, 120),
    )
    embed.set_footer(text="Blox Fruits PvP • Member Panel")
    return embed


# ============================================================================
# 5. BOT SETUP & SLASH COMMANDS
# ============================================================================
intents = discord.Intents.default()
intents.members = True


class PvPBot(commands.Bot):
    def __init__(self):
        super().__init__(command_prefix="!", intents=intents)

    async def setup_hook(self) -> None:
        self.add_view(MemberPanelView())
        await self.tree.sync()


bot = PvPBot()


@bot.tree.command(name="panel", description="Post the Member Panel in this channel (Admin)")
@app_commands.checks.has_permissions(administrator=True)
async def cmd_panel(interaction: discord.Interaction):
    await interaction.channel.send(embed=build_panel_embed(), view=MemberPanelView())
    await interaction.response.send_message("Panel posted.", ephemeral=True)


@bot.tree.command(name="gencode", description="Generate redeem codes (Admin)")
@app_commands.checks.has_permissions(administrator=True)
@app_commands.describe(kind="perm | temp | reset_hwid", amount="Number of codes", hours="Hours for temp code")
async def cmd_gencode(
    interaction: discord.Interaction,
    kind: str = "perm",
    amount: int = 1,
    hours: int = 24,
):
    if kind not in ("perm", "temp", "reset_hwid"):
        await interaction.response.send_message(
            "Invalid kind. Use `perm`, `temp`, or `reset_hwid`.", ephemeral=True
        )
        return

    amount = max(1, min(amount, 20))
    created = []
    for _ in range(amount):
        code = generate_token("CODE")
        DB.execute(
            "INSERT INTO codes (code, kind, duration_hours, used_by) VALUES (?, ?, ?, NULL)",
            (code, kind, hours),
        )
        created.append(code)
    DB.commit()

    await interaction.response.send_message(
        f"Generated **{amount}** `{kind}` code(s):\n```text\n" + "\n".join(created) + "\n```",
        ephemeral=True,
    )


@bot.tree.command(name="genkey", description="Directly grant a key to a user (Admin: day / month / lifetime)")
@app_commands.checks.has_permissions(administrator=True)
@app_commands.describe(user="Target Discord member", plan="day (24h) | month (30d) | lifetime")
async def cmd_genkey(
    interaction: discord.Interaction,
    user: discord.Member,
    plan: str = "day",
):
    now = int(time.time())
    plan = plan.lower().strip()
    if plan == "lifetime":
        expires_at = None
        prefix = "LIFE"
    elif plan == "month":
        expires_at = now + (720 * 3600)
        prefix = "MONTH"
    else:
        expires_at = now + (24 * 3600)
        prefix = "DAY"

    new_key = generate_token(prefix)
    DB.execute(
        "INSERT INTO keys (key_value, discord_id, hwid, expires_at, created_at) VALUES (?, ?, NULL, ?, ?)",
        (new_key, user.id, expires_at, now),
    )
    DB.commit()
    await interaction.response.send_message(
        f"Granted **{plan}** key to {user.mention}: `{new_key}` ({format_expiry(expires_at)})",
        ephemeral=True,
    )


if __name__ == "__main__":
    if BOT_TOKEN == "YOUR_BOT_TOKEN_HERE":
        print("Set DISCORD_BOT_TOKEN env var or edit BOT_TOKEN in discord_bot.py before running.")
    else:
        bot.run(BOT_TOKEN)
