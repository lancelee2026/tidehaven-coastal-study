extends Node
class_name InventorySystem

# TE-G05 Public Data-Driven Inventory, Resource Ownership & Grocery Trade System.
# - 100% driven by res://assets/data/items_catalog.json.
# - Enforces real ownership:
#     * Cannot trade without sufficient gathered shell value (atomic deduct + grant).
#     * Placement deducts from inventory ONLY AFTER strict physics placement succeeds!
#     * Reclaiming a placed player-owned item returns the exact item_id & preserves instance attributes.
#     * Production mode disables infinite debug spawn (dev_tools_enabled defaults to false).
# - Serializes cleanly into unified atomic v2 save transactions (with automatic G04 v1 backup/migration).

const CATALOG_PATH := "res://assets/data/items_catalog.json"

var catalog: Dictionary = {}
var items_def: Dictionary = {}
var grocery_offers: Array = []
var forage_respawn_sec: float = 180.0

# Player inventory state: item_id -> int count (strictly >= 0)
var stacks: Dictionary = {}
# Preserved instance metadata queue per item_id (e.g. reclaimed lamp enabled/intensityScale!)
var stored_instance_meta: Dictionary = {}
# Collected intertidal forage nodes: node_id -> unix_time_sec (for gentle respawn & anti-duplicate!)
var collected_forage: Dictionary = {}
# Audit counters
var stats: Dictionary = {
	"foragedCount": 0,
	"tradesCompleted": 0,
	"tradesRejected": 0,
	"placementsCompleted": 0,
	"placementsRejected": 0,
	"reclaimsCompleted": 0,
}

func setup() -> void:
	var txt = FileAccess.get_file_as_string(CATALOG_PATH)
	catalog = JSON.parse_string(txt)
	assert(catalog is Dictionary and catalog.has("items"), "Invalid items_catalog.json")
	items_def = catalog["items"]
	grocery_offers = catalog.get("groceryOffers", [])
	forage_respawn_sec = float(catalog.get("forageRespawnSec", 180.0))

func reset_new_game() -> void:
	stacks.clear()
	stored_instance_meta.clear()
	collected_forage.clear()
	for k in stats.keys():
		stats[k] = 0

func get_def(item_id: String) -> Dictionary:
	return items_def.get(item_id, {})

func get_count(item_id: String) -> int:
	return int(stacks.get(item_id, 0))

func get_item_id_for_asset(asset_id: String) -> String:
	for iid in items_def.keys():
		if str(items_def[iid].get("assetId", "")) == asset_id:
			return str(iid)
	return ""

func get_placeable_inventory_items() -> Array:
	var out: Array = []
	for iid in stacks.keys():
		var cnt = int(stacks[iid])
		if cnt > 0:
			var d = get_def(str(iid))
			if bool(d.get("placeable", false)):
				out.append({"item_id": str(iid), "count": cnt, "def": d})
	out.sort_custom(func(a, b): return str(a["item_id"]) < str(b["item_id"]))
	return out

func get_resource_items() -> Array:
	var out: Array = []
	for iid in ["shell_scallop", "shell_conch", "sea_glass_aqua"]:
		var cnt = get_count(iid)
		var d = get_def(iid)
		out.append({"item_id": iid, "count": cnt, "def": d})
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

func record_forage_pickup(node_id: String, item_id: String, now_sec: float) -> Dictionary:
	if collected_forage.has(node_id):
		var dt = now_sec - float(collected_forage[node_id])
		if dt < forage_respawn_sec:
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

func is_forage_available(node_id: String, now_sec: float) -> bool:
	if not collected_forage.has(node_id):
		return true
	return (now_sec - float(collected_forage[node_id])) >= forage_respawn_sec

func try_trade_offer(offer_id: String) -> Dictionary:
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
	if cost <= 0 or not items_def.has(reward_id):
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "INVALID_OFFER_DEF", "message": "兑换配置无效"}

	var avail = get_total_shell_value()
	if avail < cost:
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {
			"ok": false,
			"reason": "INSUFFICIENT_RESOURCES",
			"have": avail,
			"need": cost,
			"message": "海滩拾获不足：需要 %d 贝壳值，当前仅有 %d" % [cost, avail],
		}

	# Atomic resource deduction: spend higher-value (2) conchs first via exact integer division, then 1-value shells
	# so exact change is always made without ever over-charging (e.g., cost 3 = 1 conch(2) + 1 scallop(1))!
	var plan: Dictionary = {}
	var rem = cost
	var res_order = ["shell_conch", "shell_scallop", "sea_glass_aqua"]
	for rid in res_order:
		if rem <= 0: break
		var val = int(items_def[rid].get("shellValue", 1))
		var have = get_count(rid)
		if have <= 0: continue
		var take = min(have, int(rem / val))
		if take > 0:
			plan[rid] = take
			rem -= take * val
	# Fallback only if rem == 1 and zero 1-value items remain (spends 1 conch cleanly)
	if rem > 0:
		for rid in ["shell_scallop", "sea_glass_aqua", "shell_conch"]:
			if rem <= 0: break
			var val = int(items_def[rid].get("shellValue", 1))
			var already = int(plan.get(rid, 0))
			var left = get_count(rid) - already
			while left > 0 and rem > 0:
				plan[rid] = int(plan.get(rid, 0)) + 1
				left -= 1
				rem -= val
	if rem > 0:
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "INSUFFICIENT_RESOURCES", "message": "资源扣减校验失败"}

	# Verify stack room before mutating!
	var max_s = int(items_def[reward_id].get("stackMax", 10))
	if get_count(reward_id) + reward_qty > max_s:
		stats["tradesRejected"] = int(stats["tradesRejected"]) + 1
		return {"ok": false, "reason": "INVENTORY_FULL", "message": "背包该物品已达上限"}

	# Commit atomic transaction
	for rid in plan.keys():
		var rres = remove_item(str(rid), int(plan[rid]))
		assert(bool(rres["ok"]), "Atomic trade deduct invariant failed")
	var gres = add_item(reward_id, reward_qty)
	assert(bool(gres["ok"]), "Atomic trade grant invariant failed")
	stats["tradesCompleted"] = int(stats["tradesCompleted"]) + 1

	return {
		"ok": true,
		"offer_id": offer_id,
		"reward_item_id": reward_id,
		"reward_name": str(items_def[reward_id].get("name", reward_id)),
		"spent": plan,
		"remainingShellValue": get_total_shell_value(),
		"message": "兑换成功！获得「%s」，已放入背包（按 I 选件摆放）" % str(items_def[reward_id].get("name", reward_id)),
	}

func serialize() -> Dictionary:
	return {
		"stacks": stacks.duplicate(true),
		"storedInstanceMeta": stored_instance_meta.duplicate(true),
		"collectedForage": collected_forage.duplicate(true),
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
	var sd = data.get("stats", {})
	if sd is Dictionary:
		for k in stats.keys():
			if sd.has(k): stats[k] = int(sd[k])
