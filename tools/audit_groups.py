"""Runs the add-on's built-in group rules over every item of the game and prints where each type of item
goes, so that a wrong rule shows as a line that does not belong.

    python tools/audit_groups.py <tables dir> [--lang ruRU] [--examples 4] [--group misc] [--cache items.db]

<tables dir> holds the game's tables as CSV (see tools/build_item_types.py); --lang names the items in
another language of that export. --cache adds the items the server sends and the tables do not hold
(see tools/build_item_uses.py); their names are Russian when the file has them. The rules are the add-on's
own file (Logic/Groups.lua, loaded by tests/harness.lua in Lua 5.1), so the Python environment needs lupa.

Printed, for every item class and subclass: how many items go to which group, with a few names. The group
of an item can depend on more than its type - its quality, vendor price and binding, what it is for
(Data/ItemUses.lua) and the profession whose recipes use it - so one type may fill several lines.
--group prints only the types that reach that group, with every item's number.

An item that starts a quest counts as a quest item, as the bag slot says in the game. What the tables
cannot tell is left out: the game marks some other items as quest items only in the bag slot.
"""
import argparse
import csv
import sqlite3
import sys
from collections import defaultdict
from pathlib import Path

from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parent.parent
PURE = [r"Locales\enUS.lua", r"Locales\ruRU.lua", r"Locales\Locales.lua", r"Core\Core.lua", r"Core\DB.lua",
        r"Data\ProfessionReagents.lua", r"Data\ItemUses.lua", r"Logic\Groups.lua"]


def rows(path):
    with open(path, encoding="utf-8", newline="") as fh:
        yield from csv.DictReader(fh)


def load_rules():
    """The add-on's group rules: (function giving an item's group, function giving a group's section)."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    toc = next(ROOT.glob("*.toc")).name
    harness = (ROOT / "tests" / "harness.lua").read_text(encoding="utf-8")
    lua.execute("local f = assert(loadstring(...)); return f", harness)(str(ROOT), toc, " ".join(PURE))
    lua.globals().LoadAddon()
    group_of = lua.eval("""function(id, cls, sub, q, sell, bind, quest, slotless)
        return addonNS.Groups.BaseGroup({ id = id, cls = cls, sub = sub, q = q, sell = sell, bind = bind,
                                          quest = quest, slotless = slotless })
    end""")
    return group_of, lua.globals().addonNS.Groups.SectionOf


# how the cache file words an item's binding -> the game's bind type
CACHE_BIND = {"при поднятии": 1, "при надевании": 2, "при использовании": 3, "предмет задания": 4}


def cache_items(path, known):
    """(item, class, subclass, quality, vendor price, bind, starts a quest, cannot be worn, name) of the
    items of the cache file that the tables do not hold."""
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    for d in con.execute("select * from item_data where class_id is not null and name_en is not null and name_en != ''"):
        if d["item_id"] not in known:
            yield (d["item_id"], d["class_id"], d["subclass_id"] or 0, d["quality"] or 0, d["sell_price"] or 0,
                   CACHE_BIND.get(d["bonding"] or "", 0), bool(d["start_quest_id"]), not d["inventory_type"],
                   d["name_ru"] or d["name_en"])


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("tables", type=Path)
    ap.add_argument("--lang", default="enUS")
    ap.add_argument("--examples", type=int, default=4)
    ap.add_argument("--group")
    ap.add_argument("--cache", type=Path)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")

    tables = args.tables
    local = tables if args.lang == "enUS" else tables / args.lang
    class_name = {int(r["ClassID"]): r["ClassName_lang"] for r in rows(local / "ItemClass.csv")}
    sub_name = {(int(r["ClassID"]), int(r["SubClassID"])): r["VerboseName_lang"] or r["DisplayName_lang"]
                for r in rows(local / "ItemSubClass.csv")}
    names = {int(r["ID"]): r["Display_lang"] for r in rows(local / "ItemSparse.csv")}
    kind = {int(r["ID"]): (int(r["ClassID"]), int(r["SubclassID"])) for r in rows(tables / "Item.csv")}

    group_of, section_of = load_rules()
    by_type = defaultdict(lambda: defaultdict(list))      # (class, subclass) -> group -> [item id]
    total, seen = 0, set()
    for r in rows(tables / "ItemSparse.csv"):
        item = int(r["ID"])
        if not (r["Display_lang"] or "").strip() or item not in kind:
            continue
        cls, sub = kind[item]
        group = group_of(item, cls, sub, int(r["OverallQualityID"]), int(r["SellPrice"]), int(r["Bonding"]),
                         int(r["StartQuestID"]) != 0, int(r["InventoryType"]) == 0)
        by_type[(cls, sub)][group].append(item)
        seen.add(item)
        total += 1
    if args.cache:
        for item, cls, sub, quality, sell, bind, quest, slotless, name in cache_items(args.cache, seen):
            names[item] = name
            by_type[(cls, sub)][group_of(item, cls, sub, quality, sell, bind, quest, slotless)].append(item)
            total += 1

    def label(item):
        return (names.get(item) or "?") + (f" #{item}" if args.group else "")

    shown = 0
    for (cls, sub) in sorted(by_type):
        groups = by_type[(cls, sub)]
        if args.group and args.group not in groups:
            continue
        count = sum(len(v) for v in groups.values())
        print(f"{class_name.get(cls, cls)} / {sub_name.get((cls, sub), sub)}  [{cls}:{sub}]  {count}")
        for group, items in sorted(groups.items(), key=lambda kv: -len(kv[1])):
            if args.group and group != args.group:
                continue
            shown += len(items)
            some = items if args.group else items[:args.examples]
            print(f"    {group + ' (' + section_of(group) + ')':<28}{len(items):>6}   " + "; ".join(label(i) for i in some))
    print(f"\nitems with a name: {total}" + (f", in «{args.group}»: {shown}" if args.group else ""))
    if not args.group:
        totals = defaultdict(int)
        for groups in by_type.values():
            for group, items in groups.items():
                totals[group] += len(items)
        print("by group: " + ", ".join(f"{g} {n}" for g, n in sorted(totals.items(), key=lambda kv: -kv[1])))


if __name__ == "__main__":
    main()
