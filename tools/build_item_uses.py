"""Builds Data/ItemUses.lua: what an item is for, where the game's item class does not say it.

    python tools/build_item_uses.py <tables dir> <recipes.tsv> [--cache items.db] [--list] [--out file]

<tables dir> holds the game's tables as CSV (Item, ItemSparse, ItemEffect, ItemXItemEffect, SpellEffect,
SpellItemEnchantment, SkillLine; see tools/build_item_types.py). <recipes.tsv> is the recipe table (see tools/build_profession_reagents.py).
--cache names an SQLite file with the items the server sends and the tables do not hold (tables item_data
and item_effects, as wow_addons/bot/state/items.db on the maintainer's machine); without it those items
are left to the class rules. --list prints every item of the result by use instead of writing the file.

The game files a Philosopher's Stone under armor and a camp tent under "other consumables". What these
items are for is in other columns of the same tables, and this script reads it there:

  tools        the item counts as a profession tool (ItemSparse.TotemCategoryID: mining pick, blacksmith
               hammer, runed rods, Philosopher's Stone), or it is a gadget: it cannot be worn, its use is
               never used up and has a cooldown (the hearthstone, transporters, the torch, battle standards),
               or it is a lure: its use puts on a tool an enchantment that raises a profession's skill
               (fishing lures). SKILL_TOOL names the type of the tool it goes with (TOOL_KIN).
  camp         its use spell shares the cooldown of the WoW Forever camp (spell categories CAMP_CATEGORIES),
               or it is a camp item without that cooldown. CAMP_PURPOSES orders the items within the group.
  consumables  a trade good of the type "other" that is used up and that no recipe takes (poultices), or a
               stone a class conjures that the game files under armor (firestone, spellstone, mana agate).
  open         the game marks it as an item with loot inside (ItemSparse.Flags_0: lockboxes, crates, clams,
               bags of coins). The item cache does not hold that mark.

Quest items, keys, class reagents, mounts and pets are left out: the class rules already place them.

What a consumable does (CONSUMABLE_ORDER) is read from the effects of its use spell and the spells it
triggers (SpellEffect; for the items only the server sends, the cache's spell_effects). PURPOSES lists the
purposes in the order of the bag: in a fight, then preparing for one, then provisions. purpose_of says which
effects make each; an item none of them fits gets no entry and the add-on files it by its type. The amount
(the healing, the mana, the regeneration, the drink) orders the items of one purpose, weak to strong.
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
# A lure raises the skill of a profession (SkillLine.CategoryID 9 secondary, 11 primary) while it is on the
# tool; the tool is of this item type.
PROFESSION_CATEGORIES = {9, 11}
SKILL_TOOL = {356: "2:20"}            # fishing -> fishing poles

# Spell effects (SpellEffect.Effect) and auras (EffectAura) that say what a consumable is for.
APPLY_AURA, HEAL, TRIGGER, ENERGIZE, ENCHANT, ENCHANT_TEMP, INEBRIATE, HEAL_PCT, ENERGIZE_PCT = 6, 10, 64, 30, 53, 54, 100, 136, 137
TRIGGERS = {23, 226, 227}             # periodic auras that cast another spell
MANA = 0                              # EffectMiscValue of an energize: the power
MOD_SKILL = 30                        # aura: a skill raised by its base points
FOOD = {20, 84}                       # health regenerated while sitting
DRINK = {21, 85}                      # mana regenerated (in an elixir 85 is a buff: mana every 5 seconds)
UTILITY = {17, 19, 44, 82, 104, 105}  # see stealth, see invisible, track, breathe and walk on water, fall slowly
# what a buff of the character raises: stats, spell power, resistances, health, attack power, healing, armor,
# regeneration in combat, crit, damage done
BUFFS = {13, 22, 29, 34, 52, 55, 57, 79, 99, 124, 135, 161, 189, 240, 290, 342, 418, 674}
SUB_POTION, SUB_ELIXIR, SUB_FLASK, SUB_SCROLL, SUB_FOOD, SUB_BANDAGE = 1, 2, 3, 4, 5, 7
# (purpose, its tier): the order in the bag. A tier is the type whose group holds the purpose.
PURPOSES = (
    ("heal", "0:1"), ("bandage", "0:1"), ("mana", "0:1"), ("tonic", "0:1"), ("tactical", "0:1"),
    ("buff", "0:2"), ("utility", "0:2"), ("gear", "0:2"),
    ("food", "0:5"), ("food_drink", "0:5"), ("water", "0:5"), ("alcohol", "0:5"),
)
RANK = {name: rank for rank, (name, _) in enumerate(PURPOSES, 1)}
AMOUNT_MAX = 99999


def rows(path):
    with open(path, encoding="utf-8", newline="") as fh:
        yield from csv.DictReader(fh)


def num(value):
    return int(value) if value not in (None, "") else 0


def read_tables(tables):
    """item id -> { cls, sub, worn, bind, quest, totem, conjured, loot, name, ilvl,
                   effects: [(trigger, charges, cooldown, category, spell)] }"""
    kind = {int(r["ID"]): (int(r["ClassID"]), int(r["SubclassID"])) for r in rows(tables / "Item.csv")}
    spell_cooldown = collections.defaultdict(int)      # a use without a cooldown of its own has its spell's
    for r in rows(tables / "SpellCooldowns.csv"):
        spell = int(r["SpellID"])
        spell_cooldown[spell] = max(spell_cooldown[spell], num(r["RecoveryTime"]), num(r["CategoryRecoveryTime"]))
    effect = {int(r["ID"]): (num(r["TriggerType"]), num(r["Charges"]),
                             max(num(r["CoolDownMSec"]), num(r["CategoryCoolDownMSec"]), spell_cooldown[num(r["SpellID"])]),
                             num(r["SpellCategoryID"]), num(r["SpellID"]))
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
                       "name": r["Display_lang"], "ilvl": num(r["ItemLevel"]), "effects": effects.get(item, [])}
    return items


def read_spells(tables, cache=None):
    """spell id -> [(effect, aura, base points, misc value, triggered spell)]; the tables first, then the
    spells only the cache holds."""
    spells = collections.defaultdict(list)
    for r in rows(tables / "SpellEffect.csv"):
        spells[int(r["SpellID"])].append((num(r["Effect"]), num(r["EffectAura"]), float(r["EffectBasePointsF"] or 0),
                                          num(r["EffectMiscValue_0"]), num(r["EffectTriggerSpell"])))
    if cache:
        con = sqlite3.connect(f"file:{cache}?mode=ro", uri=True)
        extra = collections.defaultdict(list)
        for e in con.execute("select spell_id, effect, aura, base_points, misc_value, trigger_spell from spell_effects"):
            if e[0] not in spells:
                extra[e[0]].append((e[1] or 0, e[2] or 0, float(e[3] or 0), e[4] or 0, e[5] or 0))
        spells.update(extra)
    return spells


def read_lures(tables, spells):
    """enchantment id -> (the item type of the tool it goes with, how much skill it gives), for the
    enchantments that raise a profession's skill while they are on (SpellItemEnchantment effect 3: a spell
    while equipped)."""
    professions = {int(r["ID"]) for r in rows(tables / "SkillLine.csv") if num(r["CategoryID"]) in PROFESSION_CATEGORIES}
    lures = {}
    for r in rows(tables / "SpellItemEnchantment.csv"):
        for i in range(3):
            if num(r[f"Effect_{i}"]) != 3:
                continue
            for effect, aura, points, misc, _ in spells.get(num(r[f"EffectArg_{i}"]), []):
                if effect == APPLY_AURA and aura == MOD_SKILL and misc in professions and misc in SKILL_TOOL:
                    lures[int(r["ID"])] = (SKILL_TOOL[misc], int(points))
    return lures


def use_effects(it, spells):
    """The effects of the item's use spells and of the spells they trigger (two steps deep)."""
    out, seen = [], set()

    def walk(spell, depth):
        if spell in seen:
            return
        seen.add(spell)
        for e in spells.get(spell, []):
            out.append(e)
            if e[4] and depth < 2 and (e[0] == TRIGGER or (e[0] == APPLY_AURA and e[1] in TRIGGERS)):
                walk(e[4], depth + 1)

    for e in it["effects"]:
        if e[0] == USE and len(e) > 4:
            walk(e[4], 0)
    return out


def lure_of(it, spells, lures):
    """(the type of the tool a lure goes with, skill it gives), or None."""
    for effect, _, _, misc, _ in use_effects(it, spells):
        if effect == ENCHANT_TEMP and misc in lures:
            return lures[misc]
    return None


def purpose_of(it, effs):
    """(purpose, amount) of a consumable by what its use does, or None when nothing here fits."""
    sub = it["sub"]
    auras = {e[1] for e in effs if e[0] == APPLY_AURA}
    kinds = {e[0] for e in effs}

    def amount(test):
        return min(AMOUNT_MAX, int(sum(e[2] for e in effs if test(e))))

    if sub == SUB_BANDAGE:
        return "bandage", amount(lambda e: e[0] == APPLY_AURA and e[1] == 8)
    if kinds & {ENCHANT, ENCHANT_TEMP}:
        return "gear", 0
    food = auras & FOOD
    # outside food and drink the mana aura is a drink only as a drink spell is made (triggered, with no buff
    # but spirit); else it is a buff (an elixir's or a scroll's mana every 5 seconds)
    drink = auras & DRINK
    if sub != SUB_FOOD and not food and 21 not in auras and (TRIGGER not in kinds or auras & BUFFS - {29, 85}):
        drink = set()
    if food:
        return ("food_drink" if drink else "food"), amount(lambda e: e[0] == APPLY_AURA and e[1] in FOOD)
    heal = any(e[0] in (HEAL, HEAL_PCT) for e in effs)
    mana = any(e[0] in (ENERGIZE, ENERGIZE_PCT) and e[3] == MANA for e in effs)
    healed = amount(lambda e: e[0] == HEAL)
    gained = amount(lambda e: e[0] == ENERGIZE and e[3] == MANA)
    if heal and mana:
        return "tonic", min(AMOUNT_MAX, healed + gained)
    if heal:
        return "heal", healed
    if mana:
        return "mana", gained
    if drink:
        return "water", amount(lambda e: e[0] == APPLY_AURA and e[1] in DRINK)
    if INEBRIATE in kinds:
        return ("buff", 0) if auras & BUFFS else ("alcohol", amount(lambda e: e[0] == INEBRIATE))
    if sub == SUB_POTION and (auras or kinds - {3}):
        return "tactical", 0
    if auras & UTILITY and not auras & BUFFS:
        return "utility", 0
    if (sub in (SUB_ELIXIR, SUB_FLASK, SUB_SCROLL) and auras) or auras & BUFFS:
        return "buff", 0
    return None


def read_cache(path, known):
    """The items only the server sends: the same records, without the columns the cache does not hold
    (profession tool, spell category, conjured, loot inside)."""
    con = sqlite3.connect(f"file:{path}?mode=ro", uri=True)
    con.row_factory = sqlite3.Row
    effects = collections.defaultdict(list)
    for e in con.execute("""select e.item_id, e.trigger_type, e.charges, e.cooldown_ms, e.category_cooldown_ms,
                                   e.spell_id, s.cooldown_ms as spell_ms, s.category_cooldown_ms as spell_category_ms
                            from item_effects e left join spells s on s.spell_id = e.spell_id"""):
        effects[e["item_id"]].append((e["trigger_type"] or 0, e["charges"] or 0,
                                      max(e["cooldown_ms"] or 0, e["category_cooldown_ms"] or 0,
                                          e["spell_ms"] or 0, e["spell_category_ms"] or 0), 0, e["spell_id"] or 0))
    items = {}
    for d in con.execute("select * from item_data where name_en is not null and name_en != ''"):
        item = d["item_id"]
        if item in known or d["class_id"] is None:
            continue
        bind = (d["bonding"] or "").lower()
        items[item] = {"cls": d["class_id"], "sub": d["subclass_id"] or 0, "worn": bool(d["inventory_type"]),
                       "bind": BIND_QUEST if "quest" in bind or "задани" in bind else 0,
                       "quest": bool(d["start_quest_id"]), "totem": 0, "conjured": False, "loot": False,
                       "name": d["name_en"], "ilvl": d["item_level"] or 0,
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


def use_of(item, it, in_recipes, lure=None):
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
    if lure:
        return "tools"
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
    spells = read_spells(tables, cache)
    lures = read_lures(tables, spells)
    in_recipes = reagents(recipes_path)
    table, kin, order = {}, {}, {}
    for item, it in items.items():
        lure = lure_of(it, spells, lures)
        use = use_of(item, it, in_recipes, lure)
        if use:
            table[item] = use
        if use == "tools" and lure:
            kin[item] = lure
        if use in (None, "consumables") and (it["cls"] == CONSUMABLE or use == "consumables"):
            found = purpose_of(it, use_effects(it, spells))
            if found:
                order[item] = found
    return table, items, kin, order


def render(table, sources, kin, order):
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
    lines.append("-- A lure stands by the tool it goes with, weaker first: itemID -> { the item type (class:subclass)")
    lines.append("-- of that tool, the skill it gives }.")
    lines.append("ns.TOOL_KIN = {")
    for item in sorted(kin):
        lines.append(f"  [{item}] = {{ \"{kin[item][0]}\", {kin[item][1]} }},")
    lines.append("}")
    lines.append("-- What a consumable does, by the effects of its use: itemID -> purpose * 100000 + amount. Purposes")
    lines.append("-- in the order of the bag, with the type whose group holds them:")
    for rank, (name, tier) in enumerate(PURPOSES, 1):
        lines.append(f"--   {rank:>2} {name:<11} {tier}")
    lines.append("-- The amount (healing, mana, regeneration, drink; 0 where there is none) orders one purpose weak to strong.")
    lines.append("ns.CONSUMABLE_ORDER = {")
    for item in sorted(order):
        name, amount = order[item]
        lines.append(f"  [{item}] = {RANK[name] * 100000 + amount},")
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
    table, items, kin, order = build(args.tables, args.recipes, args.cache)
    counts = collections.Counter(table.values())
    purposes = collections.Counter(name for name, _ in order.values())
    if args.list:
        for use in sorted(counts):
            print(f"== {use} ({counts[use]})")
            for item in sorted(i for i in table if table[i] == use):
                it = items[item]
                print(f"  {item:>7} [{it['cls']}:{it['sub']}] {it['name']}")
        for name, _ in PURPOSES:
            print(f"== {name} ({purposes[name]})")
            for item in sorted((i for i in order if order[i][0] == name), key=lambda i: (order[i][1], items[i]["ilvl"], i)):
                it = items[item]
                print(f"  {item:>7} [{it['cls']}:{it['sub']}] {order[item][1]:>5} {it['name']}")
    else:
        sources = "the game tables and " + args.recipes.name + (" and the client's item cache" if args.cache else "")
        args.out.write_text(render(table, sources, kin, order), encoding="utf-8", newline="\n")
        print(f"{args.out}: {len(table)} items ({', '.join(f'{k} {v}' for k, v in sorted(counts.items()))}), "
              f"lures {len(kin)}, consumables {len(order)}")
