#!/usr/bin/env python3
"""Painted card art for dishes, ingredients, stations, stages and campaigns.

Each picture is generated once with the sprite-gen skill (`gen --provider codex`, real
alpha) into raw/art-studies/icons-r5/<name>.png, then trimmed, squared and downscaled into
assets/textures/icons/<name>.png, where `Icons.painted(kind, id)` finds it. A picture that
already exists is skipped, so the run can be stopped and resumed; pass names to redo some
(`python3 -I tools/make_painted_icons.py dish-kebab station-grill`), `--list` to print them,
`--pack` to only rebuild the shipped files from the raw ones.
Run it alone and niced: one generation at a time (the laptop runs hot).
"""
import subprocess, sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw/art-studies/icons-r5"
OUT = ROOT / "assets/textures/icons"
GEN = Path.home() / ".claude/skills/sprite-gen/scripts/generate_sprite_image.py"
SIZE = 256

STYLE = (
    "Hand-painted game icon for a cosy Emirati street-food cooking game, in a warm gouache "
    "storybook illustration style: soft painterly shading, gentle highlights, appetising rich "
    "warm colours (sand, clay red, palm green, brass, cream), clean readable silhouette with a "
    "thin darker painted outline, seen from a slight three-quarter top view, a small soft contact "
    "shadow under it. ONE single subject, centred, filling about 80 percent of the square frame. "
    "Fully transparent background. No text, no letters, no numbers, no logos, no brand marks, no "
    "people, no hands, no border, no frame, no extra objects. Subject: "
)

ICONS = {
    # dishes (Data.MENU_ITEMS ids)
    "dish-chicken_tikka": "two metal skewers of grilled chicken tikka, golden-orange cubes with char marks, with pieces of green pepper and onion, resting on a round rustic ceramic plate with a lemon wedge",
    "dish-mutton_tikka": "two metal skewers of grilled mutton tikka, dark seared brown lamb cubes, on a round ceramic plate with a grilled tomato and parsley",
    "dish-kebab": "two skewers of minced-meat kofta kebab, long ridged browned shape, on a plate with a grilled tomato and onion slices",
    "dish-sandwich": "a tikka sandwich: grilled chicken pieces, salad and garlic sauce rolled in Arabic flatbread, the lower half wrapped in plain paper, the cut end showing the filling",
    "dish-shawarma": "a shawarma wrap: thin shaved roasted meat with pickles and garlic sauce in a rolled toasted flatbread, the lower half wrapped in plain paper",
    "dish-mixed": "a mixed grill platter on an oval metal tray: a chicken tikka skewer, a mutton tikka skewer and a kofta kebab over flatbread, with grilled tomato, onion, a green chilli and a small bowl of salad",
    "dish-salad": "a bowl of fresh Arabic salad: diced tomato, cucumber, parsley and onion with a lemon wedge",
    "dish-fries": "a paper cone of golden french fries",
    "dish-laban": "a tall glass of cold laban yoghurt drink, white and frothy, with a sprig of mint and condensation drops",
    "dish-soda": "a chilled plain red soda can with water drops, completely blank with no label",
    "dish-karak": "a small paper cup of karak chai, creamy brown milk tea with a curl of steam, a cardamom pod beside it",
    "dish-saffron_cake": "a slice of saffron milk cake, golden yellow and moist, with pistachio crumbs and saffron threads, on a small plate",
    "dish-sago_halwa": "a small bowl of sago halwa pudding, amber translucent pearls, topped with nuts",
    "dish-omani_halwa": "a small brass bowl of Omani halwa, dark glossy brown, topped with almonds and saffron threads",
    # stations (Data.STATIONS ids)
    "station-counter": "a wooden service counter with a clay-red and cream striped awning, a small brass order bell and a blank menu board",
    "station-grill": "a long charcoal mangal grill on legs with glowing coals and several meat skewers sizzling, with wisps of smoke",
    "station-doner": "a vertical shawarma rotisserie with a tall cone of roasted meat on a spit, a glowing heating element behind it and a carving knife",
    "station-fryer": "a stainless steel deep fryer with two wire baskets of golden fries lifted above the hot oil",
    "station-karak": "a karak tea station: a large brass tea urn with a tap, a stack of paper cups and a kettle on a small wooden counter",
    "station-sweets": "a glass display counter of Emirati sweets: saffron cake slices, bowls of halwa and a plate of dates, warmly lit",
    "station-juice": "a fresh juice bar: a citrus press, a blender and glass jugs of orange, pomegranate and lemon-mint juice with cut fruit",
    "station-coldbox": "a stainless steel commercial fridge with a glass door showing trays of meat and vegetables inside, with a frosty blue glow",
    "station-signage": "a glowing pink neon shop sign in the shape of a skewer over a flame, mounted on a dark wooden board",
    "station-lights": "a string of warm glowing festoon bulbs hung between two wooden poles, with a brass lantern",
    "station-music": "an Emirati hospitality corner: a brass dallah coffee pot, small finjan cups, a plate of dates and a smoking bakhoor incense burner on a low wooden table",
    "station-shade": "a cream canvas shade sail stretched over wooden poles, with a misting fan and a potted palm beneath it",
    "station-seating": "a small round cafe table with two teal wooden chairs and a patterned table mat",
    "station-majlis": "a traditional Emirati majlis seating corner: low red patterned floor cushions with armrests around a low table with a dallah coffee pot, on a carpet",
    "station-valet": "a valet parking stand: a small wooden podium with a board of hanging car keys beside a striped parking cone",
    "station-washroom": "a clean washroom corner: a ceramic hand basin with a brass tap, a soap dispenser, a folded towel and a small round mirror",
    "station-staffroom": "a staff room corner: a short row of metal lockers with green aprons hanging on hooks and a small wooden bench",
    "station-office": "a manager's desk with an open ledger book, a calculator, a desk lamp and a small safe",
    # stand stages (Data.PLOT_STAGES ids)
    "stage-cart": "a small wooden street food cart on two spoked wheels with a clay-red and cream striped canopy, a little grill on top and a hanging brass lantern",
    "stage-stall": "a market food stall with a wide clay-red and cream striped canopy on four wooden posts, a long counter with a grill, crates and lanterns",
    "stage-truck": "a teal vintage food truck with an open serving hatch, a striped awning and a small chimney",
    "stage-kiosk": "a small cream-walled kiosk building with a serving window under a striped awning and two cafe tables in front",
    "stage-restaurant": "a traditional Emirati restaurant building in sand-coloured plaster with one wind tower, a carved wooden door, arched windows, a striped awning and a small terrace with tables",
    "stage-flagship": "a grand two-storey Emirati flagship restaurant in sand-coloured plaster with two wind towers, a carved wooden mashrabiya balcony, an arched entrance, lanterns, palm trees and a wide terrace with tables",
    # campaigns (Data.MARKETING ids)
    "promo-samples": "a wooden serving board of small tasting bites: cubes of grilled chicken on toothpicks",
    "promo-social": "a smartphone showing a sizzling skewer with a play triangle and floating heart shapes, generic device with no logo",
    "promo-chat": "a smartphone with two blank chat bubbles and a small paper discount tag tied to it, generic device with no logo",
    "promo-maps": "a red map location pin standing on a folded paper city map beside a tiny food stall",
    "promo-blogger": "a camera on a small tripod with a ring light, pointed at a plate of grilled skewers",
    # ingredients (Data.INGREDIENTS ids)
    "ing-bread": "a stack of round Arabic flatbreads on a cloth",
    "ing-chicken": "a metal tray of raw chicken cubes in orange tikka marinade",
    "ing-mutton": "a metal tray of raw deep-red mutton cubes with a sprig of rosemary",
    "ing-mince": "a metal tray of raw minced meat kofta mix with chopped parsley and onion",
    "ing-veg": "a wooden crate of fresh vegetables: tomatoes, cucumbers, onions, green peppers and parsley",
    "ing-sauce": "two plain squeeze bottles of sauce, one white garlic sauce and one red chilli sauce, without labels",
    "ing-charcoal": "an open paper sack of black charcoal lumps with a few glowing embers, blank sack",
    "ing-yogurt": "a tub of fresh white yoghurt with a wooden spoon",
    "ing-drink": "a cardboard tray of six plain red soda cans, blank with no labels",
    "ing-karak": "a tin of loose black tea with cardamom pods and a small blank can of evaporated milk",
    "ing-fries": "a small sack of potatoes with a pile of cut raw fries",
    "ing-cake": "a whole golden saffron milk cake on a cake stand with one slice cut",
    "ing-sago": "a glass jar of white sago pearls with a wooden scoop",
    "ing-halwa": "a round decorated tin box of dark Omani halwa with the lid off",
}


def pack(name: str) -> bool:
    src = RAW / f"{name}.png"
    if not src.exists():
        return False
    im = Image.open(src).convert("RGBA")
    box = im.getchannel("A").point(lambda a: 255 if a > 12 else 0).getbbox()
    if box is None:
        print("  empty picture:", name)
        return False
    im = im.crop(box)
    side = int(max(im.size) / 0.92)  # a small even margin around the subject
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    OUT.mkdir(parents=True, exist_ok=True)
    canvas.resize((SIZE, SIZE), Image.LANCZOS).save(OUT / f"{name}.png", optimize=True)
    return True


def main() -> int:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--list" in sys.argv:
        print("\n".join(ICONS))
        return 0
    names = args or list(ICONS)
    unknown = [n for n in names if n not in ICONS]
    if unknown:
        print("unknown:", ", ".join(unknown))
        return 1
    RAW.mkdir(parents=True, exist_ok=True)
    failed = []
    for i, name in enumerate(names, 1):
        raw = RAW / f"{name}.png"
        if "--pack" not in sys.argv and (args or not raw.exists()):
            print(f"[{i}/{len(names)}] {name}", flush=True)
            done = subprocess.run([sys.executable, str(GEN), "--provider", "codex", "--transparent",
                                   "--prompt", STYLE + ICONS[name] + ".", "--out", str(raw)],
                                  capture_output=True, text=True)
            if done.returncode != 0 or not raw.exists():
                print("  FAILED:", (done.stderr or done.stdout).strip()[-300:], flush=True)
                failed.append(name)
                continue
        if not pack(name):
            failed.append(name)
    print("done:", len(names) - len(failed), "ok,", len(failed), "failed", failed, flush=True)
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
