"""Packs src/ into a Roblox place file (BecomeARockstar.rbxlx) that opens directly in Studio."""

from itertools import count
from pathlib import Path
from xml.sax.saxutils import escape

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
OUTPUT = ROOT / "BecomeARockstar.rbxlx"

# (folder in src, script name, Roblox class)
LAYOUT = {
    "ReplicatedStorage": [("GameConfig", "ModuleScript")],
    "ServerScriptService": [
        ("DataManager", "ModuleScript"),
        ("GarageBuilder", "ModuleScript"),
        ("GameServer", "Script"),
    ],
    "StarterPlayerScripts": [
        ("UIKit", "ModuleScript"),
        ("BeatJudge", "ModuleScript"),
        ("Escalation", "ModuleScript"),
        ("HudUI", "ModuleScript"),
        ("MenuUI", "ModuleScript"),
        ("DrumClient", "LocalScript"),
    ],
}

_ids = count(1)


def ref() -> str:
    return f"RBX{next(_ids)}"


def script_item(folder: str, name: str, class_name: str) -> str:
    source = (SRC / folder / f"{name}.luau").read_text(encoding="utf-8")
    return (
        f'<Item class="{class_name}" referent="{ref()}"><Properties>'
        f'<string name="Name">{name}</string>'
        f'<ProtectedString name="Source">{escape(source)}</ProtectedString>'
        f"</Properties></Item>"
    )


def scripts_for(folder: str) -> str:
    return "".join(script_item(folder, name, cls) for name, cls in LAYOUT[folder])


def cframe(x: float, y: float, z: float) -> str:
    rotation = "<R00>1</R00><R01>0</R01><R02>0</R02><R10>0</R10><R11>1</R11><R12>0</R12><R20>0</R20><R21>0</R21><R22>1</R22>"
    return f'<CoordinateFrame name="CFrame"><X>{x}</X><Y>{y}</Y><Z>{z}</Z>{rotation}</CoordinateFrame>'


def part(class_name: str, name: str, size: tuple, y: float, color: int) -> str:
    sx, sy, sz = size
    return (
        f'<Item class="{class_name}" referent="{ref()}"><Properties>'
        f'<string name="Name">{name}</string>'
        '<bool name="Anchored">true</bool>'
        f"{cframe(0, y, 0)}"
        f'<Vector3 name="size"><X>{sx}</X><Y>{sy}</Y><Z>{sz}</Z></Vector3>'
        f'<Color3uint8 name="Color3uint8">{color}</Color3uint8>'
        "</Properties></Item>"
    )


def service(class_name: str, children: str = "") -> str:
    return f'<Item class="{class_name}" referent="{ref()}"><Properties><string name="Name">{class_name}</string></Properties>{children}</Item>'


def build() -> str:
    workspace = service(
        "Workspace",
        part("Part", "Baseplate", (2048, 16, 2048), -8, 0xFF5B5D69)
        + part("SpawnLocation", "SpawnLocation", (12, 1, 12), 0.5, 0xFFA3A2A5),
    )
    starter_player = (
        f'<Item class="StarterPlayer" referent="{ref()}"><Properties><string name="Name">StarterPlayer</string></Properties>'
        f'<Item class="StarterPlayerScripts" referent="{ref()}"><Properties><string name="Name">StarterPlayerScripts</string></Properties>'
        f"{scripts_for('StarterPlayerScripts')}</Item></Item>"
    )
    body = (
        workspace
        + service("ReplicatedStorage", scripts_for("ReplicatedStorage"))
        + service("ServerScriptService", scripts_for("ServerScriptService"))
        + starter_player
    )
    return (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">'
        f"{body}</roblox>\n"
    )


if __name__ == "__main__":
    OUTPUT.write_text(build(), encoding="utf-8")
    print(f"Wrote {OUTPUT}")
