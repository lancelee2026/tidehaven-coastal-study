extends Node
class_name InventorySystem

# TE-G06 Public Data-Driven Inventory, Exact-Equivalence Trade & Ownership System.
# - 100% driven by res://assets/data/items_catalog.json.
# - G06-01 Strict Exact-Equivalence Rule:
#     * Solves exact bounded subset-sum over owned resource denominations (value 1 & value 2).
#     * NEVER silently over-deducts (e.g. 3x value-2 conchs for price 5 is strictly REJECTED with zero deduction!).
#     * Snapshot-backed atomic commit with real rollback on any failure (no assert-based error handling).
# - Supports rollback for failed world placement and failed item reclaim.

const CATALOG_PATH := "res://assets/data/items_catalog.json"

var catalog: Dictionary = {}
var items_def: Dictionary = {}
var grocery_offers: Array = []
var forage_respawn_sec: float = 180.0

var stacks: Dictionary = {}
var stored_instance_meta: Dictionary = {}
var collected_forage: Dictionary = {}
var renewable: Dictionary = {}
var simulated_seconds := 0.0
var stats: Dictionary = {
	"foragedCount": 0,
	"tradesCompleted": 0,
	"tradesRejected": 0,
	"placementsCompleted": 0,
	"placementsRejected": 0,
	"reclaimsCompleted": 0,
}

func setup(home_life_enabled: bool = false, dive_journal_enabled: bool = false) -> void:
	var txt = FileAccess.get_file_as_string(CATALOG_PATH)
	catalog = JSON.parse_string(txt)
	assert(catalog is Dictionary and catalog.has("items"), "Invalid items_catalog.json")
	items_def = catalog["items"]
	grocery_offers = catalog.get("groceryOffers", [])
	if home_life_enabled:
		stats["homeDrinksUsed"] = 0
	items_def = items_def.duplicate()
	for iid in items_def.keys():
		var feature: String = items_def[iid].get("feature", "")
		if (feature == "g31" and not home_life_enabled) or (feature == "g34c" and not dive_journal_enabled):
			items_def.erase(iid)
	grocery_offers = grocery_offers.filter(func(offer): return items_def.has(offer.reward_item_id))
	forage_respawn_sec = float(catalog.get("forageRespawnSec", 180.0))

func reset_new_game() -> void:
	stacks.clear()
	stored_instance_meta.clear()
	collected_forage.clear()
	renewable.clear()
	simulated_seconds = 0.0
	for k in stats.keys():
		stats[k] = 0

func snapshot_state() -> Dictionary:
	return {
		"stacks": stacks.duplicate(true),
		"stored_instance_meta": stored_instance_meta.duplicate(true),
		"collected_forage": collected_forage.duplicate(true),
		"renewable": renewable.duplicate(true), "simulated_seconds":simulated_seconds,
		"stats": stats.duplicate(true),
	}

func restore_snapshot(snap: Dictionary) -> void:
	stacks = snap.get("stacks", {}).duplicate(true)
	stored_instance_meta = snap.get("stored_instance_meta", {}).duplicate(true)
	collected_forage = snap.get("collected_forage", {}).duplicate(true)
	renewable = snap.get("renewable", {}).duplicate(true)
	simulated_seconds = snap.get("simulated_seconds", 0.0)
	stats = snap.get("stats", {}).duplicate(true)

func get_def(item_id: String) -> Dictionary:
	return items_def.get(item_id, {})

func get_count(item_id: String) -> int:
	return int(stacks.get(item_id, 0))

func get_item_id_for_asset(asset_id: String) -> String:
	for iid in items_def.keys():
		if str(items_def[iid].get("assetId", "")) == asset_id:
			return str(iid)
	return ""

func get_placeable_inventory_items(include_consumables: bool = false) -> Array:
	var out: Array = []
	for iid in stacks.keys():
		var cnt = int(stacks[iid])
		if cnt > 0:
			var d = get_def(str(iid))
			if bool(d.get("placeable", false)) or (include_consumables and d.get("use") == "drink"):
				out.append({"item_id": str(iid), "count": cnt, "def": d})
	out.sort_custom(func(a, b): return str(a["item_id"]) < str(b["item_id"]))
	return out

func get_resource_items() -> Array:
	var out: Array = []
	for key in items_def:
		var iid := str(key)
		var d := get_def(iid)
		if str(d.get("type", "")) == "resource":
			out.append({"item_id": iid, "count": get_count(iid), "def": d})
	return out

func get_total_shell_value() -> int:
	var total = 0
	for iid in items_def.keys():
		var d = items_def[iid]
		if str(d.get("type", "")) == "resource":
			total += get_count(str(iid)) * int(d.get("shellValue", 1))
	return total

func add_item(item_id: String, qty: int = 1, meta: Dictionary = {}) -> Dictionary:
	if qty <= 0 or not items_def.has(item_id):
		return {"ok": false, "reason": "INVALID_ITEM_OR_QTY"}
	var max_s = int(items_def[item_id].get("stackMax", 99))
	var cur = get_count(item_id)
	if cur + qty > max_s:
		return {"ok": false, "reason": "STACK_FULL"}
	stacks[item_id] = cur + qty
	if not meta.is_empty():
		if not stored_instance_meta.has(item_id):
			stored_instance_meta[item_id] = []
		stored_instance_meta[item_id].append(meta.duplicate(true))
	return {"ok": true, "item_id": item_id, "count": stacks[item_id]}

func remove_item(item_id: String, qty: int = 1) -> Dictionary:
	if qty <= 0 or not items_def.has(item_id):
		return {"ok": false, "reason": "INVALID_ITEM_OR_QTY"}
	var cur = get_count(item_id)
	if cur < qty:
		return {"ok": false, "reason": "INSUFFICIENT_QTY"}
	var nxt = cur - qty
	if nxt <= 0:
		stacks.erase(item_id)
	else:
		stacks[item_id] = nxt
	var popped_meta: Dictionary = {}
	if stored_instance_meta.has(item_id) and not stored_instance_meta[item_id].is_empty():
		popped_meta = stored_instance_meta[item_id].pop_back()
	return {"ok": true, "item_id": item_id, "remaining": nxt, "meta": popped_meta}

func record_forage_pickup(node_id: String, item_id: String, now_sec: float, one_time: bool = false) -> Dictionary:
	if collected_forage.has(node_id):
		var dt = now_sec - float(collected_forage[node_id])
		if one_time or dt < forage_respawn_sec:
			return {"ok": false, "reason": "ALREADY_COLLECTED"}
	var add_res = add_item(item_id, 1)
	if not bool(add_res.get("ok", false)):
		return add_res
	collected_forage[node_id] = now_sec
	stats["foragedCount"] = int(stats["foragedCount"]) + 1
	return {
		"ok": true,
		"node_id": node_id,
		"item_id": item_id,
		"name": str(get_def(item_id).get("name", item_id)),
		"newCount": int(add_res["count"]),
		"totalShellValue": get_total_shell_value(),
	}

func is_forage_available(node_id: String, now_sec: float, one_time: bool = false) -> bool:
	if not collected_forage.has(node_id):
		return true
	return not one_time and (now_sec - float(collected_forage[node_id])) >= forage_respawn_sec

func update_renewable(node_id: String, recovery_seconds: float, away: bool) -> bool:
	if not renewable.has(node_id):
		if not collected_forage.has(node_id):
			return true
		# A G07–G09 capture remains collected until a real simulation cycle has passed.
		if renewable.size() >= 256:
			return false
		renewable[node_id] = {"generation":1,"nextAt":simulated_seconds + recovery_seconds,"available":false}
	var record: Dictionary = renewable[node_id]
	if away and not record.available and simulated_seconds >= float(record.nextAt):
		record.available = true
	return record.available

func renewable_available(node_id: String) -> bool:
	return renewable[node_id].available if renewable.has(node_id) else not collected_forage.has(node_id)

func collect_renewable(node_id: String, item_id: String, recovery_seconds: float) -> Dictionary:
	if not renewable_available(node_id):
		return {"ok":false,"reason":"ALREADY_COLLECTED"}
	if (not renewable.has(node_id) and renewable.size() >= 256) or int(renewable.get(node_id, {}).get("generation", 0)) >= 1000000000:
		return {"ok": false, "reason": "RESOURCE_HISTORY_FULL"}
	var grant := add_item(item_id)
	if not grant.ok:
		return grant
	var generation := int(renewable.get(node_id, {}).get("generation", 0)) + 1
	renewable[node_id] = {"generation":generation,"nextAt":simulated_seconds + recovery_seconds,"available":false}
	if not collected_forage.has(node_id):
		collected_forage[node_id] = Time.get_unix_time_from_system()
	stats["foragedCount"] = int(stats["foragedCount"]) + 1
	return {"ok":true,"node_id":node_id,"item_id":item_id,"generation":generation,"name":get_def(item_id).name,"totalShellValue":get_total_shell_value()}

func solve_exact_payment(cost: int) -> Dictionary:
	# Bounded exact subset-sum DP over owned resource denominations (preferring higher-value items first).
	# Guarantees exact sum == cost; NEVER over-charges!
	if cost <= 0:
		return {"ok": false, "reason": "INVALID_COST"}
	var avail = get_total_shell_value()
	if avail < cost:
		return {
			"ok": false,
			"reason": "INSUFFICIENT_RESOURCES",
			"have": avail,
			"need": cost,
			"message": "海滩拾获不足：需要 %d 贝壳值，当前仅有 %d" % [cost, avail],
		}

	# Deterministic order: highest shellValue first (shell_conch=2, then shell_scallop=1, sea_glass_aqua=1)
	var res_ids: Array = []
	for iid in items_def.keys():
		if str(items_def[iid].get("type", "")) == "resource" and get_count(str(iid)) > 0:
			res_ids.append(str(iid))
	res_ids.sort_custom(func(a, b):
		var va = int(items_def[a].get("shellValue", 1))
		var vb = int(items_def[b].get("shellValue", 1))
		if va != vb: return va > vb
		return a < b
	)

	# dp[v] = Dictionary(rid -> count) for exact sum v
	var dp: Dictionary = {0: {}}
	for rid in res_ids:
		var val = int(items_def[rid].get("shellValue", 1))
		var have = get_count(rid)
		if val <= 0 or have <= 0:
			continue
		var next_dp: Dictionary = dp.duplicate(true)
		var existing_sums = dp.keys()
		existing_sums.sort()
		for s in existing_sums:
			var base_plan: Dictionary = dp[s]
			for k in range(1, have + 1):
				var ns = int(s) + k * val
				if ns > cost:
					break
				if not next_dp.has(ns):
					var p = base_plan.duplicate(true)
					p[rid] = int(p.get(rid, 0)) + k
					next_dp[ns] = p
		dp = next_dp
		if dp.has(cost):
			break

	if not dp.has(cost):
		return {
			"ok": false,
			"reason": "EXACT_CHANGE_UNAVAILABLE",
			"have": avail,
			"need": cost,
			"message": "无法精确凑齐 %d 贝壳值（当前仅有高面额海螺，需至少 1 枚价值 1 的扇贝或海玻璃，未扣减任何物品）" % cost,
		}

	# Double-verify exact sum invariant
	var plan: Dictionary = dp[cost]
	var check_sum = 0
	for rid in plan.keys():
		var take = int(plan[rid])
		if take <= 0 or take > get_count(str(rid)):
			return {"ok": false, "reason": "PLAN_VALIDATION_FAILED", "message": "扣减方案校验失败"}
		check_sum += take * int(items_def[str(rid)].get("shellValue", 1))
	if check_sum != cost:
		return {"ok": false, "reason": "EXACT_SUM_MISMATCH", "message": "等价校验失败，未扣减"}
	return {"ok": true, "plan": plan, "exactValue": check_sum}

func try_trade_offer(offer_id: String, simulate_grant_fail: bool = false) -> Dictionary:
	var offer: Dictionary = {}
	for o in grocery_offers:
		if str(o.get("offer_id", "")) == offer_id:
			offer = o; break
	if offer.is_empty():
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "UNKNOWN_OFFER", "message": "未找到该兑换项目"}

	var cost = int(offer.get("cost_shell_value", 1))
	var reward_id = str(offer.get("reward_item_id", ""))
	var reward_qty = int(offer.get("reward_qty", 1))
	if cost <= 0 or reward_qty <= 0 or not items_def.has(reward_id):
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "INVALID_OFFER_DEF", "message": "兑换配置无效"}

	# Verify stack room BEFORE solving/mutating
	var max_s = int(items_def[reward_id].get("stackMax", 10))
	if get_count(reward_id) + reward_qty > max_s:
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "INVENTORY_FULL", "message": "背包「%s」已达上限（%d），未扣减资源" % [str(items_def[reward_id].get("name", reward_id)), max_s]}

	var sol = solve_exact_payment(cost)
	if not bool(sol.get("ok", false)):
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return sol

	var plan: Dictionary = sol["plan"]
	var before_val = get_total_shell_value()
	var snap = snapshot_state()

	# Transactional commit with full rollback on ANY failure (no assert crash!)
	for rid in plan.keys():
		var rres = remove_item(str(rid), int(plan[rid]))
		if not bool(rres.get("ok", false)):
			restore_snapshot(snap)
			stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
			return {"ok": false, "reason": "DEDUCT_ROLLED_BACK", "message": "扣减失败，已回滚，无损失"}

	var after_val = get_total_shell_value()
	if (before_val - after_val) != cost:
		restore_snapshot(snap)
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "VALUE_DELTA_ROLLED_BACK", "message": "价值差校验异常，已回滚"}

	if simulate_grant_fail:
		restore_snapshot(snap)
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "GRANT_ROLLED_BACK", "message": "发奖失败，已原子回滚资源"}

	var gres = add_item(reward_id, reward_qty)
	if not bool(gres.get("ok", false)):
		restore_snapshot(snap)
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "GRANT_FAILED_ROLLED_BACK", "message": "背包空间不足，已回滚资源"}

	stats["tradesCompleted"] = int(stats["tradesCompleted"]) + 1
	return {
		"ok": true,
		"offer_id": offer_id,
		"reward_item_id": reward_id,
		"reward_name": str(items_def[reward_id].get("name", reward_id)),
		"spent": plan,
		"exactCost": cost,
		"valueDelta": before_val - after_val,
		"remainingShellValue": after_val,
		"message": "兑换成功（消耗 %d 贝壳值）！获得「%s」，已放入背包（按 I 摆放）" % [cost, str(items_def[reward_id].get("name", reward_id))],
	}

func _valid_renewable_id(id: String) -> bool:
	if id.is_valid_identifier():
		return true
	var parts := id.split(":")
	if parts.size() != 4 or parts[0] != "g21_crab":
		return false
	for part in parts.slice(1):
		if not part.is_valid_int() or str(int(part)) != part:
			return false
	var slot := int(parts[3])
	return slot >= 0 and slot <= 4

func validate_serialized_dict(data: Variant) -> Dictionary:
	if not (data is Dictionary):
		return {"valid": false, "reason": "INVENTORY_NOT_DICT"}
	var st = data.get("stacks", {})
	if not (st is Dictionary):
		return {"valid": false, "reason": "STACKS_NOT_DICT"}
	for k in st.keys():
		var sk = str(k)
		if not items_def.has(sk):
			return {"valid": false, "reason": "UNKNOWN_ITEM_ID:" + sk}
		var raw_v = st[k]
		if typeof(raw_v) != TYPE_INT and typeof(raw_v) != TYPE_FLOAT:
			return {"valid": false, "reason": "INVALID_ITEM_COUNT_TYPE:" + sk}
		var fv = float(raw_v)
		if is_nan(fv) or is_inf(fv) or fv < 0.0 or floor(fv) != fv:
			return {"valid": false, "reason": "INVALID_ITEM_COUNT:" + sk}
		var iv = int(fv)
		var max_s = int(items_def[sk].get("stackMax", 99))
		if iv > max_s:
			return {"valid": false, "reason": "EXCEEDS_STACK_MAX:" + sk}
	var clock = data.get("simulatedSeconds", 0.0)
	if typeof(clock) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(clock)) or clock < 0:
		return {"valid":false,"reason":"INVALID_SIMULATION_CLOCK"}
	var records = data.get("renewable", {})
	if not records is Dictionary or records.size() > 256:
		return {"valid":false,"reason":"INVALID_RESOURCE_CYCLES"}
	var history = data.get("collectedForage", {})
	if not history is Dictionary:
		return {"valid":false,"reason":"INVALID_FORAGE_HISTORY"}
	for id in records:
		var record = records[id]
		if not _valid_renewable_id(str(id)) or not history.has(id) or not record is Dictionary or not record.get("available") is bool:
			return {"valid":false,"reason":"INVALID_RESOURCE_RECORD"}
		var next_at = record.get("nextAt")
		var generation = record.get("generation")
		if typeof(next_at) not in [TYPE_FLOAT,TYPE_INT] or typeof(generation) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(next_at)) or next_at < 0 or generation < 1 or generation > 1000000000 or generation != floor(float(generation)) or (record.available and next_at > clock):
			return {"valid":false,"reason":"INVALID_RESOURCE_GENERATION"}
	return {"valid": true}

func serialize() -> Dictionary:
	return {
		"stacks": stacks.duplicate(true),
		"storedInstanceMeta": stored_instance_meta.duplicate(true),
		"collectedForage": collected_forage.duplicate(true),
		"renewable":renewable.duplicate(true),"simulatedSeconds":simulated_seconds,
		"stats": stats.duplicate(true),
	}

func deserialize(data: Dictionary) -> void:
	reset_new_game()
	if not (data is Dictionary):
		return
	var st = data.get("stacks", {})
	if st is Dictionary:
		for k in st.keys():
			var c = int(st[k])
			if c > 0 and items_def.has(str(k)):
				stacks[str(k)] = min(c, int(items_def[str(k)].get("stackMax", 99)))
	var sm = data.get("storedInstanceMeta", {})
	if sm is Dictionary:
		stored_instance_meta = sm.duplicate(true)
	var cf = data.get("collectedForage", {})
	if cf is Dictionary:
		collected_forage = cf.duplicate(true)
	renewable = data.get("renewable", {}).duplicate(true)
	simulated_seconds = float(data.get("simulatedSeconds", 0.0))
	var sd = data.get("stats", {})
	if sd is Dictionary:
		for k in stats.keys():
			if sd.has(k): stats[k] = int(sd[k])
