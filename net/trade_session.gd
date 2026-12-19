extends RefCounted
class_name TradeSession

## Server-side peer trade state. Offers are bags of item uids + credit amounts.

var trade_id := ""
var peer_a := 0
var peer_b := 0
var offer_a: Array[String] = []
var offer_b: Array[String] = []
var credits_a := 0
var credits_b := 0
var ready_a := false
var ready_b := false


func involves(peer_id: int) -> bool:
	return peer_id == peer_a or peer_id == peer_b


func other(peer_id: int) -> int:
	if peer_id == peer_a:
		return peer_b
	if peer_id == peer_b:
		return peer_a
	return 0


func set_ready(peer_id: int, value: bool) -> void:
	if peer_id == peer_a:
		ready_a = value
	elif peer_id == peer_b:
		ready_b = value


func set_credits(peer_id: int, amount: int) -> void:
	amount = maxi(0, amount)
	if peer_id == peer_a:
		if credits_a == amount:
			return
		credits_a = amount
		ready_a = false
		ready_b = false
	elif peer_id == peer_b:
		if credits_b == amount:
			return
		credits_b = amount
		ready_a = false
		ready_b = false


func set_offer(peer_id: int, uids: Array) -> void:
	var cleaned: Array[String] = []
	for uid in uids:
		cleaned.append(str(uid))
	if peer_id == peer_a:
		if offer_a == cleaned:
			return
		offer_a = cleaned
		ready_a = false
		ready_b = false
	elif peer_id == peer_b:
		if offer_b == cleaned:
			return
		offer_b = cleaned
		ready_a = false
		ready_b = false


func both_ready() -> bool:
	return ready_a and ready_b


func to_dict() -> Dictionary:
	return {
		"trade_id": trade_id,
		"peer_a": peer_a,
		"peer_b": peer_b,
		"offer_a": offer_a.duplicate(),
		"offer_b": offer_b.duplicate(),
		"credits_a": credits_a,
		"credits_b": credits_b,
		"ready_a": ready_a,
		"ready_b": ready_b,
	}
