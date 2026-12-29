# 阶段：M1 序章白盒搭建，生成地形、建筑与交互道具白盒。
import math
import unreal

ROOT_FOLDER = "PrologueBlockout"
PREFIX = "Xun_"

MESH_PATHS = {
    "Cube": "/Engine/BasicShapes/Cube.Cube",
    "Cylinder": "/Engine/BasicShapes/Cylinder.Cylinder",
    "Plane": "/Engine/BasicShapes/Plane.Plane"
}

COLORS = {
    "sky": "5C7A80",
    "fog": "9AA3A3",
    "ink": "141414",
    "amber": "C48A3A",
    "wine": "8C2F32",
    "ground_cool": "3C4A4C",
    "ground_soil": "6B6A63",
    "wood_dark": "2A2724",
    "paper_dim": "D8CEB8",
    "ui_paper": "E8DEC8"
}


def srgb_to_linear(value):
    if value <= 0.04045:
        return value / 12.92
    return ((value + 0.055) / 1.055) ** 2.4


def hex_to_linear(hex_value):
    raw = hex_value.lstrip(chr(35))
    r = int(raw[0:2], 16) / 255.0
    g = int(raw[2:4], 16) / 255.0
    b = int(raw[4:6], 16) / 255.0
    return unreal.LinearColor(srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), 1.0)


def get_actor_subsystem():
    return unreal.get_editor_subsystem(unreal.EditorActorSubsystem)


def clear_previous():
    subsystem = get_actor_subsystem()
    for actor in list(subsystem.get_all_level_actors()):
        label = actor.get_actor_label()
        folder = str(actor.get_folder_path())
        if label.startswith(PREFIX) and folder.startswith(ROOT_FOLDER):
            subsystem.destroy_actor(actor)


def spawn_box(name, shape, folder, location, size, rotation, color):
    subsystem = get_actor_subsystem()
    actor = subsystem.spawn_actor_from_class(
        unreal.StaticMeshActor,
        unreal.Vector(location[0], location[1], location[2]),
        unreal.Rotator(roll=rotation[2], pitch=rotation[0], yaw=rotation[1])
    )
    actor.set_actor_label(PREFIX + name)
    actor.set_folder_path(ROOT_FOLDER + "/" + folder)
    actor.set_actor_scale3d(unreal.Vector(size[0] / 100.0, size[1] / 100.0, size[2] / 100.0))
    component = actor.static_mesh_component
    mesh = unreal.load_asset(MESH_PATHS[shape])
    if mesh is not None:
        component.set_static_mesh(mesh)
    base_material = unreal.load_asset("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial")
    if base_material is not None and color in COLORS:
        try:
            mid = unreal.MaterialInstanceDynamic.create(base_material, component)
            mid.set_vector_parameter_value("Color", hex_to_linear(COLORS[color]))
            component.set_material(0, mid)
        except Exception:
            pass
    return actor


def spawn_player_start():
    subsystem = get_actor_subsystem()
    actor = subsystem.spawn_actor_from_class(
        unreal.PlayerStart,
        unreal.Vector(200.0, 0.0, 92.0),
        unreal.Rotator(roll=0.0, pitch=0.0, yaw=0.0)
    )
    actor.set_actor_label(PREFIX + "PlayerStart_Wake")
    actor.set_folder_path(ROOT_FOLDER + "/00_Markers")
    return actor


def build_segment_a():
    folder = "01_SegmentA_WakeSlope"
    props = folder + "/Props"
    prints = folder + "/Footprints"
    spawn_box("S1_Ground", "Cube", folder, (1750, 0, -30), (3500, 1200, 60), (0, 0, 0), "ground_cool")
    spawn_box("S1_BackDropSlope", "Plane", folder, (-280, 0, -145), (600, 1200, 1), (25, 0, 0), "ground_cool")
    spawn_box("S1_LeftDropSlope", "Plane", folder, (1750, -880, -145), (3500, 600, 1), (0, 0, 25), "ground_cool")
    spawn_box("S1_RightDropSlope", "Plane", folder, (1750, 880, -145), (3500, 600, 1), (0, 0, -25), "ground_cool")
    spawn_box("S1_LeftDropLower", "Plane", folder, (1750, -1250, -330), (3500, 500, 1), (0, 0, 40), "ink")
    spawn_box("S1_RightDropLower", "Plane", folder, (1750, 1250, -330), (3500, 500, 1), (0, 0, -40), "ink")
    spawn_box("S1_BrokenStele", "Cube", props, (620, -260, 50), (36, 110, 180), (0, 12, 8), "fog")
    spawn_box("S1_SteleScratch", "Cube", props, (602, -260, 52), (2, 28, 60), (0, 12, 8), "ink")
    spawn_box("S1_LeanLampPost", "Cylinder", props, (1150, 330, 110), (26, 26, 240), (0, -18, 10), "wood_dark")
    spawn_box("S1_LampHead", "Cube", props, (1175, 360, 225), (40, 40, 30), (0, -18, 10), "ink")
    spawn_box("S1_BowlBase", "Cylinder", props, (1550, -120, 2), (18, 18, 4), (0, 0, 0), "ui_paper")
    spawn_box("S1_BowlShard_01", "Cube", props, (1575, -145, 1), (12, 8, 2), (0, 20, 0), "ui_paper")
    spawn_box("S1_BowlShard_02", "Cube", props, (1525, -155, 1), (12, 8, 2), (0, -35, 0), "ui_paper")
    spawn_box("S1_BowlShard_03", "Cube", props, (1580, -95, 1), (10, 7, 2), (0, 70, 0), "ui_paper")
    spawn_box("S1_BowlShard_04", "Cube", props, (1530, -88, 1), (9, 7, 2), (0, -10, 0), "ui_paper")
    spawn_box("S1_ClothPole", "Cylinder", props, (2050, 430, 75), (8, 8, 150), (0, 0, 6), "wood_dark")
    spawn_box("S1_WhiteClothStrip", "Plane", props, (2040, 466, 110), (65, 10, 1), (90, 35, 0), "ui_paper")
    for index in range(14):
        px = 250 + index * 225
        yaw = 4 if index % 2 == 0 else -4
        spawn_box("S1_Footprint_L_%02d" % (index + 1), "Cube", prints, (px, -14, 0.6), (26, 12, 1), (0, yaw, 0), "ink")
        spawn_box("S1_Footprint_R_%02d" % (index + 1), "Cube", prints, (px + 100, 14, 0.6), (26, 12, 1), (0, -yaw, 0), "ink")
    spawn_box("S1_Yami_Body", "Cube", folder + "/YamiEasterEgg", (320, 110, 15), (24, 10, 10), (0, 180, 0), "wood_dark")
    spawn_box("S1_Yami_Head", "Cube", folder + "/YamiEasterEgg", (308, 110, 21), (8, 8, 8), (0, 180, 0), "ground_cool")
    spawn_box("S1_Yami_Leg_FL", "Cube", folder + "/YamiEasterEgg", (328, 106, 5), (4, 4, 10), (0, 180, 0), "wood_dark")
    spawn_box("S1_Yami_Leg_FR", "Cube", folder + "/YamiEasterEgg", (328, 114, 5), (4, 4, 10), (0, 180, 0), "wood_dark")
    spawn_box("S1_Yami_Leg_BL", "Cube", folder + "/YamiEasterEgg", (312, 106, 5), (4, 4, 10), (0, 180, 0), "wood_dark")
    spawn_box("S1_Yami_Leg_BR", "Cube", folder + "/YamiEasterEgg", (312, 114, 5), (4, 4, 10), (0, 180, 0), "wood_dark")
    spawn_box("S1_Yami_Tail", "Cube", folder + "/YamiEasterEgg", (332, 110, 20), (10, 3, 3), (0, 180, 25), "wood_dark")


def build_segment_b():
    folder = "02_SegmentB_BridgeArchway"
    props = folder + "/Props"
    spawn_box("S2_BridgeDeck", "Cube", folder, (4200, 0, -10), (1400, 400, 20), (0, 0, 0), "wood_dark")
    spawn_box("S2_BridgeRail_L", "Cube", folder, (4200, -194, 32.5), (1400, 12, 45), (0, 0, 0), "wood_dark")
    spawn_box("S2_BridgeRail_R", "Cube", folder, (4200, 194, 32.5), (1400, 12, 45), (0, 0, 0), "wood_dark")
    for side in (-1, 1):
        tag = "L" if side < 0 else "R"
        for index, px in enumerate((3650, 4150, 4650, 4800)):
            spawn_box("S2_BridgePost_%s_%d" % (tag, index + 1), "Cylinder", folder, (px, side * 194, 35), (16, 16, 70), (0, 0, 0), "wood_dark")
    spawn_box("S2_StoneStep_Entry", "Cube", folder, (3550, 0, -8), (120, 420, 16), (0, 0, 0), "fog")
    spawn_box("S2_StoneStep_Exit", "Cube", folder, (4850, 0, -8), (120, 420, 16), (0, 0, 0), "fog")
    spawn_box("S2_VillageYard", "Cylinder", folder, (5800, 0, -30), (1800, 1800, 60), (0, 0, 0), "ground_soil")
    spawn_box("S2_OldTreeTrunk", "Cylinder", props, (5500, -320, 260), (180, 180, 520), (0, 0, 6), "wood_dark")
    spawn_box("S2_OldTreeRoot_01", "Cube", props, (5380, -320, 20), (160, 40, 50), (0, 0, 0), "wood_dark")
    spawn_box("S2_OldTreeRoot_02", "Cube", props, (5620, -320, 20), (160, 40, 50), (0, 0, 0), "wood_dark")
    spawn_box("S2_OldTreeRoot_03", "Cube", props, (5500, -450, 20), (160, 40, 50), (0, 90, 0), "wood_dark")
    spawn_box("S2_OldTreeRoot_04", "Cube", props, (5500, -190, 20), (160, 40, 50), (0, 90, 0), "wood_dark")
    spawn_box("S2_OldTreeCanopy_01", "Cylinder", props, (5500, -320, 470), (520, 520, 90), (0, 0, 0), "ground_cool")
    spawn_box("S2_OldTreeCanopy_02", "Cylinder", props, (5380, -420, 520), (440, 440, 80), (0, 0, 0), "ground_cool")
    spawn_box("S2_OldTreeCanopy_03", "Cylinder", props, (5640, -230, 510), (400, 400, 80), (0, 0, 0), "ground_cool")
    spawn_box("S2_RedRibbon_01", "Plane", props, (5430, -380, 400), (65, 8, 1), (90, 25, 0), "wine")
    spawn_box("S2_RedRibbon_02", "Plane", props, (5580, -250, 430), (65, 8, 1), (90, -15, 0), "wine")
    spawn_box("S2_RedRibbon_03", "Plane", props, (5520, -400, 460), (55, 8, 1), (90, 40, 0), "wine")
    spawn_box("S2_PaperEffigyFragment_01", "Plane", props, (5660, -250, 16), (22, 30, 1), (90, 20, 0), "ui_paper")
    spawn_box("S2_PaperEffigyFragment_02", "Plane", props, (5685, -210, 14), (18, 26, 1), (90, -30, 0), "paper_dim")
    spawn_box("S2_IncenseAshPile", "Cylinder", props, (5680, -430, 6), (90, 90, 12), (0, 0, 0), "fog")
    spawn_box("S2_FootprintBreak", "Cube", props, (5480, -260, 0.6), (26, 12, 1), (0, 0, 0), "ink")
    spawn_box("S2_ArchPillar_L", "Cylinder", folder + "/Archway", (6500, -360, 230), (40, 40, 460), (0, 0, 0), "wood_dark")
    spawn_box("S2_ArchPillar_R", "Cylinder", folder + "/Archway", (6500, 360, 230), (40, 40, 460), (0, 0, 0), "wood_dark")
    spawn_box("S2_ArchBeam_Top", "Cube", folder + "/Archway", (6500, 0, 460), (40, 860, 36), (0, 0, 0), "wine")
    spawn_box("S2_ArchBeam_Lower", "Cube", folder + "/Archway", (6500, 0, 380), (40, 720, 24), (0, 0, 0), "wood_dark")
    spawn_box("S2_ArchPlaque", "Cube", folder + "/Archway", (6460, 0, 420), (12, 220, 80), (0, 0, 0), "wine")
    spawn_box("S2_Lantern_LeftBrokenRed", "Cylinder", folder + "/Archway", (6470, -280, 340), (45, 45, 60), (0, 0, 0), "wine")
    spawn_box("S2_Lantern_RightWarm", "Cylinder", folder + "/Archway", (6470, 280, 340), (45, 45, 60), (0, 0, 0), "amber")
    spawn_box("S2_LanternCord_L", "Cube", folder + "/Archway", (6470, -280, 390), (4, 4, 40), (0, 0, 0), "ink")
    spawn_box("S2_LanternCord_R", "Cube", folder + "/Archway", (6470, 280, 390), (4, 4, 40), (0, 0, 0), "ink")
    spawn_box("S2_NoticeBoardPanel", "Cube", folder + "/NoticeBoard", (6250, 520, 150), (18, 180, 130), (0, 10, 0), "wood_dark")
    spawn_box("S2_NoticeBoardPost_01", "Cylinder", folder + "/NoticeBoard", (6266.67, 425.46, 110), (12, 12, 220), (0, 10, 0), "wood_dark")
    spawn_box("S2_NoticeBoardPost_02", "Cylinder", folder + "/NoticeBoard", (6233.33, 614.54, 110), (12, 12, 220), (0, 10, 0), "wood_dark")
    spawn_box("S2_NoticePaperTorn", "Plane", folder + "/NoticeBoard", (6240.35, 518.30, 155), (80, 50, 1), (90, 190, 0), "ui_paper")


def build_segment_c():
    folder = "03_SegmentC_ThreshingYardPool"
    yard = folder + "/RightYard"
    ridge = folder + "/LeftRidge"
    pool = folder + "/Pool"
    shrine = folder + "/ShrineRaised"
    spawn_box("S3_Ground_Back", "Cube", folder, (7925, 0, -30), (2450, 4000, 60), (0, 0, 0), "ground_soil")
    spawn_box("S3_Ground_Front", "Cube", folder, (10825, 0, -30), (750, 4000, 60), (0, 0, 0), "ground_soil")
    spawn_box("S3_Ground_LeftOfPool", "Cube", folder, (9600, -1225, -30), (900, 1550, 60), (0, 0, 0), "ground_soil")
    spawn_box("S3_Ground_RightOfPool", "Cube", folder, (9600, 1225, -30), (900, 1550, 60), (0, 0, 0), "ground_soil")
    spawn_box("S3_PoolBasinFloor", "Cylinder", pool, (9600, 0, -100), (900, 900, 20), (0, 0, 0), "ink")
    spawn_box("S3_PoolLiquidSurface", "Cylinder", pool, (9600, 0, -78), (880, 880, 4), (0, 0, 0), "amber")
    spawn_box("S3_PoolRim_N", "Cube", pool, (9600, -465, -12), (940, 30, 24), (0, 0, 0), "wood_dark")
    spawn_box("S3_PoolRim_S", "Cube", pool, (9600, 465, -12), (940, 30, 24), (0, 0, 0), "wood_dark")
    spawn_box("S3_PoolRim_W", "Cube", pool, (9135, 0, -12), (30, 940, 24), (0, 0, 0), "wood_dark")
    spawn_box("S3_PoolRim_E", "Cube", pool, (10065, 0, -12), (30, 940, 24), (0, 0, 0), "wood_dark")
    spawn_box("S3_PoolBindMarker", "Cube", pool, (9600, -540, 2), (60, 60, 4), (0, 0, 0), "wine")
    spawn_box("S3_ThreshingYard", "Cube", yard, (8400, 1250, 2), (1600, 1400, 4), (0, 0, 0), "fog")
    paper_spots = ((8100, 1150, 15), (8350, 1350, 45), (8650, 1100, 70), (8800, 1400, 110))
    for index, spot in enumerate(paper_spots):
        spawn_box("S3_MoldyRedPaper_%02d" % (index + 1), "Plane", yard, (spot[0], spot[1], 4.5), (40, 28, 1), (90, spot[2], 0), "wine")
    dreg_spots = ((8200, 1300), (8420, 1200), (8550, 1420), (8780, 1250))
    for index, spot in enumerate(dreg_spots):
        spawn_box("S3_LeesDregs_%02d" % (index + 1), "Cube", yard, (spot[0], spot[1], 3.5), (50, 40, 3), (0, index * 25, 0), "amber")
    spawn_box("S3_MudWallHouse_A", "Cube", yard, (9000, 1750, 110), (800, 60, 220), (0, 0, 0), "ground_soil")
    spawn_box("S3_MudWallHouse_B", "Cube", yard, (7800, 1750, 100), (600, 60, 200), (0, 0, 0), "ground_soil")
    spawn_box("S3_AmnesiacVillager_A", "Cylinder", yard, (8300, 1150, 85), (60, 60, 170), (0, 180, 0), "fog")
    spawn_box("S3_AmnesiacVillager_B", "Cylinder", yard, (8700, 1400, 85), (60, 60, 170), (0, 165, 0), "fog")
    spawn_box("S3_FieldRidge", "Cube", ridge, (8400, -1400, 14), (2400, 300, 28), (0, 0, 0), "ground_cool")
    for index in range(9):
        spawn_box("S3_FencePost_%02d" % (index + 1), "Cylinder", ridge, (7200 + index * 300, -1150, 55), (10, 10, 110), (0, 0, 0), "wood_dark")
    spawn_box("S3_FenceRail_Upper", "Cube", ridge, (8400, -1150, 85), (2400, 8, 12), (0, 0, 0), "wood_dark")
    spawn_box("S3_FenceRail_Lower", "Cube", ridge, (8400, -1150, 40), (2400, 8, 12), (0, 0, 0), "wood_dark")
    spawn_box("S3_FieldDummyA_Body", "Cylinder", ridge, (8400, -1500, 113), (50, 50, 170), (0, 90, 0), "wood_dark")
    spawn_box("S3_FieldDummyA_Arms", "Cube", ridge, (8400, -1500, 155), (160, 20, 20), (0, 0, 0), "wood_dark")
    spawn_box("S3_ShrinePlatform", "Cube", shrine, (10950, 0, 56), (500, 1200, 112), (0, 0, 0), "ground_soil")
    spawn_box("S3_ShrineStep_L1", "Cube", shrine, (10600, 0, 28), (200, 600, 56), (0, 0, 0), "ground_soil")
    spawn_box("S3_ShrinePillar_L", "Cylinder", shrine, (11100, -420, 322), (50, 50, 420), (0, 0, 0), "wine")
    spawn_box("S3_ShrinePillar_R", "Cylinder", shrine, (11100, 420, 322), (50, 50, 420), (0, 0, 0), "wine")
    spawn_box("S3_ShrineEavesBeam", "Cube", shrine, (11100, 0, 532), (160, 1000, 60), (0, 0, 0), "ink")
    spawn_box("S3_ShrineEavesTip_L", "Cube", shrine, (11180, -480, 556), (180, 120, 24), (0, 0, -12), "ink")
    spawn_box("S3_ShrineEavesTip_R", "Cube", shrine, (11180, 480, 556), (180, 120, 24), (0, 0, 12), "ink")
    spawn_box("S3_ShrineVisitedMarker", "Cube", shrine, (10950, 0, 114), (60, 60, 4), (0, 0, 0), "wine")


def run():
    clear_previous()
    spawn_player_start()
    build_segment_a()
    build_segment_b()
    build_segment_c()
    count = len([actor for actor in get_actor_subsystem().get_all_level_actors() if actor.get_actor_label().startswith(PREFIX)])
    unreal.log("Xun prologue blockout spawned actors: %d" % count)
    return count


run()
