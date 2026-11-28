"""
build_rbxlx.py
Genera DBZ_Training.rbxlx listo para abrir directamente en Roblox Studio (doble clic -> F5 Play).
Empaqueta todos los scripts Luau de src/ y construye la Arena Dojo DBZ en 3D.
"""

from __future__ import annotations

import math
import pathlib
import xml.etree.ElementTree as ET

ROOT_DIR = pathlib.Path(__file__).resolve().parent
SRC_DIR = ROOT_DIR / "src"
OUT_FILE = ROOT_DIR / "DBZ_Training.rbxlx"

# Roblox Enum.Material integer tokens (verificados)
MAT_SMOOTH_PLASTIC = 272
MAT_NEON = 288
MAT_WOOD_PLANKS = 528
MAT_MARBLE = 784
MAT_SLATE = 800
MAT_CONCRETE = 816
MAT_GRASS = 1280

# Roblox Enum.PartType integer tokens
SHAPE_BALL = 0
SHAPE_BLOCK = 1
SHAPE_CYLINDER = 2

_ref_counter = 0


def next_ref() -> str:
    global _ref_counter
    _ref_counter += 1
    return f"RBX{_ref_counter:08X}"


def color3uint8(r: int, g: int, b: int) -> int:
    return (0xFF << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)


def rot_matrix(rx_deg: float = 0.0, ry_deg: float = 0.0, rz_deg: float = 0.0) -> tuple[float, ...]:
    """Devuelve R00..R22 para Rx(rx) * Ry(ry) * Rz(rz) (igual que CFrame.Angles)."""
    rx = math.radians(rx_deg)
    ry = math.radians(ry_deg)
    rz = math.radians(rz_deg)

    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)

    # Rx * Ry * Rz
    r00 = cy * cz
    r01 = -cy * sz
    r02 = sy

    r10 = cx * sz + sx * sy * cz
    r11 = cx * cz - sx * sy * sz
    r12 = -sx * cy

    r20 = sx * sz - cx * sy * cz
    r21 = sx * cz + cx * sy * sz
    r22 = cx * cy

    return (r00, r01, r02, r10, r11, r12, r20, r21, r22)


def xml_escape_text(text: str) -> str:
    return (
        text.replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
    )


def cdata(text: str) -> str:
    # Evita cierres accidentales de CDATA
    safe = text.replace("]]>", "]]]]><![CDATA[>")
    return f"<![CDATA[{safe}]]>"


def cframe_xml(x: float, y: float, z: float, rot: tuple[float, ...] | None = None) -> str:
    if rot is None:
        rot = (1, 0, 0, 0, 1, 0, 0, 0, 1)
    r00, r01, r02, r10, r11, r12, r20, r21, r22 = rot
    return (
        f'<CoordinateFrame name="CFrame">'
        f"<X>{x:.4f}</X><Y>{y:.4f}</Y><Z>{z:.4f}</Z>"
        f"<R00>{r00:.6f}</R00><R01>{r01:.6f}</R01><R02>{r02:.6f}</R02>"
        f"<R10>{r10:.6f}</R10><R11>{r11:.6f}</R11><R12>{r12:.6f}</R12>"
        f"<R20>{r20:.6f}</R20><R21>{r21:.6f}</R21><R22>{r22:.6f}</R22>"
        f"</CoordinateFrame>"
    )


def color3_xml(name: str, r: int, g: int, b: int) -> str:
    return f'<Color3 name="{name}"><R>{r/255:.4f}</R><G>{g/255:.4f}</G><B>{b/255:.4f}</B></Color3>'


def part_xml(
    name: str,
    pos: tuple[float, float, float],
    size: tuple[float, float, float],
    rgb: tuple[int, int, int],
    material: int = MAT_SMOOTH_PLASTIC,
    shape: int = SHAPE_BLOCK,
    rot_deg: tuple[float, float, float] = (0.0, 0.0, 0.0),
    transparency: float = 0.0,
    can_collide: bool = True,
    class_name: str = "Part",
    extra_props: str = "",
    children: str = "",
) -> tuple[str, str]:
    ref = next_ref()
    rot = rot_matrix(*rot_deg)
    c_int = color3uint8(*rgb)
    xml = (
        f'<Item class="{class_name}" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f'    <bool name="Anchored">true</bool>\n'
        f'    <bool name="CanCollide">{"true" if can_collide else "false"}</bool>\n'
        f'    <Color3uint8 name="Color3uint8">{c_int}</Color3uint8>\n'
        f"    {cframe_xml(pos[0], pos[1], pos[2], rot)}\n"
        f'    <token name="Material">{material}</token>\n'
        f'    <Vector3 name="size"><X>{size[0]:.4f}</X><Y>{size[1]:.4f}</Y><Z>{size[2]:.4f}</Z></Vector3>\n'
        f'    <token name="shape">{shape}</token>\n'
        f'    <float name="Transparency">{transparency:.3f}</float>\n'
        f'    <token name="TopSurface">0</token>\n'
        f'    <token name="BottomSurface">0</token>\n'
        f"{extra_props}"
        f"  </Properties>\n"
        f"{children}"
        f"</Item>\n"
    )
    return xml, ref


def script_xml(class_name: str, name: str, rel_path: str) -> str:
    source = (SRC_DIR / rel_path).read_text(encoding="utf-8")
    ref = next_ref()
    disabled_prop = "" if class_name == "ModuleScript" else '    <bool name="Disabled">false</bool>\n'
    return (
        f'<Item class="{class_name}" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f"{disabled_prop}"
        f'    <ProtectedString name="Source">{cdata(source)}</ProtectedString>\n'
        f"  </Properties>\n"
        f"</Item>\n"
    )


def folder_xml(name: str, children: list[str]) -> str:
    ref = next_ref()
    inner = "".join(children)
    return (
        f'<Item class="Folder" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f"  </Properties>\n"
        f"{inner}"
        f"</Item>\n"
    )


def remote_event_xml(name: str) -> str:
    ref = next_ref()
    return (
        f'<Item class="RemoteEvent" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f"  </Properties>\n"
        f"</Item>\n"
    )


def pack_luau_dir(dir_path: pathlib.Path, extra_children: list[str] | None = None) -> list[str]:
    """Empaqueta recursivamente carpetas y archivos .luau espejando el Explorer de Roblox."""
    items: list[str] = []
    if not dir_path.exists():
        return items

    entries = sorted(dir_path.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower()))
    for entry in entries:
        if entry.is_dir():
            sub_items = pack_luau_dir(entry)
            items.append(folder_xml(entry.name, sub_items))
        elif entry.is_file() and entry.suffix == ".luau":
            rel = entry.relative_to(SRC_DIR).as_posix()
            if entry.name.endswith(".server.luau"):
                cls = "Script"
                inst_name = entry.name[: -len(".server.luau")]
            elif entry.name.endswith(".client.luau"):
                cls = "LocalScript"
                inst_name = entry.name[: -len(".client.luau")]
            else:
                cls = "ModuleScript"
                inst_name = entry.stem
            items.append(script_xml(cls, inst_name, rel))

    if extra_children:
        items.extend(extra_children)
    return items


def dummy_model_xml(name: str, pos: tuple[float, float, float], accent_rgb: tuple[int, int, int]) -> str:
    x, y, z = pos
    parts: list[str] = []

    p, _ = part_xml("Base", (x, y + 0.3, z), (0.6, 4.4, 4.4), (58, 62, 74), MAT_CONCRETE, SHAPE_CYLINDER, (0, 0, 90))
    parts.append(p)
    p, _ = part_xml("Post", (x, y + 1.5, z), (2.4, 0.85, 0.85), (115, 82, 52), MAT_WOOD_PLANKS, SHAPE_CYLINDER, (0, 0, 90))
    parts.append(p)
    torso_xml, torso_ref = part_xml("Torso", (x, y + 3.8, z), (2.2, 2.8, 1.3), (168, 122, 78), MAT_WOOD_PLANKS, SHAPE_BLOCK)
    parts.append(torso_xml)
    p, _ = part_xml("TargetCore", (x, y + 3.9, z), (1.42, 1.35, 1.35), accent_rgb, MAT_NEON, SHAPE_CYLINDER, (0, 90, 0), can_collide=False)
    parts.append(p)
    p, _ = part_xml("Arms", (x, y + 4.35, z), (4.8, 0.65, 0.65), (145, 102, 62), MAT_WOOD_PLANKS, SHAPE_BLOCK)
    parts.append(p)
    p, _ = part_xml("Head", (x, y + 6.1, z), (1.75, 1.75, 1.75), (190, 146, 98), MAT_SMOOTH_PLASTIC, SHAPE_BALL)
    parts.append(p)
    p, _ = part_xml("Headband", (x, y + 6.35, z), (1.85, 0.32, 1.85), accent_rgb, MAT_NEON, SHAPE_BLOCK, can_collide=False)
    parts.append(p)

    ref = next_ref()
    return (
        f'<Item class="Model" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f'    <Ref name="PrimaryPart">{torso_ref}</Ref>\n'
        f"  </Properties>\n"
        f'{"".join(parts)}'
        f"</Item>\n"
    )


def tree_model_xml(name: str, x: float, z: float, scale: float, variant: int) -> str:
    """Arbol DBZ multiparte: Stump fijo + Trunk + CanopyLower + CanopyUpper reactivos/destructibles."""
    parts: list[str] = []
    # Variantes de follaje: bosque terrestre verde esmeralda y tonos Namek/bosque profundo
    canopy_palettes = [
        ((58, 148, 66), (76, 174, 82)),
        ((46, 134, 62), (66, 158, 76)),
        ((44, 152, 118), (64, 182, 142)),
    ]
    c_low, c_high = canopy_palettes[variant % len(canopy_palettes)]

    stump_h = 2.0 * scale
    trunk_h = 8.0 * scale
    stump_xml, stump_ref = part_xml(
        "Stump",
        (x, stump_h * 0.5, z),
        (stump_h, 2.0 * scale, 2.0 * scale),
        (104, 68, 42),
        MAT_WOOD_PLANKS,
        SHAPE_CYLINDER,
        (0, 0, 90),
    )
    parts.append(stump_xml)

    p, _ = part_xml(
        "Trunk",
        (x, stump_h + trunk_h * 0.5 - 0.2, z),
        (trunk_h, 1.55 * scale, 1.55 * scale),
        (120, 80, 48),
        MAT_WOOD_PLANKS,
        SHAPE_CYLINDER,
        (0, 0, 90),
    )
    parts.append(p)

    canopy_y = stump_h + trunk_h
    p, _ = part_xml(
        "CanopyLower",
        (x, canopy_y + 1.2 * scale, z),
        (8.2 * scale, 6.2 * scale, 8.2 * scale),
        c_low,
        MAT_GRASS,
        SHAPE_BALL,
    )
    parts.append(p)

    p, _ = part_xml(
        "CanopyUpper",
        (x + 0.6 * scale, canopy_y + 4.4 * scale, z - 0.4 * scale),
        (5.8 * scale, 4.8 * scale, 5.8 * scale),
        c_high,
        MAT_GRASS,
        SHAPE_BALL,
    )
    parts.append(p)

    ref = next_ref()
    return (
        f'<Item class="Model" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f'    <Ref name="PrimaryPart">{stump_ref}</Ref>\n'
        f"  </Properties>\n"
        f'{"".join(parts)}'
        f"</Item>\n"
    )


def boulder_model_xml(name: str, x: float, z: float, scale: float, yaw_deg: float) -> str:
    """Roca destructible multiparte."""
    parts: list[str] = []
    main_xml, main_ref = part_xml(
        "RockMain",
        (x, 2.2 * scale, z),
        (5.4 * scale, 4.6 * scale, 4.8 * scale),
        (124, 118, 110),
        MAT_SLATE,
        SHAPE_BLOCK,
        (8, yaw_deg, -6),
    )
    parts.append(main_xml)
    p, _ = part_xml(
        "RockSideA",
        (x + 2.1 * scale, 1.4 * scale, z + 1.2 * scale),
        (3.4 * scale, 2.9 * scale, 3.2 * scale),
        (110, 105, 98),
        MAT_SLATE,
        SHAPE_BLOCK,
        (-12, yaw_deg + 35, 10),
    )
    parts.append(p)
    p, _ = part_xml(
        "RockSideB",
        (x - 1.9 * scale, 1.2 * scale, z - 1.1 * scale),
        (3.0 * scale, 2.4 * scale, 2.9 * scale),
        (134, 128, 120),
        MAT_SLATE,
        SHAPE_BLOCK,
        (14, yaw_deg - 28, -9),
    )
    parts.append(p)

    ref = next_ref()
    return (
        f'<Item class="Model" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f'    <Ref name="PrimaryPart">{main_ref}</Ref>\n'
        f"  </Properties>\n"
        f'{"".join(parts)}'
        f"</Item>\n"
    )


def mesa_model_xml(name: str, idx: int, x: float, z: float, width: float, height: float, depth: float, yaw_deg: float) -> str:
    """Meseta / montana rocosa DBZ como Model destructible dentro de Destructibles/Mountains."""
    base_col = (164, 126, 88) if idx % 2 == 0 else (142, 116, 94)
    mid_col = (178, 138, 96) if idx % 2 == 0 else (156, 128, 102)
    cap_col = (118, 148, 82)

    parts: list[str] = []
    base_xml, base_ref = part_xml("MesaBase", (x, height * 0.28, z), (width, height * 0.56, depth), base_col, MAT_SLATE, SHAPE_BLOCK, (0, yaw_deg, 0))
    parts.append(base_xml)
    p, _ = part_xml("MesaTop", (x, height * 0.72, z), (width * 0.76, height * 0.48, depth * 0.76), mid_col, MAT_SLATE, SHAPE_BLOCK, (0, yaw_deg + 8, 0))
    parts.append(p)
    p, _ = part_xml("MesaGrass", (x, height * 0.97, z), (width * 0.74, 2.2, depth * 0.74), cap_col, MAT_GRASS, SHAPE_BLOCK, (0, yaw_deg + 8, 0))
    parts.append(p)

    ref = next_ref()
    return (
        f'<Item class="Model" referent="{ref}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">{xml_escape_text(name)}</string>\n'
        f'    <Ref name="PrimaryPart">{base_ref}</Ref>\n'
        f"  </Properties>\n"
        f'{"".join(parts)}'
        f"</Item>\n"
    )


def build_arena_parts() -> str:
    arena_children: list[str] = []

    # 1) Base del Valle 2048x2048 con capa Bedrock indestructible (Y = -32) + bordes externos
    #    y placeholder de pasto (1536x32x1536) que VoxelWorld convierte en 576 bloques Lazy Voxel al arrancar
    p, _ = part_xml("BedrockFloor", (0, -34.0, 0), (2048, 4, 2048), (32, 34, 42), MAT_SLATE)
    arena_children.append(p)
    p, _ = part_xml("StudioGroundPlaceholder", (0, -16.0, 0), (1536, 32, 1536), (84, 146, 70), MAT_GRASS)
    arena_children.append(p)

    # Bordes exteriores del horizonte fuera del area voxel jugable (768..1024)
    outer_slabs = [
        ("OuterGrassNorth", (0, -16.0, -896.0), (2048, 32, 256)),
        ("OuterGrassSouth", (0, -16.0, 896.0), (2048, 32, 256)),
        ("OuterGrassWest", (-896.0, -16.0, 0), (256, 32, 1536)),
        ("OuterGrassEast", (896.0, -16.0, 0), (256, 32, 1536)),
    ]
    for s_name, s_pos, s_size in outer_slabs:
        p, _ = part_xml(s_name, s_pos, s_size, (76, 134, 64), MAT_GRASS)
        arena_children.append(p)

    # 2) Plataforma Tenkaichi / Dojo Central (104 x 104) con 4 salidas abiertas al valle
    p, _ = part_xml("DojoPlatform", (0, 0.25, -4), (104, 0.5, 104), (225, 222, 212), MAT_MARBLE)
    arena_children.append(p)

    # Bordes dorados con aberturas centrales de 22 studs en los 4 lados
    border_segments = [
        ("DojoBorderNW", (-31.5, 0.45, -56.5), (41, 0.9, 1.8)),
        ("DojoBorderNE", (31.5, 0.45, -56.5), (41, 0.9, 1.8)),
        ("DojoBorderSW", (-31.5, 0.45, 48.5), (41, 0.9, 1.8)),
        ("DojoBorderSE", (31.5, 0.45, 48.5), (41, 0.9, 1.8)),
        ("DojoBorderEN", (52.5, 0.45, -35.5), (1.8, 0.9, 41)),
        ("DojoBorderES", (52.5, 0.45, 27.5), (1.8, 0.9, 41)),
        ("DojoBorderWN", (-52.5, 0.45, -35.5), (1.8, 0.9, 41)),
        ("DojoBorderWS", (-52.5, 0.45, 27.5), (1.8, 0.9, 41)),
    ]
    for b_name, b_pos, b_size in border_segments:
        p, _ = part_xml(b_name, b_pos, b_size, (218, 168, 62), MAT_CONCRETE)
        arena_children.append(p)

    # 4 escalones amplios de salida al valle (Norte, Sur, Este, Oeste)
    ramps = [
        ("StepNorth", (0, 0.14, -58.0), (22, 0.28, 4.5)),
        ("StepSouth", (0, 0.14, 50.0), (22, 0.28, 4.5)),
        ("StepEast", (54.0, 0.14, -4.0), (4.5, 0.28, 22)),
        ("StepWest", (-54.0, 0.14, -4.0), (4.5, 0.28, 22)),
    ]
    for r_name, r_pos, r_size in ramps:
        p, _ = part_xml(r_name, r_pos, r_size, (206, 200, 188), MAT_CONCRETE)
        arena_children.append(p)

    # Emblema central del tatami
    p, _ = part_xml("CenterRingOuter", (0, 0.53, -4), (0.08, 24, 24), (42, 68, 128), MAT_SMOOTH_PLASTIC, SHAPE_CYLINDER, (0, 0, 90), can_collide=False)
    arena_children.append(p)
    p, _ = part_xml("CenterRingGold", (0, 0.56, -4), (0.08, 20.0, 20.0), (235, 186, 62), MAT_SMOOTH_PLASTIC, SHAPE_CYLINDER, (0, 0, 90), can_collide=False)
    arena_children.append(p)
    p, _ = part_xml("CenterRingInner", (0, 0.59, -4), (0.08, 16.5, 16.5), (236, 232, 222), MAT_MARBLE, SHAPE_CYLINDER, (0, 0, 90), can_collide=False)
    arena_children.append(p)

    # 3) 8 Pilares del Dojo con linternas Neon
    pillar_coords = [
        (-47, -51), (-17, -51), (17, -51), (47, -51),
        (-47, 43), (47, 43), (-47, -4), (47, -4),
    ]
    for idx, (px, pz) in enumerate(pillar_coords, start=1):
        p, _ = part_xml(f"PillarBase_{idx}", (px, 1.2, pz), (3.8, 1.4, 3.8), (105, 108, 118), MAT_SLATE)
        arena_children.append(p)
        p, _ = part_xml(f"PillarShaft_{idx}", (px, 9.0, pz), (14.2, 2.3, 2.3), (235, 230, 218), MAT_MARBLE, SHAPE_CYLINDER, (0, 0, 90))
        arena_children.append(p)
        p, _ = part_xml(f"PillarCap_{idx}", (px, 16.5, pz), (3.6, 1.0, 3.6), (186, 54, 42), MAT_SMOOTH_PLASTIC)
        arena_children.append(p)
        p, _ = part_xml(f"PillarOrb_{idx}", (px, 18.2, pz), (1.8, 1.8, 1.8), (255, 194, 58), MAT_NEON, SHAPE_BALL)
        arena_children.append(p)

    # 4) Arco Torii Dragon Ball detras de los Dummies
    p, _ = part_xml("ToriiLeft", (-16, 10.5, -38), (20, 2.2, 2.2), (195, 42, 34), MAT_SMOOTH_PLASTIC, SHAPE_CYLINDER, (0, 0, 90))
    arena_children.append(p)
    p, _ = part_xml("ToriiRight", (16, 10.5, -38), (20, 2.2, 2.2), (195, 42, 34), MAT_SMOOTH_PLASTIC, SHAPE_CYLINDER, (0, 0, 90))
    arena_children.append(p)
    p, _ = part_xml("ToriiBeamLow", (0, 17.5, -38), (36, 1.5, 2.0), (195, 42, 34), MAT_SMOOTH_PLASTIC)
    arena_children.append(p)
    p, _ = part_xml("ToriiBeamTop", (0, 20.8, -38), (42, 2.2, 3.2), (34, 36, 46), MAT_SLATE)
    arena_children.append(p)
    p, _ = part_xml("ToriiPlaque", (0, 19.2, -37.2), (7.5, 2.4, 0.6), (255, 196, 48), MAT_NEON)
    arena_children.append(p)

    # 5) Zona de Gravedad x10 (sincronizada con GameConfig: (-36, 0.6, -10), radius 15)
    gx, gy, gz = -36.0, 0.6, -10.0
    p, _ = part_xml(
        "GravityZonePad",
        (gx, gy, gz),
        (0.25, 30.0, 30.0),
        (46, 140, 255),
        MAT_NEON,
        SHAPE_CYLINDER,
        (0, 0, 90),
        transparency=0.58,
        can_collide=False,
    )
    arena_children.append(p)
    p, _ = part_xml(
        "GravityZoneRim",
        (gx, gy + 0.05, gz),
        (0.18, 31.2, 31.2),
        (110, 220, 255),
        MAT_NEON,
        SHAPE_CYLINDER,
        (0, 0, 90),
        transparency=0.35,
        can_collide=False,
    )
    arena_children.append(p)

    for i in range(4):
        ang = math.radians(i * 90 + 45)
        px = gx + math.cos(ang) * 15.2
        pz = gz + math.sin(ang) * 15.2
        p, _ = part_xml(f"GravPylon_{i+1}", (px, 2.4, pz), (1.3, 3.8, 1.3), (42, 48, 66), MAT_CONCRETE)
        arena_children.append(p)
        p, _ = part_xml(f"GravPylonCore_{i+1}", (px, 4.6, pz), (1.1, 1.1, 1.1), (70, 200, 255), MAT_NEON, SHAPE_BALL)
        arena_children.append(p)

    # 6) Los 5 Dummies de Entrenamiento escalados (Basico -> Absoluto)
    dummies = [
        dummy_model_xml("Dummy Basico", (-10.0, 0.5, -24.0), (255, 118, 64)),
        dummy_model_xml("Dummy Guerrero", (0.0, 0.5, -26.0), (72, 188, 255)),
        dummy_model_xml("Dummy Maestro", (10.0, 0.5, -24.0), (255, 206, 52)),
        dummy_model_xml("Dummy Divino", (-20.0, 0.5, -22.0), (54, 178, 255)),
        dummy_model_xml("Dummy Absoluto", (20.0, 0.5, -22.0), (218, 128, 255)),
    ]
    arena_children.append(folder_xml("Dummies", dummies))

    # 7) Bosque expandido de 52 Arboles Reactivos + 32 Rocas Destructibles en el Valle 2048x2048
    tree_specs = [
        # Cercanos al dojo (visibles y reactivos enseguida!)
        (-68, -32, 1.15, 0), (-74, -8, 1.0, 1), (-68, 20, 1.25, 2),
        (68, -30, 1.1, 0), (74, -4, 1.3, 1), (68, 22, 1.05, 2),
        (-28, -72, 1.2, 0), (0, -76, 1.35, 2), (28, -72, 1.1, 1),
        (-26, 66, 1.15, 1), (26, 66, 1.2, 0),
        # Bosques medios alrededor del valle
        (-110, -80, 1.3, 0), (-138, -45, 1.15, 1), (-128, 18, 1.4, 2), (-115, 72, 1.2, 0),
        (-96, 128, 1.35, 1), (-42, 148, 1.1, 2), (48, 142, 1.3, 0), (108, 122, 1.25, 1),
        (132, 62, 1.4, 2), (144, -18, 1.15, 0), (128, -82, 1.3, 1), (98, -138, 1.2, 2),
        (28, -155, 1.35, 0), (-48, -148, 1.25, 1), (-195, -145, 1.45, 2),
        (205, -155, 1.4, 0), (218, 138, 1.35, 1), (-212, 152, 1.45, 2), (0, 210, 1.5, 0),
        # Bosques profundos del valle extendido (300..660 studs)
        (-310, -90, 1.5, 1), (-340, 25, 1.4, 2), (-315, 145, 1.55, 0), (-210, 315, 1.45, 1),
        (-85, 345, 1.35, 2), (125, 330, 1.5, 0), (245, 310, 1.4, 1), (345, -110, 1.55, 2),
        (370, -245, 1.45, 0), (190, -340, 1.5, 1), (-145, -320, 1.45, 2), (-320, -310, 1.55, 0),
        (-520, -60, 1.6, 1), (-510, 180, 1.55, 2), (-340, 460, 1.65, 0), (-110, 540, 1.5, 1),
        (180, 520, 1.6, 2), (540, 110, 1.55, 0), (560, -140, 1.6, 1), (420, -440, 1.5, 2),
        (140, -540, 1.65, 0), (-310, -560, 1.6, 1),
    ]
    trees_xml = [
        tree_model_xml(f"Tree_{i}", tx, tz, sc, var)
        for i, (tx, tz, sc, var) in enumerate(tree_specs, start=1)
    ]

    boulder_specs = [
        (-66, -54, 1.0, 15), (66, -52, 1.15, 48), (-66, 46, 1.1, 75), (66, 46, 0.95, 120),
        (-95, -24, 1.3, 25), (96, -28, 1.25, 60), (-18, -96, 1.35, 10), (22, -98, 1.15, 145),
        (-165, -18, 1.5, 32), (-175, 72, 1.4, 88), (-88, 178, 1.6, 52), (18, 168, 1.3, 110),
        (152, 98, 1.5, 15), (178, 12, 1.45, 70), (168, -82, 1.35, 135), (72, -182, 1.6, 42),
        (-84, -186, 1.5, 95), (-260, -110, 1.8, 20), (265, -75, 1.75, 65), (210, 195, 1.7, 128),
        (-360, 165, 1.9, 30), (-410, -140, 1.85, 80), (-150, 385, 1.9, 115), (155, 385, 1.8, 55),
        (420, -90, 1.9, 140), (350, -330, 2.0, 18), (-110, -420, 1.85, 72), (-540, 260, 2.1, 105),
        (-280, 560, 2.0, 44), (275, 555, 2.0, 92), (585, -310, 2.1, 12), (-590, -250, 2.0, 64),
    ]
    boulders_xml = [
        boulder_model_xml(f"Boulder_{i}", bx, bz, sc, yaw)
        for i, (bx, bz, sc, yaw) in enumerate(boulder_specs, start=1)
    ]

    # 4 Acantilados cercanos + 6 Montanas medias + 22 Mesetas colosales del horizonte (todas destructibles!)
    mountains_xml: list[str] = []
    valley_cliffs = [
        ("Cliff_NorthWest", -118.0, -124.0, 34.0, 42.0, 30.0, 22.0),
        ("Cliff_NorthEast", 124.0, -118.0, 36.0, 46.0, 32.0, -18.0),
        ("Cliff_SouthWest", -132.0, 112.0, 38.0, 44.0, 30.0, 35.0),
        ("Cliff_SouthEast", 130.0, 116.0, 34.0, 40.0, 34.0, -30.0),
        ("Peak_West", -345.0, -5.0, 48.0, 62.0, 44.0, 14.0),
        ("Peak_NorthEastFar", 355.0, -365.0, 54.0, 68.0, 48.0, -24.0),
        ("Peak_SouthWestFar", -380.0, 365.0, 56.0, 64.0, 46.0, 40.0),
        ("Peak_South", -95.0, 465.0, 50.0, 58.0, 44.0, 12.0),
        ("Peak_East", 525.0, 25.0, 52.0, 66.0, 48.0, -15.0),
        ("Peak_North", 165.0, -455.0, 52.0, 64.0, 46.0, 28.0),
    ]
    for idx, (cname, cx, cz, cw, ch, cd, cyaw) in enumerate(valley_cliffs, start=1):
        mountains_xml.append(mesa_model_xml(cname, idx, cx, cz, cw, ch, cd, cyaw))

    for i in range(22):
        ang = math.radians(i * (360.0 / 22.0) + 6)
        dist = 760.0 + (i % 3) * 62.0
        mx = math.cos(ang) * dist
        mz = math.sin(ang) * dist
        mw = 78.0 + (i % 4) * 24.0
        md = 66.0 + ((i + 1) % 3) * 20.0
        mh = 78.0 + (i % 5) * 28.0
        mountains_xml.append(mesa_model_xml(f"Mesa_{i + 1}", i + 11, mx, mz, mw, mh, md, (i * 29) % 180))

    destructibles_folder = folder_xml(
        "Destructibles",
        [
            folder_xml("Trees", trees_xml),
            folder_xml("Boulders", boulders_xml),
            folder_xml("Mountains", mountains_xml),
        ],
    )
    arena_children.append(destructibles_folder)

    # 8) Escenario decorativo del Valle (Gran Lago DBZ + 3 Santuarios de Boss distribuidos)
    scenery_items: list[str] = []
    p, _ = part_xml("ValleyLakeBed", (340, 0.06, 45), (0.12, 148, 148), (186, 174, 132), MAT_CONCRETE, SHAPE_CYLINDER, (0, 0, 90), can_collide=False)
    scenery_items.append(p)
    p, _ = part_xml("ValleyLakeWater", (340, 0.14, 45), (0.14, 136, 136), (48, 156, 224), MAT_SMOOTH_PLASTIC, SHAPE_CYLINDER, (0, 0, 90), transparency=0.28, can_collide=False)
    scenery_items.append(p)

    # 3 Santuarios de Boss solitarios: Norte (Nv.25), Noroeste (Nv.60) y Sureste (Nv.100)
    boss_sanctuaries = [
        ("BossNorte", 0.0, -340.0, 82.0, 24.0, (82, 255, 118), (255, 202, 46)),
        ("BossOeste", -490.0, -410.0, 90.0, 30.0, (168, 72, 255), (235, 215, 255)),
        ("BossSupremo", 510.0, 465.0, 104.0, 38.0, (196, 62, 255), (255, 212, 62)),
    ]
    for prefix, bx, bz, dia, mono_h, ring_rgb, sigil_rgb in boss_sanctuaries:
        p, _ = part_xml(f"{prefix}_Dais", (bx, 0.24, bz), (0.48, dia, dia), (40, 36, 50), MAT_SLATE, SHAPE_CYLINDER, (0, 0, 90))
        scenery_items.append(p)
        p, _ = part_xml(f"{prefix}_RingOuter", (bx, 0.50, bz), (0.10, dia - 8.0, dia - 8.0), ring_rgb, MAT_NEON, SHAPE_CYLINDER, (0, 0, 90), transparency=0.35, can_collide=False)
        scenery_items.append(p)
        p, _ = part_xml(f"{prefix}_RingInner", (bx, 0.52, bz), (0.10, dia - 12.0, dia - 12.0), (32, 28, 42), MAT_SLATE, SHAPE_CYLINDER, (0, 0, 90), can_collide=False)
        scenery_items.append(p)
        p, _ = part_xml(f"{prefix}_Sigil", (bx, 0.54, bz), (0.08, 22.0, 22.0), sigil_rgb, MAT_NEON, SHAPE_CYLINDER, (0, 0, 90), transparency=0.45, can_collide=False)
        scenery_items.append(p)

        monolith_r = dia * 0.47
        for i in range(6):
            ang = math.radians(i * 60 + 30)
            px = bx + math.cos(ang) * monolith_r
            pz = bz + math.sin(ang) * monolith_r
            p, _ = part_xml(f"{prefix}_Monolith_{i+1}", (px, mono_h * 0.5, pz), (4.6, mono_h, 4.6), (34, 30, 46), MAT_SLATE, SHAPE_BLOCK, (0, i * 60, 0))
            scenery_items.append(p)
            p, _ = part_xml(f"{prefix}_Crystal_{i+1}", (px, mono_h + 2.4, pz), (2.8, 4.4, 2.8), ring_rgb, MAT_NEON, SHAPE_BLOCK, (18, i * 60, 18), can_collide=False)
            scenery_items.append(p)

    arena_children.append(folder_xml("Scenery", scenery_items))

    return folder_xml("DBZ_Arena", arena_children)


def build_place_xml() -> str:
    # SpawnLocation mirando directo hacia los dummies (-Z)
    spawn_extra = (
        '    <int name="Duration">0</int>\n'
        '    <bool name="Enabled">true</bool>\n'
        '    <bool name="Neutral">true</bool>\n'
        '    <bool name="AllowTeamChangeOnTouch">false</bool>\n'
    )
    spawn_xml, _ = part_xml(
        "SpawnLocation",
        (0.0, 0.72, 18.0),
        (8.0, 0.45, 8.0),
        (52, 128, 232),
        MAT_SMOOTH_PLASTIC,
        SHAPE_BLOCK,
        extra_props=spawn_extra,
        class_name="SpawnLocation",
    )

    workspace_xml = (
        f'<Item class="Workspace" referent="{next_ref()}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">Workspace</string>\n'
        f'    <float name="Gravity">196.2</float>\n'
        f"  </Properties>\n"
        f"{spawn_xml}"
        f"{build_arena_parts()}"
        f"</Item>\n"
    )

    lighting_xml = (
        f'<Item class="Lighting" referent="{next_ref()}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">Lighting</string>\n'
        f'    <float name="Brightness">2.5</float>\n'
        f'    <float name="ClockTime">14.6</float>\n'
        f'    <bool name="GlobalShadows">true</bool>\n'
        f'    {color3_xml("Ambient", 74, 82, 98)}\n'
        f'    {color3_xml("OutdoorAmbient", 118, 128, 148)}\n'
        f"  </Properties>\n"
        f'  <Item class="Atmosphere" referent="{next_ref()}">\n'
        f"    <Properties>\n"
        f'      <string name="Name">Atmosphere</string>\n'
        f'      <float name="Density">0.14</float>\n'
        f'      <float name="Offset">0.25</float>\n'
        f'      {color3_xml("Color", 198, 218, 245)}\n'
        f'      {color3_xml("Decay", 106, 124, 152)}\n'
        f'      <float name="Glare">0.15</float>\n'
        f'      <float name="Haze">1.2</float>\n'
        f"    </Properties>\n"
        f"  </Item>\n"
        f'  <Item class="BloomEffect" referent="{next_ref()}">\n'
        f"    <Properties>\n"
        f'      <string name="Name">Bloom</string>\n'
        f'      <bool name="Enabled">true</bool>\n'
        f'      <float name="Intensity">0.55</float>\n'
        f'      <float name="Size">18</float>\n'
        f'      <float name="Threshold">1.0</float>\n'
        f"    </Properties>\n"
        f"  </Item>\n"
        f'  <Item class="SunRaysEffect" referent="{next_ref()}">\n'
        f"    <Properties>\n"
        f'      <string name="Name">SunRays</string>\n'
        f'      <bool name="Enabled">true</bool>\n'
        f'      <float name="Intensity">0.08</float>\n'
        f'      <float name="Spread">0.65</float>\n'
        f"    </Properties>\n"
        f"  </Item>\n"
        f"</Item>\n"
    )

    shared_folder = folder_xml("Shared", pack_luau_dir(SRC_DIR / "ReplicatedStorage" / "Shared"))
    remotes_folder = folder_xml(
        "Remotes",
        pack_luau_dir(
            SRC_DIR / "ReplicatedStorage" / "Remotes",
            extra_children=[
                remote_event_xml("TrainAction"),
                remote_event_xml("ActionBroadcast"),
                remote_event_xml("StatPopup"),
                remote_event_xml("DummyHit"),
                remote_event_xml("WorldDestruction"),
            ],
        ),
    )
    replicated_storage_xml = (
        f'<Item class="ReplicatedStorage" referent="{next_ref()}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">ReplicatedStorage</string>\n'
        f"  </Properties>\n"
        f"{shared_folder}"
        f"{remotes_folder}"
        f"</Item>\n"
    )

    server_items = "".join(pack_luau_dir(SRC_DIR / "ServerScriptService"))
    server_script_service_xml = (
        f'<Item class="ServerScriptService" referent="{next_ref()}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">ServerScriptService</string>\n'
        f"  </Properties>\n"
        f"{server_items}"
        f"</Item>\n"
    )

    client_items = "".join(pack_luau_dir(SRC_DIR / "StarterPlayer" / "StarterPlayerScripts"))
    starter_player_xml = (
        f'<Item class="StarterPlayer" referent="{next_ref()}">\n'
        f"  <Properties>\n"
        f'    <string name="Name">StarterPlayer</string>\n'
        f"  </Properties>\n"
        f'  <Item class="StarterPlayerScripts" referent="{next_ref()}">\n'
        f"    <Properties>\n"
        f'      <string name="Name">StarterPlayerScripts</string>\n'
        f"    </Properties>\n"
        f"{client_items}"
        f"  </Item>\n"
        f'  <Item class="StarterCharacterScripts" referent="{next_ref()}">\n'
        f"    <Properties>\n"
        f'      <string name="Name">StarterCharacterScripts</string>\n'
        f"    </Properties>\n"
        f"  </Item>\n"
        f"</Item>\n"
    )

    return (
        '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
        'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
        'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
        "  <External>null</External>\n"
        "  <External>nil</External>\n"
        f"{workspace_xml}"
        f"{lighting_xml}"
        f"{replicated_storage_xml}"
        f"{server_script_service_xml}"
        f"{starter_player_xml}"
        "</roblox>\n"
    )


def main() -> None:
    import re

    # Verificar todos los scripts Luau antes de empaquetar
    luau_files = sorted(SRC_DIR.rglob("*.luau"))
    for f in luau_files:
        txt = f.read_text(encoding="utf-8")
        assert txt.lstrip().startswith("--!strict"), f"Falta --!strict en {f.name}"
        assert "rbxassetid://" not in txt, f"Asset ID externo encontrado en {f.name}"
        assert "Enum.EasingStyle.Expo," not in txt and "Enum.EasingStyle.Expo)" not in txt, (
            f"Enum invalido Enum.EasingStyle.Expo en {f.name} (usar Enum.EasingStyle.Exponential)"
        )
        clean = re.sub(r"--\[\[.*?\]\]", "", txt, flags=re.S)
        clean = re.sub(r"--[^\n]*", "", clean)
        clean = re.sub(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'', '""', clean)
        for op, cl in [("(", ")"), ("{", "}"), ("[", "]")]:
            assert clean.count(op) == clean.count(cl), (
                f"Desbalance {op}{cl} en {f.name}: {clean.count(op)} vs {clean.count(cl)}"
            )

    xml_text = build_place_xml()
    lock_file = ROOT_DIR / f"{OUT_FILE.name}.lock"
    if lock_file.exists():
        target_file = ROOT_DIR / "DBZ_Training_v2.rbxlx"
        print(f"AVISO: {OUT_FILE.name} esta bloqueado por Roblox Studio ({lock_file.name}).")
        print(f"       Escribiendo sin pisar el archivo abierto en: {target_file.name}")
    else:
        target_file = OUT_FILE
    target_file.write_text(xml_text, encoding="utf-8")

    # Verificar que el XML sea 100% bien formado, con referents unicos y Refs validos
    root = ET.fromstring(xml_text)
    refs: set[str] = set()
    script_names: list[str] = []
    server_scripts = 0
    local_scripts = 0
    module_scripts = 0
    part_count = 0
    for elem in root.iter("Item"):
        ref = elem.attrib.get("referent")
        assert ref and ref not in refs, f"Referent duplicado o faltante: {ref}"
        refs.add(ref)
        cls = elem.attrib.get("class")
        if cls in ("Script", "LocalScript", "ModuleScript"):
            name_node = elem.find('Properties/string[@name="Name"]')
            script_names.append(name_node.text if name_node is not None and name_node.text else "?")
            if cls == "Script":
                server_scripts += 1
            elif cls == "LocalScript":
                local_scripts += 1
            else:
                module_scripts += 1
        elif cls in ("Part", "SpawnLocation"):
            part_count += 1

    for ref_el in root.iter("Ref"):
        assert ref_el.text in refs, f"Ref roto: {ref_el.text}"

    assert server_scripts == 1, f"Debe existir exactamente 1 Script bootstrap, encontre {server_scripts}"
    assert local_scripts == 1, f"Debe existir exactamente 1 LocalScript bootstrap, encontre {local_scripts}"
    assert len(script_names) == len(luau_files), (
        f"Desfase de scripts empaquetados: {len(script_names)} en XML vs {len(luau_files)} en src/"
    )

    line_stats = sorted(
        ((len(f.read_text(encoding="utf-8").splitlines()), f.relative_to(SRC_DIR).as_posix()) for f in luau_files),
        reverse=True,
    )
    max_lines, max_file = line_stats[0]
    assert max_lines <= 380, (
        f"Modulo demasiado largo ({max_lines} lineas > 380): {max_file}. Subdividir segun AGENTS.md!"
    )
    over_soft = [(n, p) for n, p in line_stats if n > 330]
    if over_soft:
        warn_list = ", ".join(f"{p} ({n}L)" for n, p in over_soft)
        print(f"AVISO modularidad (>330L): {warn_list}")

    print(f"OK: {target_file.name} generado ({len(xml_text):,} bytes)")
    print(
        f"    Items: {len(refs)} | Scripts: {len(script_names)} "
        f"(1 Script, 1 LocalScript, {module_scripts} ModuleScripts) | Partes 3D: {part_count}"
    )
    print(f"    Archivo mas largo: {max_lines} lineas ({max_file})")
    print("    Strict Luau + syntax/balance + modularity (<=380L) + XML + Ref checks: PASSED")


if __name__ == "__main__":
    main()
