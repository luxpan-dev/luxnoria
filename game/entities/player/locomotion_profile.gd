class_name LocomotionProfile
extends RefCounted

## 玄墟 VRM 行走步态配置（P0）。
## 只提供"倍率 + 少量绝对量"，由 HumanoidAnimator 乘到现有步态公式上，
## 避免改动既有攻击/滑翔/游泳/Boss pose 分支。
##
## 用法：
##   var p := LocomotionProfile.for_hint(npc["vrm_file"])
##   anim.set_profile(p)

const PRESETS := {
	"masc": {  # 侠客 / 猎手 / 剑修 / 武师：步幅大、摆臂有力、重心稳
		"key": "masc",
		"rate_mul": 0.95, "stride_mul": 1.12, "arm_mul": 1.10,
		"knee_mul": 1.08, "bob_mul": 1.00, "head_bob_mul": 1.00,
		"hip_sway": 0.020, "shoulder_roll": 0.045,
		"foot_lift": 0.100, "step_len": 0.34, "idle_leg_spread": 0.090,
		"cloth_sway": 0.08,
	},
	"fem": {  # 学姐 / 学妹 / 舞者 / 侍者：步频快、步幅小、髋摆明显、裙摆大
		"key": "fem",
		"rate_mul": 1.12, "stride_mul": 0.88, "arm_mul": 0.72,
		"knee_mul": 0.80, "bob_mul": 0.65, "head_bob_mul": 0.55,
		"hip_sway": 0.055, "shoulder_roll": 0.020,
		"foot_lift": 0.075, "step_len": 0.26, "idle_leg_spread": 0.035,
		"cloth_sway": 0.16,
	},
	"elder": {  # 院长 / 前辈 / 导师：慢步、小步、克制
		"key": "elder",
		"rate_mul": 0.78, "stride_mul": 0.80, "arm_mul": 0.65,
		"knee_mul": 0.62, "bob_mul": 0.50, "head_bob_mul": 0.70,
		"hip_sway": 0.025, "shoulder_roll": 0.030,
		"foot_lift": 0.060, "step_len": 0.22, "idle_leg_spread": 0.090,
		"cloth_sway": 0.05,
	},
	"child": {  # 灵童 / 学徒：轻快、碎步、幅度大
		"key": "child",
		"rate_mul": 1.30, "stride_mul": 0.95, "arm_mul": 1.15,
		"knee_mul": 0.92, "bob_mul": 1.30, "head_bob_mul": 1.20,
		"hip_sway": 0.060, "shoulder_roll": 0.020,
		"foot_lift": 0.090, "step_len": 0.24, "idle_leg_spread": 0.040,
		"cloth_sway": 0.18,
	},
	"beast_quad": {  # 四足野兽程序化步态（供 QuadrupedAnimator 使用）
		"key": "beast_quad",
		"rate_mul": 1.00, "stride_mul": 1.00, "arm_mul": 1.00,
		"knee_mul": 1.00, "bob_mul": 1.00, "head_bob_mul": 1.00,
		"hip_sway": 0.0, "shoulder_roll": 0.0,
		"foot_lift": 0.12, "step_len": 0.40, "idle_leg_spread": 0.0,
		"cloth_sway": 0.10,
	},
	"beast_bird": {  # 鸟类涉水步 + 翅膀
		"key": "beast_bird",
		"rate_mul": 1.20, "stride_mul": 0.70, "arm_mul": 1.00,
		"knee_mul": 1.00, "bob_mul": 0.60, "head_bob_mul": 1.00,
		"hip_sway": 0.040, "shoulder_roll": 0.0,
		"foot_lift": 0.10, "step_len": 0.20, "idle_leg_spread": 0.0,
		"cloth_sway": 0.14,
	},
}

# 推断不准时显式覆盖（key 用角色名或包含它的子串）
const OVERRIDES := {
	"白泽": "elder", "云汐": "elder", "温蒂": "fem", "清墨": "masc",
	"苍衡": "masc", "星澜": "masc", "霜刃": "masc", "墨枢": "masc",
	"凯莉": "fem", "绯樱": "fem", "沐羽": "fem", "星璃": "fem",
	"洛恒": "masc", "望月": "fem", "铃音": "fem", "紫岚": "fem",
	"芷兰": "fem", "渚咲": "fem", "青芽": "fem", "琉璃": "fem",
	"昭阳": "fem", "清越": "masc", "绒耳": "fem", "小羽": "child",
	"流光": "masc", "孤影": "masc", "疾风": "masc", "拓跋": "masc",
	"苍狼": "masc", "瓦雷": "masc", "曲奇": "child",
}

const FEM_IDENTITY := ["学姐", "学妹", "舞者", "歌姬", "花侍", "雪侍", "青侍", "墨侍", "商娘", "裁缝", "保育", "助教", "学员"]
const MASC_IDENTITY := ["武师", "侠客", "剑修", "剑士", "猎王", "猎手", "队长", "散修", "信使", "行商", "司匠", "教官", "导师", "首席", "游医", "乐师"]
const ELDER_IDENTITY := ["院长", "前辈", "导师", "司匠"]
const CHILD_IDENTITY := ["灵童", "学徒", "小羽", "曲奇"]
const FEM_NAMES := ["璃", "樱", "兰", "莎", "萝", "雅", "露", "漪", "桃", "雪", "蒂", "铃", "音", "咲", "芽", "羽", "薇", "娜"]
const MASC_NAMES := ["墨", "衡", "刃", "枢", "恒", "黑", "岚", "光", "影", "跋", "狼", "鸦", "渊", "策", "泽", "白"]

## 从文件名 / 标签 / 节点名推断 profile key。
static func infer_key(hint: String) -> String:
	if hint.is_empty():
		return "fem"
	var s := hint.replace("\\", "/").get_file()
	# 显式覆盖优先（按长度倒序，避免短 key 误命中）
	var override_keys := OVERRIDES.keys()
	override_keys.sort_custom(func(a, b): return String(a).length() > String(b).length())
	for k in override_keys:
		if s.contains(String(k)):
			return String(OVERRIDES[k])

	var fem_score := 0
	var masc_score := 0
	for kw in FEM_IDENTITY:
		if s.contains(kw):
			fem_score += 3
	for kw in MASC_IDENTITY:
		if s.contains(kw):
			masc_score += 3
	for kw in ELDER_IDENTITY:
		if s.contains(kw):
			masc_score += 2  # 年长身份先算男性倾向，随后单独判定
	for kw in CHILD_IDENTITY:
		if s.contains(kw):
			fem_score += 2
	for ch in FEM_NAMES:
		if s.contains(ch):
			fem_score += 1
	for ch in MASC_NAMES:
		if s.contains(ch):
			masc_score += 1

	# 长者 / 幼童身份优先于性别打分
	for kw in ["院长", "前辈"]:
		if s.contains(kw):
			return "elder"
	for kw in CHILD_IDENTITY:
		if s.contains(kw):
			return "child"

	if fem_score > masc_score:
		return "fem"
	if masc_score > fem_score:
		return "masc"
	# 默认女性角色略多，平局取 fem
	return "fem"

## 返回 profile 字典（拷贝，调用方可安全改）。
static func get_profile(key: String) -> Dictionary:
	var p: Dictionary = PRESETS.get(key, PRESETS["fem"])
	return p.duplicate(true)

## 一步到位：给提示字符串返回可用 profile。
static func for_hint(hint: String) -> Dictionary:
	return get_profile(infer_key(hint))

## 批量统计用：返回全部 VRM/野兽的推断分布，便于 QA 报告。
static func summarize(hints: Array[String]) -> Dictionary:
	var out := {}
	for h in hints:
		var k := infer_key(h)
		out[k] = int(out.get(k, 0)) + 1
	return out
