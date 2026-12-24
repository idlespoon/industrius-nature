extends RefCounted

## Shared inventory icon layout. Footprint size stays independent of artwork size.

const PADDING := 3.0
const PADDING_MIN := 2.0
const QUANTITY_FONT_MIN := 10
const QUANTITY_FONT_MAX := 13

static var _content_rects: Dictionary = {}
static var _display_textures: Dictionary = {}
static var _tiles: Dictionary = {}


static func footprint_rect(origin: Vector2, footprint: Vector2i, cell_size: int) -> Rect2:
	return Rect2(origin, Vector2(footprint.x * cell_size - 1, footprint.y * cell_size - 1))


## Rounded backing for an item, tinted by the item's own color.
static func draw_tile(canvas: CanvasItem, rect: Rect2, tint: Color, border: Color, thick: int) -> void:
	var key := "%s|%s|%d" % [tint.to_html(), border.to_html(), thick]
	var tile: StyleBoxFlat = _tiles.get(key)
	if tile == null:
		tile = StyleBoxFlat.new()
		tile.bg_color = Color(0.15, 0.165, 0.19).lerp(Color(tint.r, tint.g, tint.b), 0.16)
		tile.border_color = border
		tile.set_border_width_all(thick)
		tile.set_corner_radius_all(3)
		_tiles[key] = tile
	canvas.draw_style_box(tile, rect)


static func icon_padding(rect: Rect2) -> float:
	var span := minf(rect.size.x, rect.size.y)
	return clampf(span * 0.08, PADDING_MIN, PADDING)


static func icon_box(rect: Rect2) -> Rect2:
	var pad := icon_padding(rect)
	return Rect2(rect.position + Vector2(pad, pad), rect.size - Vector2(pad * 2.0, pad * 2.0))


static func content_rect(tex: Texture2D) -> Rect2:
	if tex == null:
		return Rect2()
	var key := tex.get_rid().get_id()
	if _content_rects.has(key):
		return _content_rects[key]
	var full := Rect2(Vector2.ZERO, tex.get_size())
	var image := tex.get_image()
	if image == null:
		_content_rects[key] = full
		return full
	if image.is_compressed():
		image.decompress()
	var used := image.get_used_rect()
	if used.size.x < 1 or used.size.y < 1:
		used = Rect2i(Vector2i.ZERO, Vector2i(full.size))
	var rect := Rect2(Vector2(used.position), Vector2(used.size))
	_content_rects[key] = rect
	return rect


static func display_texture(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var key := tex.get_rid().get_id()
	if _display_textures.has(key):
		return _display_textures[key]
	var region := content_rect(tex)
	var full := tex.get_size()
	if region.position == Vector2.ZERO and region.size == full:
		_display_textures[key] = tex
		return tex
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = region
	_display_textures[key] = atlas
	return atlas


static func fitted_icon_rect(tex: Texture2D, box: Rect2) -> Rect2:
	if tex == null or box.size.x < 4.0 or box.size.y < 4.0:
		return Rect2()
	var tex_size := content_rect(tex).size
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return Rect2()
	var scale := minf(box.size.x / tex_size.x, box.size.y / tex_size.y)
	var drawn := tex_size * scale
	return Rect2(box.position + (box.size - drawn) * 0.5, drawn)


static func shows_quantity(def: ItemDef, quantity: int) -> bool:
	if def == null:
		return quantity > 1
	if def.max_stack <= 1:
		return false
	return quantity > 1


static func quantity_text(quantity: int) -> String:
	return "x%d" % quantity


static func draw_item(canvas: CanvasItem, rect: Rect2, tex: Texture2D, def: ItemDef, quantity: int, rotated: bool, alpha: float = 1.0) -> void:
	if canvas == null:
		return
	var box := icon_box(rect)
	if tex:
		var drop := Rect2(box.position + Vector2(0.75, 1.25), box.size)
		_draw_fitted(canvas, tex, drop, rotated, Color(0, 0, 0, 0.4 * alpha))
		_draw_fitted(canvas, tex, box, rotated, Color(1, 1, 1, alpha))
	elif def:
		var font := ThemeDB.fallback_font
		canvas.draw_string(font, rect.position + Vector2(4, 14), def.display_name, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 8, 11, Color(1, 1, 1, alpha))
	if shows_quantity(def, quantity):
		_draw_quantity(canvas, rect, quantity, alpha)


static func _draw_fitted(canvas: CanvasItem, tex: Texture2D, box: Rect2, rotated: bool, modulate: Color) -> void:
	var draw_box := box
	if rotated:
		draw_box = Rect2(box.position, Vector2(box.size.y, box.size.x))
		draw_box.position += (box.size - draw_box.size) * 0.5
	var fitted := fitted_icon_rect(tex, draw_box)
	if fitted.size.x <= 0.0:
		return
	var src := content_rect(tex)
	if rotated:
		var center := box.position + box.size * 0.5
		canvas.draw_set_transform(center, PI * 0.5, Vector2.ONE)
		var local := Rect2(fitted.position - center, fitted.size)
		canvas.draw_texture_rect_region(tex, local, src, modulate)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		canvas.draw_texture_rect_region(tex, fitted, src, modulate)


static func _draw_quantity(canvas: CanvasItem, rect: Rect2, quantity: int, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var font_size := clampi(int(rect.size.y * 0.28), QUANTITY_FONT_MIN, QUANTITY_FONT_MAX)
	var text := quantity_text(quantity)
	var text_size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pad := Vector2(3, 2)
	var origin := Vector2(rect.end.x - text_size.x - pad.x - 1.0, rect.end.y - 4.0)
	var back := Rect2(origin.x - pad.x, origin.y - font_size, text_size.x + pad.x * 2.0, font_size + 3.0)
	canvas.draw_rect(back, Color(0.04, 0.04, 0.05, 0.72 * alpha))
	canvas.draw_string(font, origin + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.7 * alpha))
	canvas.draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 1, 1, alpha))
