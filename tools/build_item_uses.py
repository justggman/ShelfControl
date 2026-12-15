"""Builds Data/ItemUses.lua: what an item is for, where the game's item class does not say it.

    python tools/build_item_uses.py <tables dir> <recipes.tsv> [--cache items.db] [--list] [--out file]

<tables dir> holds the game's tables as CSV (Item, ItemSparse, ItemEffect, ItemXItemEffect; see
tools/build_item_types.py). <recipes.tsv> is the recipe table (see tools/build_profession_reagents.py).
--cache names an SQLite file with the items the server sends and the tables do not hold (tables item_data
and item_effects, as wow_addons/bot/state/items.db on the maintainer's machine); without it those items
are left to the class rules. --list prints every item of the result by use instead of writing the file.

The game files a Philosopher's Stone under armor and a camp tent under "other consumables". What these
items are for is in other columns of the same tables, and this script reads it there:

  tools        the item counts as a profession tool (ItemSparse.TotemCategoryID: mining pick, blacksmith
               hammer, runed rods, Philosopher's Stone), or it is a gadget: it cannot be worn, its use is
               never used up and has a cooldown (the hearthstone, transporters, the torch, battle standards).
  camp         its use spell shares the cooldown of the WoW Forever camp (spell categories CAMP_CATEGORIES),
               or it is a camp item without that cooldown. CAMP_PURPOSES orders the items within the group.
  consumables  a trade good of the type "other" that is used up and that no recipe takes (poultices), or a
               stone a class conjures that the game files under armor (firestone, spellstone, mana agate).
  open         the game marks it as an item with loot inside (ItemSparse.Flags_0: lockboxes, crates, clams,
               bags of coins). The item cache does not hold that mark.

Quest items, keys, class reagents, mounts and pets are left out: the class rules already place them.
"""
import argparse
import collections
import csv
import sqlite3
import sys
from pathlib import Path

CAMP_CATEGORIES = {97, 2511}          # shared cooldown of camp buildings; campfire kits
CAMP_ITEMS = {211527, 278030, 288185}  # Cozy Sleeping Bag, Scarlet Banner, Adventurer's Tent
CAMP_PURPOSES = (
    (279981, 279961, 279974),  # campfires
    (279978, 288185, 211527, 279979),  # shelter and rest
    (278030, 279972, 279973, 279962, 279976),  # decoration
    (279965, 279966, 279967),  # fishing rack, hut, fish bowl
    (279957, 279970, 279982),  # food and drink
    (279940, 279949, 279950, 279951, 279956, 279960, 279968, 279969),  # camp services
    (279947, 279948, 279964),  # gathering
    (279938, 279941, 279943, 279944, 279945, 279952, 279955, 279959,
     279985, 279987, 279988, 279989, 279990),  # crafting stations
)
BIND_QUEST = 4
USE, LEARN = 0, 6                     # ItemEffect.TriggerType
CONSUMABLE, WEAPON, ARMOR, TRADE, MISC = 0, 2, 4, 7, 15    # item classes
CONJURED = 0x2                        # ItemSparse.Flags_0: made by a spell, gone when the player logs out
HAS_LOOT = 0x4                        # ItemSparse.Flags_0: opened with a right click for what is inside
# class:subclass pairs the gadget rule leaves alone: class reagents, pets, mounts
NOT_GADGETS = {(MISC, 1), (MISC, 2), (MISC, 5)}


def rows(path):
    with open(path, encoding="utf-8", newline="") as fh:
        yield from csv.DictReader(fh)


def num(value):
    return int(value) if value not in (None, "") else 0


def read_tables(tables):
    """item id -> { cls, sub, worn, bind, quest, totem, conjured, loot, name,
                   effects: [(trigger, charges, cooldown, category)] }"""
    kind = {int(r["ID"]): (int(r["ClassID"]), int(r["SubclassID"])) for r in rows(tables / "Item.csv")}
    spell_cooldown = collections.defaultdict(int)      # a use without a cooldown of its own has its spell's
    for r in rows(tables / "SpellCooldowns.csv"):
        spell = int(r["SpellID"])
        spell_cooldown[spell] = max(spell_cooldown[spell], num(r["RecoveryTime"]), num(r["CategoryRecoveryTime"]))
    effect = {int(r["ID"]): (num(r["TriggerType"]), num(r["Charges"]),
                             max(num(r["CoolDownMSec"]), num(r["CategoryCoolDownMSec"]), spell_cooldown[num(r["SpellID"])]),
                             num(r["SpellCategoryID"]))
              for r in rows(tables / "ItemEffect.csv")}
    effects = collections.defaultdict(list)
    for r in rows(tables / "ItemXItemEffect.csv"):
        if int(r["ItemEffectID"]) in effect:
            effects[int(r["ItemID"])].append(effect[int(r["ItemEffectID"])])
    items = {}
    for r in rows(tables / "ItemSparse.csv"):
        item = int(r["ID"])
        if item not in kind or not (r["Display_lang"] or "").strip():
            continue
        items[item] = {"cls": kind[item][0], "sub": kind[item][1], "worn": num(r["InventoryType"]) != 0,
                       "bind": num(r["Bonding"]), "quest": num(r["StartQuestID"]) != 0,
                       "totem": num(r["TotemCategoryID"]), "conjured": num(r["Flags_0"]) & CONJURED != 0,
                       "loot": num(r["Flags_0"]) & HAS_LOOT != 0,
                       "name": r["Display_lang"], "effects": effects.get(item, [])}
    return items


def read_cache(path, known):
    """The items only the server sends: the same records, without the columns the cache does not hold
    (profession tool, spell category, conjured, loot inside)."""
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    effects = collections.defaultdict(list)
    for e in con.execute("""select e.item_id, e.trigger_type, e.charges, e.cooldown_ms, e.category_cooldown_ms,
                                   s.cooldown_ms as spell_ms, s.category_cooldown_ms as spell_category_ms
                            from item_effects e left join spells s on s.spell_id = e.spell_id"""):
        effects[e["item_id"]].append((e["trigger_type"] or 0, e["charges"] or 0,
                                      max(e["cooldown_ms"] or 0, e["category_cooldown_ms"] or 0,
                                          e["spell_ms"] or 0, e["spell_category_ms"] or 0), 0))
    items = {}
    for d in con.execute("select * from item_data where name_en is not null and name_en != ''"):
        item = d["item_id"]
        if item in known or d["class_id"] is None:
            continue
        bind = (d["bonding"] or "").lower()
        items[item] = {"cls": d["class_id"], "sub": d["subclass_id"] or 0, "worn": bool(d["inventory_type"]),
                       "bind": BIND_QUEST if "quest" in bind or "задани" in bind else 0,
                       "quest": bool(d["start_quest_id"]), "totem": 0, "conjured": False, "loot": False,
                       "name": d["name_en"],
                       "effects": effects.get(item, [])}
    return items


def reagents(recipes_path):
    used = set()
    with open(recipes_path, encoding="utf-8") as fh:
        for row in csv.DictReader(fh, delimiter="\t"):
            for part in (row.get("reagents(item:count)") or "").split(";"):
                if part.strip():
                    used.add(int(part.split(":")[0]))
    return used


def use_of(item, it, in_recipes):
    """The use of one item, or None when its class already says it."""
    uses = [e for e in it["effects"] if e[0] == USE]
    if item in CAMP_ITEMS or any(e[3] in CAMP_CATEGORIES for e in uses):
        return "camp"
    kind = (it["cls"], it["sub"])
    spent = any(e[1] < 0 for e in uses)
    if it["totem"] and kind != (MISC, 1) and not spent:
        return "tools"
    if it["bind"] == BIND_QUEST or it["quest"]:
        return None
    if it["loot"]:
        return "open"
    if (it["cls"] in (CONSUMABLE, MISC, WEAPON, ARMOR) and kind not in NOT_GADGETS and not it["worn"]
            and not spent and not it["conjured"] and item not in in_recipes
            and any(e[1] == 0 and e[2] > 0 for e in uses) and not any(e[0] == LEARN for e in it["effects"])):
        return "tools"
    if it["cls"] in (WEAPON, ARMOR) and not it["worn"] and it["conjured"]:
        return "consumables"
    if kind == (TRADE, 11) and spent and item not in in_recipes:
        return "consumables"
    return None


def build(tables, recipes_path, cache=None):
    items = read_tables(tables)
    if cache:
        items.update(read_cache(cache, items))
    in_recipes = reagents(recipes_path)
    table = {}
    for item, it in items.items():
        use = use_of(item, it, in_recipes)
        if use:
            table[item] = use
    return table, items


def render(table, sources):
    lines = [
        "-- Generated by tools/build_item_uses.py from " + sources + ". Do not edit by hand.",
        "-- itemID -> what the item is for, where the game's item class does not say it (game data):",
        "--   tools        a profession tool (the game's own mark: pick, hammer, runed rod, Philosopher's Stone),",
        "--                or a gadget: cannot be worn, its use is never used up and has a cooldown;",
        "--   camp         a building, kit or reusable accessory for the WoW Forever camp;",
        "--   consumables  a trade good of the type \"other\" that is used up and that no recipe takes, or a stone",
        "--                a class conjures that the game files under armor;",
        "--   open         the game marks it as an item with loot inside (lockboxes, crates, clams).",
        "local _, ns = ...",
        "ns.ITEM_USE = {",
    ]
    for item in sorted(table):
        lines.append(f"  [{item}] = \"{table[item]}\",")
    lines.append("}")
    purpose = {item: rank for rank, group in enumerate(CAMP_PURPOSES, 1) for item in group}
    lines.append("-- Sort the one Camp group by purpose, then by the usual item order.")
    lines.append("ns.CAMP_ORDER = {")
    for item in sorted(purpose):
        if table.get(item) == "camp":
            lines.append(f"  [{item}] = {purpose[item]},")
    lines.append("}")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("tables", type=Path)
    ap.add_argument("recipes", type=Path)
    ap.add_argument("--cache", type=Path)
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--out", type=Path, default=Path(__file__).resolve().parent.parent / "Data" / "ItemUses.lua")
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    table, items = build(args.tables, args.recipes, args.cache)
    counts = collections.Counter(table.values())
    if args.list:
        for use in sorted(counts):
            print(f"== {use} ({counts[use]})")
            for item in sorted(i for i in table if table[i] == use):
                it = items[item]
                print(f"  {item:>7} [{it['cls']}:{it['sub']}] {it['name']}")
    else:
        sources = "the game tables and " + args.recipes.name + (" and the client's item cache" if args.cache else "")
        args.out.write_text(render(table, sources), encoding="utf-8", newline="\n")
        print(f"{args.out}: {len(table)} items ({', '.join(f'{k} {v}' for k, v in sorted(counts.items()))})")
