extends Node

## Server-authoritative wallets and open trades.

var _wallets := {} # peer_id -> credits
var _trades := {} # trade_id -> TradeSession
var _peer_trade := {} # peer_id -> trade_id
var _invites := {} # target peer -> requesting peer
var _trade_counter := 0

const STARTING_CREDITS := 100


func ensure_wallet(peer_id: int) -> void:
	if peer_id <= 1:
		return
	if not _wallets.has(peer_id):
		_wallets[peer_id] = STARTING_CREDITS


func credits_of(peer_id: int) -> int:
	ensure_wallet(peer_id)
	return int(_wallets.get(peer_id, 0))


func set_credits(peer_id: int, amount: int) -> void:
	ensure_wallet(peer_id)
	_wallets[peer_id] = maxi(0, amount)


func add_credits(peer_id: int, delta: int) -> int:
	ensure_wallet(peer_id)
	_wallets[peer_id] = maxi(0, int(_wallets[peer_id]) + delta)
	return int(_wallets[peer_id])


func can_afford(peer_id: int, amount: int) -> bool:
	return credits_of(peer_id) >= amount


func clear_peer(peer_id: int) -> void:
	cancel_trade_for(peer_id)
	clear_invite_for(peer_id)
	_wallets.erase(peer_id)


func trade_for(peer_id: int) -> TradeSession:
	var trade_id := str(_peer_trade.get(peer_id, ""))
	if trade_id.is_empty():
		return null
	return _trades.get(trade_id) as TradeSession


func invite_trade(from_peer: int, to_peer: int) -> bool:
	if from_peer <= 1 or to_peer <= 1 or from_peer == to_peer:
		return false
	if _peer_trade.has(from_peer) or _peer_trade.has(to_peer):
		return false
	if _invites.has(from_peer) or _invites.has(to_peer):
		return false
	if _invites.values().has(from_peer) or _invites.values().has(to_peer):
		return false
	_invites[to_peer] = from_peer
	return true


func pending_invite_from(target_peer: int) -> int:
	return int(_invites.get(target_peer, 0))


func pending_invite_target(from_peer: int) -> int:
	for target in _invites.keys():
		if int(_invites[target]) == from_peer:
			return int(target)
	return 0


func clear_invite_for(peer_id: int) -> void:
	_invites.erase(peer_id)
	for target in _invites.keys():
		if int(_invites[target]) == peer_id:
			_invites.erase(target)


func begin_trade(peer_a: int, peer_b: int) -> TradeSession:
	if peer_a <= 1 or peer_b <= 1 or peer_a == peer_b:
		return null
	if _peer_trade.has(peer_a) or _peer_trade.has(peer_b):
		return null
	clear_invite_for(peer_a)
	clear_invite_for(peer_b)
	ensure_wallet(peer_a)
	ensure_wallet(peer_b)
	_trade_counter += 1
	var trade := TradeSession.new()
	trade.trade_id = "trade_%d" % _trade_counter
	trade.peer_a = peer_a
	trade.peer_b = peer_b
	_trades[trade.trade_id] = trade
	_peer_trade[peer_a] = trade.trade_id
	_peer_trade[peer_b] = trade.trade_id
	return trade


func cancel_trade_for(peer_id: int) -> TradeSession:
	var trade := trade_for(peer_id)
	if trade == null:
		return null
	_peer_trade.erase(trade.peer_a)
	_peer_trade.erase(trade.peer_b)
	_trades.erase(trade.trade_id)
	return trade


func settle_trade(trade: TradeSession, bag_a: InventoryGrid, bag_b: InventoryGrid) -> String:
	if trade == null or not trade.both_ready():
		return "not_ready"
	if not can_afford(trade.peer_a, trade.credits_a) or not can_afford(trade.peer_b, trade.credits_b):
		return "credits"
	for uid in trade.offer_a:
		if bag_a.get_item(str(uid)) == null:
			return "missing_a"
	for uid in trade.offer_b:
		if bag_b.get_item(str(uid)) == null:
			return "missing_b"
	# Pull offered items first so capacity checks use free space.
	var moved_a: Array[ItemInstance] = []
	var moved_b: Array[ItemInstance] = []
	for uid in trade.offer_a:
		var item := bag_a.remove(str(uid))
		if item == null:
			_restore(moved_a, bag_a)
			_restore(moved_b, bag_b)
			return "missing_a"
		moved_a.append(item)
	for uid in trade.offer_b:
		var item_b := bag_b.remove(str(uid))
		if item_b == null:
			_restore(moved_a, bag_a)
			_restore(moved_b, bag_b)
			return "missing_b"
		moved_b.append(item_b)
	for item in moved_a:
		if bag_b.add_or_stack(item) != null:
			_restore(moved_a, bag_a)
			_restore(moved_b, bag_b)
			for leftover in moved_a:
				pass
			return "capacity_b"
	for item in moved_b:
		if bag_a.add_or_stack(item) != null:
			# Best-effort: put remaining back; prior items may already be stacked.
			_restore(moved_b, bag_b)
			_restore(moved_a, bag_a)
			return "capacity_a"
	add_credits(trade.peer_a, trade.credits_b - trade.credits_a)
	add_credits(trade.peer_b, trade.credits_a - trade.credits_b)
	cancel_trade_for(trade.peer_a)
	return "ok"


func _restore(items: Array, bag: InventoryGrid) -> void:
	for item in items:
		if item == null:
			continue
		if bag.add_or_stack(item) != null:
			var spot := bag.find_fit(item)
			if spot.x >= 0:
				bag.place(item, spot.x, spot.y)
