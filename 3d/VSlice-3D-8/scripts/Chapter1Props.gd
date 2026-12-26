extends RefCounted

const GameConfig = preload("res://scripts/GameConfig.gd")
const Chapter1Config = preload("res://scripts/Chapter1Config.gd")
const PrologueConfig = preload("res://scripts/PrologueConfig.gd")

const PROP_FIELDS: Array[String] = [
	"id", "export_id", "name", "category", "pos", "rot_y_deg",
	"parts", "collision_parts", "collision_size", "collision_radius", "collision_height",
	"collision_layer", "collision_layer_name", "cam_block", "standable",
	"material_slot", "color", "future_model_path", "verify_kind", "light_mode",
]

const HALL_WALL_THICKNESS: float = 0.6
const HALL_DOOR_WIDTH: float = 6.4
const HALL_DOOR_CENTER: Vector3 = Vector3(14.0, 0.0, -11.0)
const HALL_DOOR_GAP_MIN_X: float = 10.8
const HALL_DOOR_GAP_MAX_X: float = 17.2
const HALL_ROOF_THICKNESS: float = 0.35
const HALL_INNER_CENTER: Vector3 = Vector3(14.0, 1.8, -15.0)
const HALL_INNER_SIZE: Vector3 = Vector3(26.8, 3.6, 6.8)

const POOL_OUTER_RADIUS: float = 2.2
const POOL_INNER_RADIUS: float = 1.4
const POOL_RIM_HEIGHT: float = 0.56
const POOL_SURFACE_Y: float = -0.35
const POOL_RIM_SEGMENTS: int = 8
const POOL_RIM_SEGMENT_SIZE: Vector3 = Vector3(1.62, 0.56, 0.95)
const POOL_RIM_SEGMENT_RADIUS: float = 1.78
const POOL_HOLE_HALF: float = 1.5
const POOL_SURFACE_MATERIAL_SLOT: String = "pool_surface"

const STUMP_MODEL_TOP_RADIUS_FACTOR: float = 1.08
const STUMP_COLLISION_RADIUS_FACTOR: float = 0.85
const STUMP_MESH_RADIAL_SEGMENTS: int = 10

const HALL_SHELL: Array[Dictionary] = [
	{"id": "hall_shell_north", "name": "祠堂北墙", "pos": Vector3(14.0, 1.8, -18.7), "size": Vector3(28.0, 3.6, 0.6), "color": Color(0.27, 0.20, 0.19), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_south_w", "name": "祠堂南墙西段", "pos": Vector3(5.4, 1.8, -11.3), "size": Vector3(10.8, 3.6, 0.6), "color": Color(0.27, 0.20, 0.19), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_south_e", "name": "祠堂南墙东段", "pos": Vector3(22.6, 1.8, -11.3), "size": Vector3(10.8, 3.6, 0.6), "color": Color(0.27, 0.20, 0.19), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_west", "name": "祠堂西墙", "pos": Vector3(0.3, 1.8, -15.0), "size": Vector3(0.6, 3.6, 8.0), "color": Color(0.27, 0.20, 0.19), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_east", "name": "祠堂东墙", "pos": Vector3(27.7, 1.8, -15.0), "size": Vector3(0.6, 3.6, 8.0), "color": Color(0.27, 0.20, 0.19), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_roof", "name": "祠堂屋顶", "pos": Vector3(14.0, 3.425, -15.0), "size": Vector3(28.8, 0.35, 8.8), "color": Color(0.20, 0.15, 0.14), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 3.6},
	{"id": "hall_shell_eave_w", "name": "祠堂西侧屋檐", "pos": Vector3(5.4, 1.85, -10.2), "size": Vector3(10.0, 0.30, 1.6), "color": Color(0.34, 0.25, 0.20), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 2.0},
	{"id": "hall_shell_eave_e", "name": "祠堂东侧屋檐", "pos": Vector3(22.6, 1.85, -10.2), "size": Vector3(10.0, 0.30, 1.6), "color": Color(0.34, 0.25, 0.20), "collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "top_y": 2.0},
]

const HALL_BEAMS: Array[Dictionary] = [
	{"id": "hall_beam_1", "name": "祠堂内梁 1", "pos": Vector3(14.0, 3.15, -17.2), "size": Vector3(26.0, 0.22, 0.30), "color": Color(0.36, 0.26, 0.18)},
	{"id": "hall_beam_2", "name": "祠堂内梁 2", "pos": Vector3(14.0, 3.15, -14.8), "size": Vector3(26.0, 0.22, 0.30), "color": Color(0.36, 0.26, 0.18)},
	{"id": "hall_beam_3", "name": "祠堂内梁 3", "pos": Vector3(14.0, 3.15, -12.4), "size": Vector3(26.0, 0.22, 0.30), "color": Color(0.36, 0.26, 0.18)},
]

const POOL_SPEC: Dictionary = {
	"pos": GameConfig.POOL_POS,
	"shape": "octagonal_ring",
	"outer_radius": POOL_OUTER_RADIUS,
	"inner_radius": POOL_INNER_RADIUS,
	"rim_width": 0.8,
	"rim_height": POOL_RIM_HEIGHT,
	"rim_top_y": POOL_RIM_HEIGHT,
	"rim_segment_count": POOL_RIM_SEGMENTS,
	"rim_segment_size": POOL_RIM_SEGMENT_SIZE,
	"rim_segment_radius": POOL_RIM_SEGMENT_RADIUS,
	"surface_y": POOL_SURFACE_Y,
	"surface_material_slot": POOL_SURFACE_MATERIAL_SLOT,
	"rim_walkable": true,
	"rim_collision_layer": GameConfig.LAYER_WORLD,
	"basin_floor_y": -0.55,
	"hole_half_size": POOL_HOLE_HALF,
	"formal_reflection_or_ripple": false,
	"interact_radius": GameConfig.INTERACT_RADIUS_POOL,
}

const PROPS: Array[Dictionary] = [
	{
		"id": "chen", "export_id": "", "name": "陈老栓", "category": "npc",
		"pos": GameConfig.CHEN_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.6, 1.6, 0.6), "pos": Vector3(0.0, 0.8, 0.0), "color": Color(0.62, 0.52, 0.36)},
			{"shape": "box", "size": Vector3(0.36, 0.36, 0.36), "pos": Vector3(0.0, 1.85, 0.0), "color": Color(0.80, 0.70, 0.52)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.6, 1.9, 0.6), "collision_offset": Vector3(0.0, 0.95, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "npc_elder", "color": Color(0.62, 0.52, 0.36),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "notice", "export_id": "", "name": "祠堂告示牌", "category": "interactable",
		"pos": GameConfig.NOTICE_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.3, 1.4, 0.16), "pos": Vector3(0.0, 1.0, 0.0), "color": Color(0.76, 0.68, 0.50)},
			{"shape": "box", "size": Vector3(0.16, 0.9, 0.16), "pos": Vector3(-0.5, 0.45, 0.0), "color": Color(0.42, 0.32, 0.22)},
			{"shape": "box", "size": Vector3(0.16, 0.9, 0.16), "pos": Vector3(0.5, 0.45, 0.0), "color": Color(0.42, 0.32, 0.22)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.3, 1.9, 0.22), "collision_offset": Vector3(0.0, 0.95, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.76, 0.68, 0.50),
		"future_model_path": "", "verify_kind": "signboard", "light_mode": "",
	},
	{
		"id": "memory_villager", "export_id": "", "name": "失忆村民", "category": "npc",
		"pos": PrologueConfig.MEMORY_VILLAGER_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.56, 1.45, 0.44), "pos": Vector3(0.0, 0.725, 0.0), "color": Color(0.58, 0.60, 0.60)},
			{"shape": "box", "size": Vector3(0.40, 0.40, 0.38), "pos": Vector3(0.0, 1.66, 0.0), "color": Color(0.88, 0.86, 0.78)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.56, 1.86, 0.44), "collision_offset": Vector3(0.0, 0.93, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "npc_villager", "color": Color(0.58, 0.60, 0.60),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "altar", "export_id": "", "name": "祠堂供桌", "category": "interactable",
		"pos": GameConfig.ALTAR_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.6, 0.8, 0.7), "pos": Vector3(0.0, 0.4, 0.0), "color": Color(0.44, 0.28, 0.20)},
			{"shape": "box", "size": Vector3(0.5, 0.14, 0.3), "pos": Vector3(0.3, 0.88, 0.0), "color": Color(0.85, 0.80, 0.62)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.6, 0.9, 0.7), "collision_offset": Vector3(0.0, 0.45, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.44, 0.28, 0.20),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "lamp", "export_id": "", "name": "长明灯", "category": "interactable",
		"pos": GameConfig.LAMP_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.22, 1.3, 0.22), "pos": Vector3(0.0, 0.65, 0.0), "color": Color(0.38, 0.28, 0.18)},
			{"shape": "box", "size": Vector3(0.46, 0.42, 0.46), "pos": Vector3(0.0, 1.5, 0.0), "color": Color(1.0, 0.76, 0.32), "em": Color(1.0, 0.68, 0.24), "energy": 0.8},
		],
		"collision_shape": "box", "collision_size": Vector3(0.46, 1.71, 0.46), "collision_offset": Vector3(0.0, 0.855, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.38, 0.28, 0.18),
		"future_model_path": "", "verify_kind": "", "light_mode": "fake",
	},
	{
		"id": "paper", "export_id": "", "name": "红纸人", "category": "interactable",
		"pos": GameConfig.PAPER_FIGURE_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.5, 1.15, 0.22), "pos": Vector3(0.0, 0.58, 0.0), "color": Color(0.82, 0.22, 0.18)},
			{"shape": "box", "size": Vector3(0.34, 0.34, 0.26), "pos": Vector3(0.0, 1.32, 0.0), "color": Color(0.86, 0.30, 0.24)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.5, 1.49, 0.26), "collision_offset": Vector3(0.0, 0.745, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "paper_red", "color": Color(0.82, 0.22, 0.18),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "blow_lamp", "export_id": "", "name": "吹灯点", "category": "taboo_point",
		"pos": GameConfig.BLOW_LAMP_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.18, 1.2, 0.18), "pos": Vector3(0.0, 0.6, 0.0), "color": Color(0.38, 0.28, 0.18)},
			{"shape": "box", "size": Vector3(0.4, 0.34, 0.4), "pos": Vector3(0.0, 1.38, 0.0), "color": Color(1.0, 0.70, 0.26), "em": Color(1.0, 0.62, 0.20), "energy": 0.9},
		],
		"collision_shape": "box", "collision_size": Vector3(0.4, 1.55, 0.4), "collision_offset": Vector3(0.0, 0.775, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.38, 0.28, 0.18),
		"future_model_path": "", "verify_kind": "", "light_mode": "fake",
	},
	{
		"id": "seal_altar", "export_id": "", "name": "封坛台", "category": "interactable",
		"pos": GameConfig.SEAL_ALTAR_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.3, 0.9, 0.9), "pos": Vector3(0.0, 0.45, 0.0), "color": Color(0.34, 0.30, 0.38)},
			{"shape": "box", "size": Vector3(0.6, 0.9, 0.6), "pos": Vector3(0.0, 1.35, 0.0), "color": Color(0.30, 0.22, 0.20)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.3, 1.8, 0.9), "collision_offset": Vector3(0.0, 0.9, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_stone", "color": Color(0.34, 0.30, 0.38),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "temple", "export_id": "", "name": "土地庙", "category": "interactable",
		"pos": GameConfig.LAND_TEMPLE_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.9, 0.9, 1.3), "pos": Vector3(0.0, 0.45, 0.0), "color": Color(0.42, 0.34, 0.26)},
			{"shape": "box", "size": Vector3(2.2, 0.18, 1.6), "pos": Vector3(0.0, 0.99, 0.0), "color": Color(0.34, 0.24, 0.20)},
			{"shape": "box", "size": Vector3(0.28, 0.42, 0.28), "pos": Vector3(0.0, 1.28, 0.0), "color": Color(1.0, 0.78, 0.36), "em": Color(1.0, 0.66, 0.24), "energy": 0.7},
		],
		"collision_shape": "box", "collision_size": Vector3(2.2, 1.49, 1.6), "collision_offset": Vector3(0.0, 0.745, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "temple_stone", "color": Color(0.42, 0.34, 0.26),
		"future_model_path": "", "verify_kind": "", "light_mode": "fake",
	},
	{
		"id": "bell", "export_id": "", "name": "更鼓", "category": "rule_switch",
		"pos": GameConfig.DAY_NIGHT_BELL_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.5, 1.6, 0.5), "pos": Vector3(0.0, 0.8, 0.0), "color": Color(0.36, 0.30, 0.22)},
			{"shape": "box", "size": Vector3(1.1, 0.72, 0.72), "pos": Vector3(0.0, 1.25, 0.0), "color": Color(0.58, 0.30, 0.22), "em": Color(0.8, 0.36, 0.20), "energy": 0.25},
		],
		"collision_shape": "box", "collision_size": Vector3(1.1, 1.61, 0.72), "collision_offset": Vector3(0.0, 0.805, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.36, 0.30, 0.22),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "villager", "export_id": "", "name": "村民（规则试探）", "category": "rule_trial",
		"pos": GameConfig.RULE_VILLAGER_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.56, 1.5, 0.44), "pos": Vector3(0.0, 0.75, 0.0), "color": Color(0.62, 0.54, 0.40)},
			{"shape": "box", "size": Vector3(0.38, 0.38, 0.36), "pos": Vector3(0.0, 1.68, 0.0), "color": Color(0.80, 0.70, 0.54)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.56, 1.87, 0.44), "collision_offset": Vector3(0.0, 0.935, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "npc_villager", "color": Color(0.62, 0.54, 0.40),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "fake", "export_id": "", "name": "假人（规则试探）", "category": "rule_trial",
		"pos": GameConfig.RULE_FAKE_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.54, 1.45, 0.42), "pos": Vector3(0.0, 0.72, 0.0), "color": Color(0.72, 0.56, 0.58)},
			{"shape": "box", "size": Vector3(0.38, 0.38, 0.36), "pos": Vector3(0.0, 1.63, 0.0), "color": Color(0.88, 0.68, 0.64), "em": Color(0.8, 0.3, 0.28), "energy": 0.2},
		],
		"collision_shape": "box", "collision_size": Vector3(0.54, 1.82, 0.42), "collision_offset": Vector3(0.0, 0.91, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "dummy_fake", "color": Color(0.72, 0.56, 0.58),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "go_out", "export_id": "", "name": "村口门槛（出门）", "category": "rule_trial",
		"pos": GameConfig.RULE_GO_OUT_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.28, 1.9, 0.28), "pos": Vector3(-0.8, 0.95, 0.0), "color": Color(0.40, 0.30, 0.22)},
			{"shape": "box", "size": Vector3(0.28, 1.9, 0.28), "pos": Vector3(0.8, 0.95, 0.0), "color": Color(0.40, 0.30, 0.22)},
			{"shape": "box", "size": Vector3(1.9, 0.26, 0.32), "pos": Vector3(0.0, 1.92, 0.0), "color": Color(0.48, 0.34, 0.22)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.9, 2.05, 0.32), "collision_offset": Vector3(0.0, 1.025, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.40, 0.30, 0.22),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "call_name", "export_id": "", "name": "叫名应答点", "category": "rule_trial",
		"pos": GameConfig.RULE_CALL_NAME_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.4, 1.5, 0.24), "pos": Vector3(0.0, 0.9, 0.0), "color": Color(0.30, 0.26, 0.24)},
			{"shape": "box", "size": Vector3(0.5, 0.5, 0.16), "pos": Vector3(0.0, 1.35, -0.18), "color": Color(0.78, 0.68, 0.54)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.4, 1.5, 0.24), "collision_offset": Vector3(0.0, 0.9, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_stone", "color": Color(0.30, 0.26, 0.24),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "offering", "export_id": "", "name": "村里供品", "category": "rule_trial",
		"pos": GameConfig.RULE_OFFERING_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(1.1, 0.5, 1.0), "pos": Vector3(0.0, 0.25, 0.0), "color": Color(0.48, 0.34, 0.20)},
			{"shape": "box", "size": Vector3(0.34, 0.26, 0.34), "pos": Vector3(-0.24, 0.63, 0.0), "color": Color(0.86, 0.32, 0.26)},
			{"shape": "box", "size": Vector3(0.34, 0.26, 0.34), "pos": Vector3(0.24, 0.63, 0.0), "color": Color(0.90, 0.72, 0.30)},
		],
		"collision_shape": "box", "collision_size": Vector3(1.1, 0.76, 1.0), "collision_offset": Vector3(0.0, 0.38, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "prop_wood", "color": Color(0.48, 0.34, 0.20),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "old_tree", "export_id": "", "name": "村口老槐树", "category": "landmark",
		"pos": Chapter1Config.OLD_TREE_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.42, "radius_bottom": 0.62, "height": 5.0, "radial_segments": 12, "pos": Vector3(0.0, 2.5, 0.0), "color": Color(0.32, 0.24, 0.16)},
			{"shape": "box", "size": Vector3(2.8, 1.15, 2.6), "pos": Vector3(0.0, 4.55, 0.0), "color": Color(0.24, 0.34, 0.24)},
			{"shape": "box", "size": Vector3(1.7, 0.8, 1.5), "pos": Vector3(0.7, 3.75, -0.45), "color": Color(0.20, 0.30, 0.20)},
			{"shape": "box", "size": Vector3(1.2, 0.7, 1.3), "pos": Vector3(-0.75, 3.65, 0.5), "color": Color(0.22, 0.32, 0.22)},
		],
		"collision_shape": "cyl", "collision_radius": 0.55, "collision_height": 5.0, "collision_offset": Vector3(0.0, 2.5, 0.0),
		"collision_layer": GameConfig.CAM_BLOCK_LAYER, "cam_block": true, "standable": false,
		"material_slot": "tree_bark", "color": Color(0.32, 0.24, 0.16),
		"future_model_path": "", "verify_kind": "", "light_mode": "", "landmark_height": 5.0,
	},
	{
		"id": "well", "export_id": "", "name": "村东枯井", "category": "explore_point",
		"pos": Chapter1Config.WELL_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(2.0, 0.56, 0.32), "pos": Vector3(0.0, 0.28, -0.84), "color": Color(0.34, 0.30, 0.26)},
			{"shape": "box", "size": Vector3(2.0, 0.56, 0.32), "pos": Vector3(0.0, 0.28, 0.84), "color": Color(0.34, 0.30, 0.26)},
			{"shape": "box", "size": Vector3(0.32, 0.56, 1.36), "pos": Vector3(-0.84, 0.28, 0.0), "color": Color(0.34, 0.30, 0.26)},
			{"shape": "box", "size": Vector3(0.32, 0.56, 1.36), "pos": Vector3(0.84, 0.28, 0.0), "color": Color(0.34, 0.30, 0.26)},
			{"shape": "box", "size": Vector3(1.5, 0.04, 1.5), "pos": Vector3(0.0, 0.03, 0.0), "color": Color(0.04, 0.05, 0.07), "tag": "hole"},
		],
		"collision_parts": [
			{"shape": "box", "size": Vector3(2.0, 0.56, 0.32), "pos": Vector3(0.0, 0.28, -0.84)},
			{"shape": "box", "size": Vector3(2.0, 0.56, 0.32), "pos": Vector3(0.0, 0.28, 0.84)},
			{"shape": "box", "size": Vector3(0.32, 0.56, 1.36), "pos": Vector3(-0.84, 0.28, 0.0)},
			{"shape": "box", "size": Vector3(0.32, 0.56, 1.36), "pos": Vector3(0.84, 0.28, 0.0)},
		],
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.56,
		"material_slot": "well_stone", "color": Color(0.34, 0.30, 0.26),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "back_path", "export_id": "", "name": "后山小径", "category": "explore_point",
		"pos": Chapter1Config.BACK_PATH_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(2.6, 0.06, 1.6), "pos": Vector3(0.4, 0.03, 0.0), "color": Color(0.42, 0.38, 0.28)},
			{"shape": "box", "size": Vector3(0.24, 1.7, 0.24), "pos": Vector3(-0.6, 0.85, -0.7), "color": Color(0.40, 0.30, 0.22)},
			{"shape": "box", "size": Vector3(0.24, 1.7, 0.24), "pos": Vector3(-0.6, 0.85, 0.7), "color": Color(0.40, 0.30, 0.22)},
		],
		"collision_parts": [
			{"shape": "box", "size": Vector3(0.24, 1.7, 0.24), "pos": Vector3(-0.6, 0.85, -0.7)},
			{"shape": "box", "size": Vector3(0.24, 1.7, 0.24), "pos": Vector3(-0.6, 0.85, 0.7)},
		],
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "path_dirt", "color": Color(0.42, 0.38, 0.28),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "yard", "export_id": "", "name": "晒谷场", "category": "arena",
		"pos": Chapter1Config.YARD_POS, "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(4.2, 0.05, 4.2), "pos": Vector3(0.0, 0.03, 0.0), "color": Color(0.36, 0.34, 0.24)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(1.46, 0.55, 1.46), "color": Color(0.46, 0.38, 0.24)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(-1.46, 0.55, 1.46), "color": Color(0.46, 0.38, 0.24)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(-1.46, 0.55, -1.46), "color": Color(0.46, 0.38, 0.24)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(1.46, 0.55, -1.46), "color": Color(0.46, 0.38, 0.24)},
		],
		"collision_parts": [
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(1.46, 0.55, 1.46)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(-1.46, 0.55, 1.46)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(-1.46, 0.55, -1.46)},
			{"shape": "box", "size": Vector3(0.24, 1.1, 0.24), "pos": Vector3(1.46, 0.55, -1.46)},
		],
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "yard_soil", "color": Color(0.36, 0.34, 0.24),
		"future_model_path": "", "verify_kind": "ground_zone", "light_mode": "",
	},
	{
		"id": "stump_pool_large", "export_id": "stump_pool_large", "name": "树桩·酒糟池大", "category": "verify_stump",
		"pos": Vector3(-17.8, 0.0, -2.6), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.39, "radius_bottom": 0.4212, "height": 0.68, "radial_segments": STUMP_MESH_RADIAL_SEGMENTS, "pos": Vector3(0.0, 0.34, 0.0), "color": Color(0.36, 0.25, 0.16)},
		],
		"collision_shape": "cyl", "collision_radius": 0.3315, "collision_height": 0.68, "collision_offset": Vector3(0.0, 0.34, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.68,
		"material_slot": "stump_bark", "color": Color(0.36, 0.25, 0.16),
		"future_model_path": "", "verify_kind": "stump", "light_mode": "",
		"model_radius": 0.39, "model_diameter": 0.78, "height": 0.68, "collision_radius_factor": STUMP_COLLISION_RADIUS_FACTOR,
	},
	{
		"id": "stump_pool_small", "export_id": "stump_pool_small", "name": "树桩·酒糟池小", "category": "verify_stump",
		"pos": Vector3(-24.4, 0.0, -1.0), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.31, "radius_bottom": 0.3348, "height": 0.55, "radial_segments": STUMP_MESH_RADIAL_SEGMENTS, "pos": Vector3(0.0, 0.275, 0.0), "color": Color(0.40, 0.29, 0.19)},
		],
		"collision_shape": "cyl", "collision_radius": 0.2635, "collision_height": 0.55, "collision_offset": Vector3(0.0, 0.275, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.55,
		"material_slot": "stump_bark", "color": Color(0.40, 0.29, 0.19),
		"future_model_path": "", "verify_kind": "stump", "light_mode": "",
		"model_radius": 0.31, "model_diameter": 0.62, "height": 0.55, "collision_radius_factor": STUMP_COLLISION_RADIUS_FACTOR,
	},
	{
		"id": "stump_old_tree", "export_id": "stump_old_tree", "name": "树桩·老槐树下", "category": "verify_stump",
		"pos": Vector3(-24.8, 0.0, 10.8), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.35, "radius_bottom": 0.378, "height": 0.62, "radial_segments": STUMP_MESH_RADIAL_SEGMENTS, "pos": Vector3(0.0, 0.31, 0.0), "color": Color(0.34, 0.24, 0.16)},
		],
		"collision_shape": "cyl", "collision_radius": 0.2975, "collision_height": 0.62, "collision_offset": Vector3(0.0, 0.31, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.62,
		"material_slot": "stump_bark", "color": Color(0.34, 0.24, 0.16),
		"future_model_path": "", "verify_kind": "stump", "light_mode": "",
		"model_radius": 0.35, "model_diameter": 0.70, "height": 0.62, "collision_radius_factor": STUMP_COLLISION_RADIUS_FACTOR,
	},
	{
		"id": "stump_yard", "export_id": "stump_yard", "name": "树桩·晒谷场边", "category": "verify_stump",
		"pos": Vector3(13.8, 0.0, 0.5), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.38, "radius_bottom": 0.4104, "height": 0.70, "radial_segments": STUMP_MESH_RADIAL_SEGMENTS, "pos": Vector3(0.0, 0.35, 0.0), "color": Color(0.38, 0.27, 0.18)},
		],
		"collision_shape": "cyl", "collision_radius": 0.323, "collision_height": 0.70, "collision_offset": Vector3(0.0, 0.35, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.70,
		"material_slot": "stump_bark", "color": Color(0.38, 0.27, 0.18),
		"future_model_path": "", "verify_kind": "stump", "light_mode": "",
		"model_radius": 0.38, "model_diameter": 0.76, "height": 0.70, "collision_radius_factor": STUMP_COLLISION_RADIUS_FACTOR,
	},
	{
		"id": "stump_back_path", "export_id": "stump_back_path", "name": "树桩·后山小径口", "category": "verify_stump",
		"pos": Vector3(-22.8, 0.0, -15.3), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.36, "radius_bottom": 0.3888, "height": 0.66, "radial_segments": STUMP_MESH_RADIAL_SEGMENTS, "pos": Vector3(0.0, 0.33, 0.0), "color": Color(0.37, 0.26, 0.17)},
		],
		"collision_shape": "cyl", "collision_radius": 0.306, "collision_height": 0.66, "collision_offset": Vector3(0.0, 0.33, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.66,
		"material_slot": "stump_bark", "color": Color(0.37, 0.26, 0.17),
		"future_model_path": "", "verify_kind": "stump", "light_mode": "",
		"model_radius": 0.36, "model_diameter": 0.72, "height": 0.66, "collision_radius_factor": STUMP_COLLISION_RADIUS_FACTOR,
	},
	{
		"id": "haystack_yard_low", "export_id": "haystack_yard_low", "name": "草垛·低（0.56m）", "category": "height_merge",
		"pos": Vector3(6.6, 0.0, -0.8), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.80, "radius_bottom": 0.85, "height": 0.56, "radial_segments": 10, "pos": Vector3(0.0, 0.28, 0.0), "color": Color(0.72, 0.60, 0.30)},
		],
		"collision_shape": "cyl", "collision_radius": 0.80, "collision_height": 0.56, "collision_offset": Vector3(0.0, 0.28, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 0.56,
		"material_slot": "hay", "color": Color(0.72, 0.60, 0.30),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "haystack_yard_high", "export_id": "haystack_yard_high", "name": "草垛·双叠（1.12m）", "category": "height_merge",
		"pos": Vector3(5.2, 0.0, -2.2), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "cyl", "radius_top": 0.82, "radius_bottom": 0.86, "height": 0.56, "radial_segments": 10, "pos": Vector3(0.0, 0.28, 0.0), "color": Color(0.68, 0.56, 0.28)},
			{"shape": "cyl", "radius_top": 0.58, "radius_bottom": 0.64, "height": 0.56, "radial_segments": 10, "pos": Vector3(0.0, 0.84, 0.0), "color": Color(0.78, 0.66, 0.34)},
		],
		"collision_parts": [
			{"shape": "cyl", "radius": 0.82, "height": 0.56, "pos": Vector3(0.0, 0.28, 0.0)},
			{"shape": "cyl", "radius": 0.58, "height": 0.56, "pos": Vector3(0.0, 0.84, 0.0)},
		],
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": true, "top_y": 1.12,
		"material_slot": "hay", "color": Color(0.68, 0.56, 0.28),
		"future_model_path": "", "verify_kind": "", "light_mode": "",
	},
	{
		"id": "verify_scarecrow_yard", "export_id": "verify_scarecrow_yard", "name": "稻草人·晒谷场边", "category": "verify_scarecrow",
		"pos": Vector3(12.8, 0.0, 3.3), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.26, 1.8, 0.26), "pos": Vector3(0.0, 0.9, 0.0), "color": Color(0.42, 0.32, 0.20)},
			{"shape": "box", "size": Vector3(1.2, 0.16, 0.18), "pos": Vector3(0.0, 1.35, 0.0), "color": Color(0.42, 0.32, 0.20)},
			{"shape": "box", "size": Vector3(0.62, 0.62, 0.34), "pos": Vector3(0.0, 1.25, 0.0), "color": Color(0.72, 0.60, 0.32)},
			{"shape": "box", "size": Vector3(0.46, 0.12, 0.46), "pos": Vector3(0.0, 1.78, 0.0), "color": Color(0.52, 0.42, 0.24)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.30, 1.84, 0.30), "collision_offset": Vector3(0.0, 0.92, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "scarecrow_straw", "color": Color(0.72, 0.60, 0.32),
		"future_model_path": "", "verify_kind": "scarecrow", "light_mode": "",
	},
	{
		"id": "verify_scarecrow_road", "export_id": "verify_scarecrow_road", "name": "稻草人·村道田边", "category": "verify_scarecrow",
		"pos": Vector3(-2.6, 0.0, 4.6), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.26, 1.7, 0.26), "pos": Vector3(0.0, 0.85, 0.0), "color": Color(0.42, 0.32, 0.20)},
			{"shape": "box", "size": Vector3(1.1, 0.16, 0.18), "pos": Vector3(0.0, 1.3, 0.0), "color": Color(0.42, 0.32, 0.20)},
			{"shape": "box", "size": Vector3(0.58, 0.58, 0.34), "pos": Vector3(0.0, 1.2, 0.0), "color": Color(0.68, 0.56, 0.30)},
			{"shape": "box", "size": Vector3(0.44, 0.12, 0.44), "pos": Vector3(0.0, 1.68, 0.0), "color": Color(0.50, 0.40, 0.24)},
		],
		"collision_shape": "box", "collision_size": Vector3(0.30, 1.74, 0.30), "collision_offset": Vector3(0.0, 0.87, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "scarecrow_straw", "color": Color(0.68, 0.56, 0.30),
		"future_model_path": "", "verify_kind": "scarecrow", "light_mode": "",
	},
	{
		"id": "verify_lantern_gate", "export_id": "verify_lantern_gate", "name": "灯笼·村口（真光）", "category": "verify_lantern",
		"pos": Vector3(-21.8, 0.0, 14.8), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.14, 2.3, 0.14), "pos": Vector3(0.0, 1.15, 0.0), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.44, 0.10, 0.16), "pos": Vector3(0.0, 2.15, 0.16), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.36, 0.44, 0.36), "pos": Vector3(0.0, 1.92, 0.34), "color": Color(0.86, 0.22, 0.18), "em": Color(1.0, 0.36, 0.22), "energy": 1.7},
		],
		"collision_shape": "box", "collision_size": Vector3(0.18, 2.3, 0.18), "collision_offset": Vector3(0.0, 1.15, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "lantern_red", "color": Color(0.86, 0.22, 0.18),
		"future_model_path": "", "verify_kind": "lantern", "light_mode": "real", "light_id": "village_gate_light",
	},
	{
		"id": "verify_lantern_yard", "export_id": "verify_lantern_yard", "name": "灯笼·晒谷场（真光）", "category": "verify_lantern",
		"pos": Vector3(6.9, 0.0, 3.2), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.14, 2.3, 0.14), "pos": Vector3(0.0, 1.15, 0.0), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.44, 0.10, 0.16), "pos": Vector3(0.0, 2.15, 0.16), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.36, 0.44, 0.36), "pos": Vector3(0.0, 1.92, 0.34), "color": Color(0.90, 0.56, 0.24), "em": Color(1.0, 0.62, 0.28), "energy": 1.6},
		],
		"collision_shape": "box", "collision_size": Vector3(0.18, 2.3, 0.18), "collision_offset": Vector3(0.0, 1.15, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "lantern_warm", "color": Color(0.90, 0.56, 0.24),
		"future_model_path": "", "verify_kind": "lantern", "light_mode": "real", "light_id": "yard_light",
	},
	{
		"id": "verify_lantern_hall", "export_id": "verify_lantern_hall", "name": "灯笼·祠堂门（真光）", "category": "verify_lantern",
		"pos": Vector3(17.0, 0.0, -8.8), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.14, 2.3, 0.14), "pos": Vector3(0.0, 1.15, 0.0), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.44, 0.10, 0.16), "pos": Vector3(0.0, 2.15, 0.16), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.36, 0.44, 0.36), "pos": Vector3(0.0, 1.92, 0.34), "color": Color(0.92, 0.64, 0.30), "em": Color(1.0, 0.66, 0.34), "energy": 1.7},
		],
		"collision_shape": "box", "collision_size": Vector3(0.18, 2.3, 0.18), "collision_offset": Vector3(0.0, 1.15, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "lantern_warm", "color": Color(0.92, 0.64, 0.30),
		"future_model_path": "", "verify_kind": "lantern", "light_mode": "real", "light_id": "hall_door_light",
	},
	{
		"id": "verify_lantern_temple", "export_id": "verify_lantern_temple", "name": "灯笼·土地庙（假光）", "category": "verify_lantern",
		"pos": Vector3(-25.0, 0.0, 3.8), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.14, 2.2, 0.14), "pos": Vector3(0.0, 1.1, 0.0), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.44, 0.10, 0.16), "pos": Vector3(0.0, 2.05, 0.16), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.32, 0.40, 0.32), "pos": Vector3(0.0, 1.84, 0.34), "color": Color(0.82, 0.20, 0.18), "em": Color(1.0, 0.24, 0.18), "energy": 1.5},
		],
		"collision_shape": "box", "collision_size": Vector3(0.18, 2.2, 0.18), "collision_offset": Vector3(0.0, 1.1, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "lantern_red", "color": Color(0.82, 0.20, 0.18),
		"future_model_path": "", "verify_kind": "lantern", "light_mode": "fake", "light_id": "",
	},
	{
		"id": "verify_lantern_pool", "export_id": "verify_lantern_pool", "name": "灯笼·酒糟池（假光）", "category": "verify_lantern",
		"pos": Vector3(-19.0, 0.0, -8.6), "rot_y_deg": 0.0,
		"parts": [
			{"shape": "box", "size": Vector3(0.14, 2.2, 0.14), "pos": Vector3(0.0, 1.1, 0.0), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.44, 0.10, 0.16), "pos": Vector3(0.0, 2.05, 0.16), "color": Color(0.30, 0.22, 0.16)},
			{"shape": "box", "size": Vector3(0.32, 0.40, 0.32), "pos": Vector3(0.0, 1.84, 0.34), "color": Color(0.86, 0.54, 0.22), "em": Color(1.0, 0.58, 0.24), "energy": 1.5},
		],
		"collision_shape": "box", "collision_size": Vector3(0.18, 2.2, 0.18), "collision_offset": Vector3(0.0, 1.1, 0.0),
		"collision_layer": GameConfig.LAYER_WORLD, "cam_block": false, "standable": false,
		"material_slot": "lantern_warm", "color": Color(0.86, 0.54, 0.22),
		"future_model_path": "", "verify_kind": "lantern", "light_mode": "fake", "light_id": "",
	},
]

const REAL_LIGHTS: Array[Dictionary] = [
	{"id": "pool_glow", "name": "酒糟池琥珀光", "node_name": "PoolAmberGlow", "pos": GameConfig.POOL_POS + Vector3(0.0, 1.25, 0.0), "color": Color(0.95, 0.70, 0.28), "energy": 0.75, "range": 9.0, "shadow": false, "pulse": true},
	{"id": "temple_light", "name": "土地庙红光", "node_name": "TempleRedLight", "pos": GameConfig.LAND_TEMPLE_POS + Vector3(0.0, 1.3, 0.3), "color": Color(1.0, 0.28, 0.22), "energy": 1.05, "range": 7.5, "shadow": false, "pulse": false},
	{"id": "hall_door_light", "name": "祠堂门暖光", "node_name": "HallDoorLight", "pos": Vector3(17.0, 2.35, -8.6), "color": Color(1.0, 0.66, 0.36), "energy": 1.15, "range": 9.0, "shadow": false, "pulse": false},
	{"id": "yard_light", "name": "晒谷场暖光", "node_name": "YardWarmLight", "pos": Vector3(6.9, 2.35, 3.4), "color": Color(1.0, 0.64, 0.30), "energy": 0.95, "range": 8.0, "shadow": false, "pulse": false},
	{"id": "village_gate_light", "name": "村口红灯笼光", "node_name": "VillageGateLight", "pos": Vector3(-21.8, 2.35, 15.0), "color": Color(1.0, 0.44, 0.30), "energy": 1.0, "range": 8.0, "shadow": false, "pulse": false},
]

const ISOLATED_REAL_LIGHTS: Array[Dictionary] = [
	{"id": "cellar_red_light", "name": "枯井地窖红光（独立传送区）", "node_name": "CellarRedLight", "pos": Chapter1Config.CELLAR_ORIGIN + Vector3(0.0, 2.4, 0.0), "color": Color(0.82, 0.42, 0.36), "energy": 1.1, "range": 12.0, "shadow": false, "zone": "cellar", "isolated": true},
]

const FIVE_VERIFY_SLOTS: Array[Dictionary] = [
	{"slot": "lantern", "name": "灯笼", "ids": ["verify_lantern_gate", "verify_lantern_yard", "verify_lantern_hall", "verify_lantern_temple", "verify_lantern_pool"], "real_light_ids": ["village_gate_light", "yard_light", "hall_door_light"], "fake_light_ids": ["verify_lantern_temple", "verify_lantern_pool"], "future_model_path": ""},
	{"slot": "signboard", "name": "告示牌", "ids": ["notice"], "future_model_path": ""},
	{"slot": "scarecrow", "name": "稻草人", "ids": ["verify_scarecrow_yard", "verify_scarecrow_road"], "future_model_path": ""},
	{"slot": "stump", "name": "树桩", "ids": ["stump_pool_large", "stump_pool_small", "stump_old_tree", "stump_yard", "stump_back_path"], "future_model_path": ""},
	{"slot": "ground_zone", "name": "地面分区", "ids": ["ground", "ch1_threshing_yard", "wine_pool", "road_main_seg_00", "road_yard_hall_seg_00"], "future_model_path": ""},
]

const ROADS: Array[Dictionary] = [
	{
		"id": "road_main", "name": "主土路（出生点→老槐树→告示牌→晒谷场→祠堂）", "width": 2.2, "color": Color(0.33, 0.28, 0.21),
		"points": [
			Vector2(-24.0, 16.5), Vector2(-25.6, 14.2), Vector2(-24.4, 12.6), Vector2(-20.5, 13.4),
			Vector2(-16.0, 13.6), Vector2(-12.5, 13.6), Vector2(-8.0, 15.2), Vector2(-6.0, 16.8),
			Vector2(-3.0, 15.2), Vector2(0.5, 12.4), Vector2(3.4, 10.2), Vector2(7.8, 8.4),
			Vector2(9.6, 5.4), Vector2(10.0, 2.8),
		],
	},
	{
		"id": "road_yard_hall", "name": "晒谷场→祠堂门土路", "width": 2.2, "color": Color(0.33, 0.28, 0.21),
		"points": [
			Vector2(10.0, 2.8), Vector2(10.0, -1.6), Vector2(11.4, -4.6), Vector2(13.2, -7.4),
			Vector2(14.0, -9.2), Vector2(14.0, -10.2),
		],
	},
	{
		"id": "road_branch_pool", "name": "支路·酒糟池", "width": 2.0, "color": Color(0.31, 0.27, 0.21),
		"points": [
			Vector2(-24.4, 12.6), Vector2(-24.0, 9.0), Vector2(-22.8, 4.0), Vector2(-21.2, -0.5),
			Vector2(-19.8, -4.4),
		],
	},
	{
		"id": "road_branch_well", "name": "支路·枯井", "width": 2.0, "color": Color(0.31, 0.27, 0.21),
		"points": [
			Vector2(7.8, 8.4), Vector2(12.5, 8.8), Vector2(17.5, 9.0), Vector2(21.5, 9.0),
			Vector2(23.6, 9.0),
		],
	},
	{
		"id": "road_branch_back_path", "name": "支路·后山小径", "width": 1.8, "color": Color(0.30, 0.27, 0.22),
		"points": [
			Vector2(-24.4, 12.6), Vector2(-24.4, 7.0), Vector2(-25.0, -0.5), Vector2(-25.2, -8.0),
			Vector2(-25.4, -13.4),
		],
	},
]

const BOUNDARY_DISGUISE: Array[Dictionary] = [
	{
		"side": "west", "style": "bamboo_fence", "name": "西竹篱", "axis": "z", "fixed": -GameConfig.GROUND_SIZE_X * 0.5,
		"length": GameConfig.GROUND_SIZE_Z, "segments": 12, "collision_height": 3.0, "collision_thickness": 0.36,
		"collision_layer": GameConfig.LAYER_WORLD, "color": Color(0.30, 0.36, 0.22), "alpha": 1.0,
		"heights": [1.5, 1.8, 1.6, 2.0, 1.7, 1.9, 1.55, 2.1, 1.75, 1.65, 1.95, 1.7],
	},
	{
		"side": "north", "style": "field_ridge", "name": "北田埂", "axis": "x", "fixed": -GameConfig.GROUND_SIZE_Z * 0.5,
		"length": GameConfig.GROUND_SIZE_X, "segments": 14, "collision_height": 3.0, "collision_thickness": 0.8,
		"collision_layer": GameConfig.LAYER_WORLD, "color": Color(0.28, 0.30, 0.20), "alpha": 1.0,
		"heights": [1.0, 1.2, 1.1, 1.3, 0.95, 1.25, 1.15, 1.05, 1.3, 1.2, 1.0, 1.25, 1.1, 1.15],
	},
	{
		"side": "east", "style": "broken_wall", "name": "东断墙", "axis": "z", "fixed": GameConfig.GROUND_SIZE_X * 0.5,
		"length": GameConfig.GROUND_SIZE_Z, "segments": 13, "collision_height": 3.0, "collision_thickness": 0.5,
		"collision_layer": GameConfig.LAYER_WORLD, "color": Color(0.36, 0.35, 0.33), "alpha": 1.0,
		"heights": [1.8, 2.2, 1.5, 2.5, 1.9, 2.1, 1.65, 2.4, 1.7, 2.0, 1.55, 2.3, 1.85],
	},
	{
		"side": "south", "style": "fog_wall", "name": "南雾墙", "axis": "x", "fixed": GameConfig.GROUND_SIZE_Z * 0.5,
		"length": GameConfig.GROUND_SIZE_X, "segments": 12, "collision_height": 3.0, "collision_thickness": 0.4,
		"collision_layer": GameConfig.LAYER_WORLD, "color": Color(0.62, 0.70, 0.76), "alpha": 0.22,
		"heights": [2.4, 2.8, 2.5, 3.0, 2.6, 2.7, 2.45, 2.9, 2.55, 2.75, 2.6, 2.85],
	},
]

const HEIGHT_MERGE_POINTS: Array[Dictionary] = [
	{"id": "height_pool_rim", "label": "酒糟池石沿", "top_y": POOL_RIM_HEIGHT, "source": "pool_rim", "pos": GameConfig.POOL_POS, "standable": true, "replaces": "height_layer_1"},
	{"id": "height_well_rim", "label": "枯井井台", "top_y": 0.56, "source": "well", "pos": Chapter1Config.WELL_POS, "standable": true, "replaces": "height_layer_1"},
	{"id": "height_yard_haystack_low", "label": "晒谷场草垛一层", "top_y": 0.56, "source": "haystack_yard_low", "pos": Vector3(6.6, 0.0, -0.8), "standable": true, "replaces": "height_layer_1"},
	{"id": "height_yard_haystack_high", "label": "晒谷场草垛二层", "top_y": 1.12, "source": "haystack_yard_high", "pos": Vector3(5.2, 0.0, -2.2), "standable": true, "replaces": "height_layer_2"},
	{"id": "height_hall_eave_w", "label": "祠堂西侧屋檐", "top_y": 2.0, "source": "hall_shell_eave_w", "pos": Vector3(5.4, 0.0, -10.2), "standable": true, "replaces": "boss_eave_style"},
	{"id": "height_hall_eave_e", "label": "祠堂东侧屋檐", "top_y": 2.0, "source": "hall_shell_eave_e", "pos": Vector3(22.6, 0.0, -10.2), "standable": true, "replaces": "boss_eave_style"},
	{"id": "height_stump_pool_large", "label": "树桩·酒糟池大", "top_y": 0.68, "source": "stump_pool_large", "pos": Vector3(-17.8, 0.0, -2.6), "standable": true, "replaces": "verify_stump"},
	{"id": "height_stump_pool_small", "label": "树桩·酒糟池小", "top_y": 0.55, "source": "stump_pool_small", "pos": Vector3(-24.4, 0.0, -1.0), "standable": true, "replaces": "verify_stump"},
	{"id": "height_stump_old_tree", "label": "树桩·老槐树下", "top_y": 0.62, "source": "stump_old_tree", "pos": Vector3(-24.8, 0.0, 10.8), "standable": true, "replaces": "verify_stump"},
	{"id": "height_stump_yard", "label": "树桩·晒谷场边", "top_y": 0.70, "source": "stump_yard", "pos": Vector3(13.8, 0.0, 0.5), "standable": true, "replaces": "verify_stump"},
	{"id": "height_stump_back_path", "label": "树桩·后山小径口", "top_y": 0.66, "source": "stump_back_path", "pos": Vector3(-22.8, 0.0, -15.3), "standable": true, "replaces": "verify_stump"},
]

const LANDMARKS: Array[Dictionary] = [
	{"id": "old_tree", "name": "村口老槐树", "pos": Chapter1Config.OLD_TREE_POS, "height": 5.0, "visible_color": Color(0.32, 0.24, 0.16), "min_visible_any_pos": 2},
	{"id": "hall_shell_roof", "name": "祠堂屋顶轮廓", "pos": Vector3(14.0, 3.6, -15.0), "size": Vector3(28.8, 0.35, 8.8), "height": 3.6, "visible_color": Color(0.20, 0.15, 0.14), "min_visible_any_pos": 2},
	{"id": "temple_light", "name": "土地庙红光", "pos": GameConfig.LAND_TEMPLE_POS, "height": 1.49, "visible_color": Color(1.0, 0.28, 0.22), "emission_energy": 1.05, "min_visible_any_pos": 2},
	{"id": "pool_glow", "name": "酒糟池琥珀光", "pos": GameConfig.POOL_POS, "height": 0.56, "visible_color": Color(0.95, 0.70, 0.28), "emission_energy": 0.75, "min_visible_any_pos": 2},
]


static func all_props() -> Array:
	return PROPS.duplicate(true)


static func prop_ids() -> Array[String]:
	var out: Array[String] = []
	for p in PROPS:
		out.append(str(p["id"]))
	return out


static func get_prop(id: String) -> Dictionary:
	for p in PROPS:
		if str(p["id"]) == id:
			return p.duplicate(true)
	return {}


static func stumps() -> Array:
	var out: Array = []
	for p in PROPS:
		if str(p.get("verify_kind", "")) == "stump":
			out.append(p.duplicate(true))
	return out


static func lanterns() -> Array:
	var out: Array = []
	for p in PROPS:
		if str(p.get("verify_kind", "")) == "lantern":
			out.append(p.duplicate(true))
	return out


static func props_by_export_id() -> Dictionary:
	var out: Dictionary = {}
	for p in PROPS:
		var eid: String = str(p.get("export_id", ""))
		if eid != "":
			out[eid] = p.duplicate(true)
	return out


static func pool_rim_segments() -> Array:
	var out: Array = []
	for i in range(POOL_RIM_SEGMENTS):
		var ang: float = TAU * float(i) / float(POOL_RIM_SEGMENTS)
		out.append({
			"index": i,
			"pos": GameConfig.POOL_POS + Vector3(sin(ang) * POOL_RIM_SEGMENT_RADIUS, POOL_RIM_HEIGHT * 0.5, cos(ang) * POOL_RIM_SEGMENT_RADIUS),
			"size": POOL_RIM_SEGMENT_SIZE,
			"rot_y_deg": rad_to_deg(ang),
			"top_y": POOL_RIM_HEIGHT,
			"color": Color(0.34, 0.31, 0.27),
		})
	return out


static func hall_shell_all() -> Array:
	return HALL_SHELL.duplicate(true)


static func hall_beams_all() -> Array:
	return HALL_BEAMS.duplicate(true)


static func hall_bounds() -> Dictionary:
	return {
		"center": GameConfig.HALL_CENTER,
		"size": GameConfig.HALL_SIZE,
		"top_y": GameConfig.HALL_TOP_Y,
		"wall_thickness": HALL_WALL_THICKNESS,
		"inner_center": HALL_INNER_CENTER,
		"inner_size": HALL_INNER_SIZE,
		"inner_min": Vector3(0.6, 0.0, -18.4),
		"inner_max": Vector3(27.4, 3.6, -11.6),
		"door_center": HALL_DOOR_CENTER,
		"door_width": HALL_DOOR_WIDTH,
		"door_gap_min_x": HALL_DOOR_GAP_MIN_X,
		"door_gap_max_x": HALL_DOOR_GAP_MAX_X,
		"door_height": 3.0,
		"door_passage_z": Vector2(-11.6, -11.0),
		"roof_thickness": HALL_ROOF_THICKNESS,
		"hall_roof_top_y": GameConfig.HALL_TOP_Y,
		"eaves": [
			{"id": "hall_shell_eave_w", "pos": Vector3(5.4, 1.85, -10.2), "size": Vector3(10.0, 0.30, 1.6), "top_y": 2.0},
			{"id": "hall_shell_eave_e", "pos": Vector3(22.6, 1.85, -10.2), "size": Vector3(10.0, 0.30, 1.6), "top_y": 2.0},
		],
		"beams": HALL_BEAMS.duplicate(true),
		"boss_moon_fall_compatible": true,
		"boss_roof_pos": GameConfig.BOSS_ROOF_POS,
		"boss_moon_fall_pos": GameConfig.MOON_FALL_POS,
		"cam_block_layers": ["hall_shell_north", "hall_shell_south_w", "hall_shell_south_e", "hall_shell_west", "hall_shell_east", "hall_shell_roof", "hall_shell_eave_w", "hall_shell_eave_e"],
	}


static func pool_bounds() -> Dictionary:
	return POOL_SPEC.duplicate(true)


static func boundary_summary() -> Array:
	var out: Array = []
	for b in BOUNDARY_DISGUISE:
		var d: Dictionary = b.duplicate(true)
		var half_h: float = float(d["collision_height"]) * 0.5
		var fixed: float = float(d["fixed"])
		if str(d["axis"]) == "z":
			d["collision_center"] = Vector3(fixed, half_h, 0.0)
			d["collision_size"] = Vector3(float(d["collision_thickness"]), float(d["collision_height"]), float(d["length"]) + float(d["collision_thickness"]))
		else:
			d["collision_center"] = Vector3(0.0, half_h, fixed)
			d["collision_size"] = Vector3(float(d["length"]) + float(d["collision_thickness"]), float(d["collision_height"]), float(d["collision_thickness"]))
		out.append(d)
	return out


static func road_summary() -> Array:
	var out: Array = []
	for r in ROADS:
		var d: Dictionary = r.duplicate(true)
		var pts: Array = []
		for p in r["points"]:
			var v: Vector2 = p
			pts.append([_r(v.x), _r(v.y)])
		d["points_xz"] = pts
		d.erase("points")
		out.append(d)
	return out


static func lighting_summary() -> Dictionary:
	return {
		"fog": {
			"enabled": true,
			"mode": "depth",
			"depth_begin": GameConfig.FOG_DEPTH_BEGIN,
			"depth_end": GameConfig.FOG_DEPTH_END,
			"night_color": _color(GameConfig.NIGHT_FOG_COLOR),
			"day_color": _color(GameConfig.DAY_FOG_COLOR),
			"night_aligned_to_background": true,
			"camera_far": GameConfig.CAM_FAR,
		},
		"glow": {
			"enabled": true,
			"intensity": GameConfig.GLOW_INTENSITY,
			"strength": GameConfig.GLOW_STRENGTH,
			"bloom": GameConfig.GLOW_BLOOM,
			"hdr_threshold": GameConfig.GLOW_HDR_THRESHOLD,
			"only_high_emission": true,
			"emitters": ["lantern_fake_emission", "lantern_real_emission", "pool_surface_emission", "temple_light_cube", "bell_night_emission", "fake_night_emission"],
		},
		"night": {
			"background": _color(GameConfig.NIGHT_BG_COLOR),
			"fog_color": _color(GameConfig.NIGHT_FOG_COLOR),
			"ambient_color": _color(GameConfig.NIGHT_AMBIENT_COLOR),
			"ambient_energy": GameConfig.NIGHT_AMBIENT_ENERGY,
			"moon_color": _color(GameConfig.NIGHT_MOON_COLOR),
			"moon_energy": GameConfig.NIGHT_MOON_ENERGY,
			"moon_pitch_deg": GameConfig.NIGHT_MOON_PITCH_DEG,
			"moon_yaw_deg": -35.0,
			"moon_shadow_enabled": true,
			"shadow_max_distance": GameConfig.LIGHT_SHADOW_DISTANCE,
			"fill_color": _color(GameConfig.NIGHT_FILL_COLOR),
			"fill_energy": GameConfig.NIGHT_FILL_ENERGY,
		},
		"day": {
			"background": _color(GameConfig.DAY_BG_COLOR),
			"fog_color": _color(GameConfig.DAY_FOG_COLOR),
			"ambient_color": _color(GameConfig.DAY_AMBIENT_COLOR),
			"ambient_energy": GameConfig.DAY_AMBIENT_ENERGY,
			"sun_color": _color(GameConfig.DAY_SUN_COLOR),
			"sun_energy": GameConfig.DAY_SUN_ENERGY,
			"sun_pitch_deg": GameConfig.DAY_SUN_PITCH_DEG,
			"sun_yaw_deg": -35.0,
			"sun_shadow_enabled": true,
			"shadow_max_distance": GameConfig.LIGHT_SHADOW_DISTANCE,
			"fill_color": _color(GameConfig.DAY_FILL_COLOR),
			"fill_energy": GameConfig.DAY_FILL_ENERGY,
		},
		"real_omni_lights": REAL_LIGHTS.duplicate(true),
		"isolated_real_omni_lights": ISOLATED_REAL_LIGHTS.duplicate(true),
		"main_real_omni_count": REAL_LIGHTS.size(),
		"main_real_omni_budget": GameConfig.MAIN_REAL_OMNI_LIGHT_BUDGET,
		"max_real_omni_lights": GameConfig.MAX_REAL_OMNI_LIGHTS,
		"total_scene_omni_count": REAL_LIGHTS.size() + ISOLATED_REAL_LIGHTS.size(),
		"fake_lanterns": ["verify_lantern_temple", "verify_lantern_pool"],
		"pool_pulse_preserved": true,
		"cellar_light_isolated": true,
		"boss_arena_light_isolated": true,
	}


static func foundation_config() -> Dictionary:
	return {
		"map_size": {"x": GameConfig.GROUND_SIZE_X, "z": GameConfig.GROUND_SIZE_Z, "boundary_x": GameConfig.BOUNDARY_X, "boundary_z": GameConfig.BOUNDARY_Z},
		"previous_map_size": {"x": 80.0, "z": 56.0, "boundary_x": 38.4, "boundary_z": 26.4},
		"scale_note": "主场地 80×56 → 64×44；边界 38.4×26.4 → 30.4×20.4；关键点按比例回收重排，井边独立序章场景 WAKE_* 坐标保持不动",
		"regions": Chapter1Config.REGIONS.duplicate(true),
		"prop_fields": PROP_FIELDS.duplicate(),
		"props": PROPS.duplicate(true),
		"stumps": stumps(),
		"lanterns": lanterns(),
		"five_verify_slots": FIVE_VERIFY_SLOTS.duplicate(true),
		"roads": road_summary(),
		"boundary_disguise": boundary_summary(),
		"landmarks": LANDMARKS.duplicate(true),
		"hall_shell": hall_bounds(),
		"pool": pool_bounds(),
		"height_merge_points": HEIGHT_MERGE_POINTS.duplicate(true),
		"height_test_platform_retired": GameConfig.HEIGHT_LAYER_TEST_RETIRED,
		"height_layers": [GameConfig.HEIGHT_LAYER_0_Y, GameConfig.HEIGHT_LAYER_1_Y, GameConfig.HEIGHT_LAYER_2_Y],
		"collision_layers": {
			"layer_world": GameConfig.LAYER_WORLD,
			"layer_player": GameConfig.LAYER_PLAYER,
			"layer_cam_block": GameConfig.LAYER_CAM_BLOCK,
			"cam_collision_mask": GameConfig.CAM_COLLISION_MASK,
			"cam_block_layer": GameConfig.CAM_BLOCK_LAYER,
			"prop_default_layer": GameConfig.LAYER_WORLD,
			"cam_block_prop_ids": ["old_tree", "hall_shell_north", "hall_shell_south_w", "hall_shell_south_e", "hall_shell_west", "hall_shell_east", "hall_shell_roof", "hall_shell_eave_w", "hall_shell_eave_e", "hall_shell_beams_note"],
			"small_props_do_not_block_camera": true,
		},
		"lighting": lighting_summary(),
		"pool_surface_material_slot": POOL_SURFACE_MATERIAL_SLOT,
		"future_model_path_policy": "table field future_model_path empty placeholder; art replace by id without logic change",
		"whitebox_only": true,
		"external_assets": false,
	}


static func _r(value: float) -> float:
	return snappedf(value, 0.001)


static func _color(value: Color) -> Array:
	return [_r(value.r), _r(value.g), _r(value.b), _r(value.a)]