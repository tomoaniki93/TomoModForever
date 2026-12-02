#!/usr/bin/env python3
"""
cf_discord.py - posts each new CurseForge file of TomoMod Forever to Discord.

Run by .github/workflows/curseforge-discord.yml every 15 minutes. It asks the
CurseForge API for the project's latest file; when that file is newer than the
last one announced, it posts its changelog (the one typed on CurseForge) to the
#announcements webhook, then remembers the file id.

Environment:
  CF_API_KEY            CurseForge API key (console.curseforge.com)            required
  DISCORD_WEBHOOK_URL   webhook of #announcements                              required
  DISCORD_ROLE_ID       role to ping (Update Ping)                             optional
  DISCORD_BOT_TOKEN     bot token, to publish the post to following servers    optional
  CF_PROJECT_ID         default 1784267
  CF_RELEASE_TYPES      "1" = release only (default), "1,2" adds beta, "1,2,3" adds alpha
  STATE_FILE            default .cf-state/last_file_id
  FORCE                 "1" = announce the latest file even if already announced

Local test without network:
  python3 Tools/cf_discord.py --preview changelog.html
"""

import html
import json
import os
import re
import sys
import urllib.error
import urllib.request
from html.parser import HTMLParser

API = "https://api.curseforge.com/v1"
PROJECT_ID = os.getenv("CF_PROJECT_ID", "1784267")
ADDON_NAME = "TomoMod Forever"
MAX_MSG = 1900  # Discord allows 2000 characters per message
UA = "TomoModForever-release-notifier (+https://github.com/tomoaniki93/TomoModForever)"


# ---------------------------------------------------------------------------
# CurseForge changelog (HTML) -> Discord markdown
# ---------------------------------------------------------------------------
class ToDiscord(HTMLParser):
    BLOCKS = {"p", "div", "h1", "h2", "h3", "h4", "h5", "h6", "li", "blockquote", "pre", "tr"}

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.lines, self.cur = [], ""
        self.prefix = ""
        self.lists = []          # stack of ["ul"|"ol", counter]
        self.href = None
        self.link_text = ""
        self.in_pre = False

    def _flush(self):
        text = self.cur if self.in_pre else re.sub(r"[ \t\r\n]+", " ", self.cur).strip()
        if text:
            self.lines.append(self.prefix + text)
        self.cur, self.prefix = "", ""

    def _blank(self):
        if self.lines and self.lines[-1] != "":
            self.lines.append("")

    def _write(self, s):
        if self.href is not None:
            self.link_text += s
        else:
            self.cur += s

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag in self.BLOCKS:
            self._flush()
        if tag in ("h1", "h2"):
            self._blank(); self.prefix = "## "
        elif tag in ("h3", "h4", "h5", "h6"):
            self._blank(); self.prefix = "### "
        elif tag in ("ul", "ol"):
            self._flush(); self.lists.append([tag, 0])
        elif tag == "li":
            depth = max(len(self.lists) - 1, 0)
            if self.lists and self.lists[-1][0] == "ol":
                self.lists[-1][1] += 1
                self.prefix = "  " * depth + "%d. " % self.lists[-1][1]
            else:
                self.prefix = "  " * depth + "- "
        elif tag == "br":
            self._flush()
        elif tag in ("strong", "b"):
            self._write("**")
        elif tag in ("em", "i"):
            self._write("*")
        elif tag == "code" and not self.in_pre:
            self._write("`")
        elif tag == "pre":
            self.in_pre = True; self.lines.append("```")
        elif tag == "blockquote":
            self.prefix = "> "
        elif tag == "a":
            self.href, self.link_text = a.get("href"), ""
        elif tag == "hr":
            self._flush(); self._blank()

    def handle_endtag(self, tag):
        if tag in ("strong", "b"):
            self._write("**")
        elif tag in ("em", "i"):
            self._write("*")
        elif tag == "code" and not self.in_pre:
            self._write("`")
        elif tag == "a":
            text, href = self.link_text.strip(), self.href
            self.href = None
            if href and href.startswith("http") and text and text != href:
                self.cur += "[%s](<%s>)" % (text, href)
            elif href and href.startswith("http"):
                self.cur += "<%s>" % href
            else:
                self.cur += text
        elif tag == "pre":
            self._flush(); self.in_pre = False; self.lines.append("```")
        elif tag in ("ul", "ol"):
            self._flush()
            if self.lists:
                self.lists.pop()
            if not self.lists:
                self._blank()
        elif tag in self.BLOCKS:
            self._flush()
            if tag.startswith("h"):
                pass
            elif tag == "p" and not self.lists:
                self._blank()

    def handle_data(self, data):
        self._write(data)

    def result(self):
        self._flush()
        out = "\n".join(self.lines)
        out = out.replace("****", "")            # empty bold
        out = re.sub(r"\n{3,}", "\n\n", out)
        return out.strip()


def html_to_discord(changelog):
    if "<" not in changelog:                     # plain-text changelog
        text = html.unescape(changelog).strip()
    else:
        p = ToDiscord()
        p.feed(changelog)
        text = p.result()
    # The changelog's own "CHANGELOG 1.4.4" title is replaced by ours.
    text = re.sub(r"^(#+ )?\**changelog[^\n]*\n+", "", text, flags=re.I)
    return text


# ---------------------------------------------------------------------------
# Messages
# ---------------------------------------------------------------------------
def version_of(f):
    # "TomoModForever-1.4.4.zip" -> "1.4.4" (the last version-like number in the name)
    for s in (f.get("fileName", ""), f.get("displayName", "")):
        found = re.findall(r"\d+\.\d+(?:\.\d+)*", re.sub(r"\.zip$", "", s, flags=re.I))
        if found:
            return found[-1]
    return f.get("displayName", "")


def build_messages(version, file_url, body, role_id=None, release_type=1):
    tag = {2: " (beta)", 3: " (alpha)"}.get(release_type, "")
    head = []
    if role_id:
        head.append("<@&%s>" % role_id)
    head.append("# %s %s is out!%s" % (ADDON_NAME, version, tag))
    footer = "\n\n📥 Update with the CurseForge app, or download it here: <%s>" % file_url
    text = "\n".join(head) + "\n\n" + body + footer

    # Blocks are paragraphs; a heading stays glued to the block after it.
    blocks = []
    for b in text.split("\n\n"):
        if blocks and re.fullmatch(r"#{2,3} [^\n]*", blocks[-1]):
            blocks[-1] += "\n" + b
        else:
            blocks.append(b)

    chunks, cur = [], ""
    for b in blocks:
        while len(b) > MAX_MSG:                       # one block too long for a message
            cut = b.rfind("\n", 0, MAX_MSG)
            if cut <= 0:
                cut = b.rfind(" ", 0, MAX_MSG)
            if cut <= 0:
                cut = MAX_MSG
            if cur:
                chunks.append(cur); cur = ""
            chunks.append(b[:cut].rstrip()); b = b[cut:].lstrip()
        if cur and len(cur) + 2 + len(b) > MAX_MSG:
            chunks.append(cur); cur = ""
        cur = cur + "\n\n" + b if cur else b
    if cur.strip():
        chunks.append(cur)
    return chunks


# ---------------------------------------------------------------------------
# HTTP
# ---------------------------------------------------------------------------
def http(method, url, headers=None, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    h = {"User-Agent": UA, "Accept": "application/json"}
    if data is not None:
        h["Content-Type"] = "application/json"
    h.update(headers or {})
    req = urllib.request.Request(url, data=data, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        raise SystemExit("%s %s -> HTTP %d: %s" % (method, url.split("?")[0], e.code, e.read()[:300]))


def cf(path):
    key = os.getenv("CF_API_KEY", "").strip().strip('"').strip("'")
    if not key:
        raise SystemExit("CF_API_KEY is empty: add the repository secret CF_API_KEY "
                         "(Settings > Secrets and variables > Actions > Secrets).")
    try:
        return http("GET", API + path, {"x-api-key": key})["data"]
    except SystemExit as e:
        if "HTTP 403" in str(e):
            raise SystemExit("CurseForge refused the API key (HTTP 403). The key is wrong, revoked, "
                             "or the secret holds something else. Key seen: %d characters, "
                             "starts with '%s', ends with '%s'. Compare with console.curseforge.com."
                             % (len(key), key[:4], key[-4:]))
        raise


def post_discord(chunks, role_id):
    hook = os.environ["DISCORD_WEBHOOK_URL"]
    bot = os.getenv("DISCORD_BOT_TOKEN")
    for i, content in enumerate(chunks):
        payload = {
            "content": content,
            "allowed_mentions": {"parse": [], "roles": [role_id] if (role_id and i == 0) else []},
        }
        msg = http("POST", hook + "?wait=true", payload=payload)
        if bot and msg.get("id"):
            # Publish to the servers that follow #announcements.
            try:
                http("POST", "https://discord.com/api/v10/channels/%s/messages/%s/crosspost"
                     % (msg["channel_id"], msg["id"]), {"Authorization": "Bot " + bot})
            except SystemExit as e:
                print("crosspost skipped:", e)


# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
def gh_output(key, value):
    out = os.getenv("GITHUB_OUTPUT")
    if out:
        with open(out, "a") as f:
            f.write("%s=%s\n" % (key, value))


def main():
    if len(sys.argv) == 3 and sys.argv[1] == "--preview":
        with open(sys.argv[2], encoding="utf-8") as f:
            body = html_to_discord(f.read())
        for i, c in enumerate(build_messages("1.4.4", "https://www.curseforge.com/wow/addons/tomomod-forever/files/0000000",
                                             body, os.getenv("DISCORD_ROLE_ID"))):
            print("----- message %d (%d chars) -----\n%s" % (i + 1, len(c), c))
        return

    state_file = os.getenv("STATE_FILE", ".cf-state/last_file_id")
    types = {int(t) for t in os.getenv("CF_RELEASE_TYPES", "1").split(",") if t.strip()}
    role_id = os.getenv("DISCORD_ROLE_ID") or None
    force = os.getenv("FORCE") == "1"

    mod = cf("/mods/%s" % PROJECT_ID)
    files = [f for f in mod.get("latestFiles", []) if f.get("releaseType") in types and f.get("isAvailable", True)]
    if not files:
        print("No file of release type %s found." % sorted(types)); gh_output("changed", "false"); return
    latest = max(files, key=lambda f: f["id"])

    last = None
    if os.path.exists(state_file):
        with open(state_file) as f:
            last = int(f.read().strip() or 0)

    if last is None and not force:
        print("First run: remembering file %d (%s) without posting." % (latest["id"], latest["displayName"]))
    elif latest["id"] <= (last or 0) and not force:
        print("Nothing new (last announced: %d)." % last); gh_output("changed", "false"); return
    else:
        changelog = cf("/mods/%s/files/%d/changelog" % (PROJECT_ID, latest["id"])) or ""
        body = html_to_discord(changelog) or "No changelog for this version."
        site = (mod.get("links") or {}).get("websiteUrl") or "https://www.curseforge.com/wow/addons/tomomod-forever"
        file_url = "%s/files/%d" % (site.rstrip("/"), latest["id"])
        chunks = build_messages(version_of(latest), file_url, body, role_id, latest.get("releaseType", 1))
        post_discord(chunks, role_id)
        print("Announced %s (file %d) in %d message(s)." % (latest["displayName"], latest["id"], len(chunks)))

    os.makedirs(os.path.dirname(state_file) or ".", exist_ok=True)
    with open(state_file, "w") as f:
        f.write(str(latest["id"]))
    gh_output("changed", "true")


if __name__ == "__main__":
    main()
