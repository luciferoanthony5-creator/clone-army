"""The spreadsheet of everything a player can get and when they have it: python scripts/pace.py
Needs Studio open with the place. Runs scripts/pace.luau on the real rules and writes progression.xlsx.
--json <file>: use an answer saved before instead of asking Studio."""
import json, subprocess, sys
from pathlib import Path
from openpyxl import Workbook
from openpyxl.formatting.rule import DataBarRule
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

ROOT = Path(__file__).resolve().parent.parent
if "--json" in sys.argv:
    text = Path(sys.argv[sys.argv.index("--json") + 1]).read_text(encoding="utf8")
else:
    text = subprocess.run(["node", "scripts/steps.js", "edit @scripts/pace.luau"], cwd=ROOT, capture_output=True, text=True, encoding="utf8").stdout
if '{"' not in text:
    sys.exit("No answer from Studio: " + text[:400])
data = json.loads(text[text.index('{"'):text.rindex("}") + 1])

# Played for real by scripts/bot.luau in Studio, in minutes: kept in scripts/pace-measured.json
measured_file = ROOT / "scripts" / "pace-measured.json"
measured = json.loads(measured_file.read_text(encoding="utf8")) if measured_file.exists() else {}

HEAD = PatternFill("solid", fgColor="2F4BB8")
TINT = {"Weapon": "FFD9EA", "In the shop": "FFF0F7", "Camp": "FFE2C4", "Upgrade": "DCEBFF", "Clone": "D8F5DD", "Clone type": "D8F5DD", "Mutation": "EBDCFF", "Special clone": "EBDCFF",
        "Finishing move": "FFF3BF", "Move": "FFF3BF", "Egg": "CFF5F0", "Quest": "CFF5F0", "Goal": "E4E6EC"}
WORD = {"Clone": "Clone to buy", "Mutation": "Mutation (first one)", "Goal": "Long goal", "Weapon": "Weapon to buy", "In the shop": "New in the shop"}


def sheet(book, title, widths, head):
    s = book.create_sheet(title)
    s.append(head)
    for c, width in enumerate(widths, 1):
        s.column_dimensions[get_column_letter(c)].width = width
        cell = s.cell(1, c)
        cell.fill, cell.font = HEAD, Font(bold=True, color="FFFFFF")
        cell.alignment = Alignment(wrap_text=True, vertical="center")
    s.row_dimensions[1].height = 32
    s.freeze_panes = "A2"
    return s


book = Workbook()
book.remove(book.active)
s = sheet(book, "Everything in order", [6, 17, 32, 40, 42, 11, 13, 13, 13, 13], ["#", "What it is", "Item", "What it gives", "How you get it", "Cost (coins)", "Normal player has it after (min)", "Quick or lucky player (min)", "Slow or unlucky player (min)", "Minutes since the line before"])
items = [i for i in data["items"] if i["name"] not in ("NOT EVERYTHING",)]
ORDER = ["Camp", "Quest", "In the shop", "Weapon", "Clone type", "Move", "Finishing move"]
items.sort(key=lambda i: (round(i["middle"]), ORDER.index(i["kind"]) if i["kind"] in ORDER else 9))
for n, i in enumerate(items, 1):
    gives, how = data["about"].get(f'{i["kind"]}|{i["name"]}', ["", ""])
    if i["kind"] == "Goal":
        gives, how = {"Everything": ("every upgrade at its best, army full of Galaxy clones", "play on")}.get(i["name"], ("the strongest army there is", "cages of the crater"))
    if i["share"] < 1:
        how += f' (only {round(i["share"] * 100)}% of players got one)'
    r = n + 1
    s.append([n, WORD.get(i["kind"], i["kind"]), i["name"], gives, how, i["price"] or None, round(i["middle"] / 60, 1), round(i["fast"] / 60, 1), round(i["slow"] / 60, 1), round(i["middle"] / 60 - items[n - 2]["middle"] / 60, 1) if n > 1 else None])
    for c in range(1, 11):
        s.cell(r, c).fill = PatternFill("solid", fgColor=TINT.get(i["kind"], "FFFFFF"))
        s.cell(r, c).alignment = Alignment(wrap_text=c in (4, 5), vertical="top")
    s.cell(r, 3).font = Font(bold=True)
    s.cell(r, 6).number_format = "#,##0"
    for c in (7, 8, 9, 10):
        s.cell(r, c).number_format = "0.0"
s.auto_filter.ref = f"A1:J{len(items) + 1}"

at = {(i["kind"], i["name"]): i for i in items}
c = sheet(book, "The path", [8, 18, 34, 62, 16, 18, 18], ["Level", "Camp to beat", "What it unlocks (weapons are then bought in the shop)", "Upgrades to have first", "Cost of those upgrades", "Normal player is there after (min)", "Minutes since the level before"])
spent = set()
for n, chapter in enumerate(data["chapters"]):
    cost = 0
    for need in filter(None, chapter["needs"].split(", ")):
        name, level = need.rsplit(" ", 1)
        for step in range(1, int(level) + 1):
            if (name, step) not in spent:
                spent.add((name, step))
                cost += at[("Upgrade", f"{name} {step}")]["price"]
    when = 0 if n == 0 else at[("Camp", chapter["camp"])]["middle"] / 60
    c.append([chapter["level"], chapter["camp"], chapter["gives"], chapter["needs"] or "nothing", cost or None, round(when, 1), round(when - before, 1) if n else None])
    before = when
    for col in range(1, 8):
        c.cell(n + 2, col).alignment = Alignment(wrap_text=True, vertical="top")
    c.cell(n + 2, 5).number_format = "#,##0"
    c.cell(n + 2, 6).number_format = c.cell(n + 2, 7).number_format = "0.0"
c.conditional_formatting.add(f"G3:G{len(data['chapters']) + 1}", DataBarRule("num", 0, "max", color="6C8CFF"))

w = sheet(book, "Weapons", [17, 14, 30, 24, 13, 18, 18, 15, 15, 15, 12, 30, 18], ["Weapon", "Class", "What it is like", "Camp to beat first", "Price (coins)", "In the shop after (min)", "Normal player buys it after (min)", "Strength of one hit (sword = 1)", "Hits a second", "Strength a second (sword = 1)", "Reach (studs)", "Moves (the second at mastery 3)", "Finishing move"])
sword = data["weapons"][0]
for n, e in enumerate([data["fists"]] + data["weapons"], 2):
    bought = at.get(("Weapon", e["weapon"]))
    camp = next(c for c in data["chapters"] if c["level"] == e["level"])
    shop = at[("Camp", camp["camp"])]["middle"] / 60 if e["level"] else 0
    w.append([e["weapon"], e["class"], e["line"], f'{camp["camp"]} (level {e["level"]})' if e["level"] else "none", e["price"] or "free", round(shop, 1), round(bought["middle"] / 60, 1) if bought else 0,
              round(e["mult"] / sword["mult"], 2), round(1 / e["cooldown"], 2), None, e["range"], ", ".join(e["moves"]) or "none", e["ult"] or "none"])
    w.cell(n, 10).value = f"=H{n}*I{n}/(H$3*I$3)"
    w.cell(n, 10).number_format = "0.00"
    w.cell(n, 5).number_format = "#,##0"
    w.cell(n, 1).font = Font(bold=True)
    for c in range(1, 14):
        w.cell(n, c).alignment = Alignment(wrap_text=True, vertical="top")

x = sheet(book, "By luck or choice", [18, 22, 44, 50, 14, 20], ["What it is", "Item", "What it gives", "How you get it", "Cost (coins)", "Possible from (min)"])
for e in data["extra"]:
    level = next(c for c in data["chapters"] if c["level"] == e["level"])
    x.append([e["kind"], e["name"], e["gives"], e["how"], e.get("price"), round(at[("Camp", level["camp"])]["middle"] / 60, 1) if e["level"] else 0.4])

h = sheet(book, "How it was worked out", [44, 24, 24, 50], ["Checked against a real run in the game", "Calculated (min)", "Really played (min)", "Note"])
for key, real in measured.get("times", {}).items():
    kind, name = key.split("|")
    h.append([name, round(at[(kind, name)]["middle"] / 60, 1), real, None])
for line in [[], ["The times are calculated, not watched from real players."],
             ["A normal player: follows the Path window, buys what it names next, goes to the hardest camp they can beat and carries the cage home."],
             ["40 such players, five in each of the eight homes, were played through the game's real rules; some good, some slow. The table shows the middle one, and the ends that 1 in 10 pass."],
             ["Walking uses the real distances and speeds, with 10% extra for a good player and up to 60% for a slow one. Fight times come from fights measured in Studio."],
             ["Breaks, chatting, fights with other players and deaths by surprise are not in it, so most real players will be slower."],
             [measured.get("note", "")],
             ["Made by scripts/pace.py from the game's own numbers. Run it again after changing a price."]]:
    h.append(line)
book.save(ROOT / "progression.xlsx")
print(len(items), "lines in progression.xlsx")
