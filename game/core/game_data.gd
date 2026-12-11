class_name GameData
extends RefCounted

static var _loaded: bool = false
static var _legacy_migrated: bool = false
static var realms: Array = []
static var quests: Array = []
static var companions: Array = []
static var techniques: Array = []

## 一次性迁移：把旧项目名下的存档搬到当前 user:// 目录。
## config/name 决定 user:// 落点（app_userdata/<config/name>/），项目改名后旧目录不再被读取。
## 幂等且非破坏：目标已存在则跳过，绝不覆盖；旧目录原样保留（复制而非移动）。
## 注意：下面两个旧名字是刻意保留的，改名后它们是唯一能找回旧存档的线索。
static func migrate_legacy_user_data() -> void:
	if _legacy_migrated:
		return
	_legacy_migrated = true
	var cur_abs := ProjectSettings.globalize_path("user://").simplify_path()
	var parent := cur_abs.get_base_dir()
	var cur_name := cur_abs.get_file()
	var legacy_dirs: Array[String] = ["XuanXu", "玄墟 · XuanXu"]
	var legacy_files := {
		"xuanxu_save.json": "luxnoria_save.json",
		"xuanxu_hot_state.json": "luxnoria_hot_state.json",
	}
	var any_legacy := false
	for d in legacy_dirs:
		if d != cur_name and DirAccess.dir_exists_absolute(parent.path_join(d)):
			any_legacy = true
			break
	if not any_legacy:
		return
	DirAccess.make_dir_recursive_absolute(cur_abs)
	for d in legacy_dirs:
		if d == cur_name:
			continue
		var src_dir := parent.path_join(d)
		if not DirAccess.dir_exists_absolute(src_dir):
			continue
		for old_f in legacy_files:
			var src := src_dir.path_join(str(old_f))
			var dst := cur_abs.path_join(str(legacy_files[old_f]))
			if not FileAccess.file_exists(src) or FileAccess.file_exists(dst):
				continue
			if DirAccess.copy_absolute(src, dst) == OK:
				print("[Luxnoria] 已迁移旧存档: %s -> %s" % [src, dst])

static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var lore_dict := _read_json("res://data/lore.json")
	if lore_dict.has("REALMS") and lore_dict["REALMS"] is Array:
		realms = lore_dict["REALMS"]
	if lore_dict.has("COMPANIONS") and lore_dict["COMPANIONS"] is Array:
		companions = lore_dict["COMPANIONS"]
	if lore_dict.has("TECHNIQUES") and lore_dict["TECHNIQUES"] is Array:
		techniques = lore_dict["TECHNIQUES"]

	var quests_dict := _read_json("res://data/quests.json")
	if quests_dict.has("QUESTS") and quests_dict["QUESTS"] is Array:
		quests = quests_dict["QUESTS"]

static func _read_json(res_path: String) -> Dictionary:
	if not FileAccess.file_exists(res_path):
		return {}
	var txt := FileAccess.get_file_as_string(res_path)
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		return parsed
	return {}

static func get_realm(index: int) -> Dictionary:
	ensure_loaded()
	if realms.is_empty():
		return {"major": "听风境", "minor": "初闻风语", "reqExp": 115, "hpBonus": 1500, "mpBonus": 240, "atkBonus": 310, "forceDesc": "微风叶瓣萦绕周身", "desc": "风栖营地初启共鸣。"}
	var idx := clampi(index, 0, realms.size() - 1)
	return realms[idx]

static func get_next_realm(index: int) -> Dictionary:
	ensure_loaded()
	if index + 1 < realms.size():
		return realms[index + 1]
	return {}

static func get_quest_by_id(qid: String) -> Dictionary:
	ensure_loaded()
	for q in quests:
		if q is Dictionary and str(q.get("id", "")) == qid:
			return q
	return {}

static func get_quest_by_index(idx: int) -> Dictionary:
	ensure_loaded()
	if quests.is_empty():
		return {}
	return quests[posmod(idx, quests.size())]
