extends RefCounted

## One line drawing for every talent, and a lock, on a 24 x 24 sheet. They are drawn again at every interface scale, so they stay sharp.

const LINES := {
	"t_steady": "M12 3v5M12 16v5M3 12h5M16 12h5M12 12h.01",
	"t_edge": "M4 20L18 4l2 2L8 18M4 20l1-5 4 4z",
	"t_loader": "M8 3h8v14l-2 4h-6zM8 8h8M8 12h8",
	"t_eye": "M2 12c5-8 15-8 20 0c-5 8-15 8-20 0zM12 9a3 3 0 1 0 .01 0",
	"t_blast": "M12 2l2 6 6-3-3 6 5 2-6 2 2 6-6-4-6 4 2-6-6-2 6-2-3-6 6 3z",
	"t_lethal": "M12 3a8 8 0 0 0-5 14v4h10v-4a8 8 0 0 0-5-14zM9 12h.01M15 12h.01M12 17v4",
	"t_trigger": "M4 7l6 5-6 5M11 7l6 5-6 5M20 6v12",
	"t_overkill": "M5 21V9l7-6 7 6v12M12 9v10M8 15l4 4 4-4",
	"t_tough": "M12 20C2 13 4 5 9 5c2 0 3 2 3 3c0-1 1-3 3-3c5 0 7 8-3 15z",
	"t_cell": "M8 5h8v16H8zM10 2h4v3h-4zM12 9l-2 4h4l-2 4",
	"t_plate": "M12 2l8 3v7c0 5-4 8-8 10c-4-2-8-5-8-10V5zM12 6v12M7 10h10",
	"t_regen": "M12 5v14M5 12h14M20 5a11 11 0 0 1 0 14M4 5a11 11 0 0 0 0 14",
	"t_fast": "M13 2L5 13h6l-2 9 10-13h-6z",
	"t_reflex": "M5 5l5 7-5 7M19 5l-5 7 5 7M12 3v3M12 18v3",
	"t_guard": "M12 2l8 3v7c0 5-4 8-8 10c-4-2-8-5-8-10V5zM8 12l3 3 5-6",
	"t_last": "M12 21v-9M7 7a5 5 0 0 1 10 0c0 3-2 4-5 5c-3-1-5-2-5-5zM6 21h12",
	"t_well": "M12 3c5 7 6 9 6 12a6 6 0 0 1-12 0c0-3 1-5 6-12zM9 15a3 3 0 0 0 3 3",
	"t_focus": "M12 7a5 5 0 1 0 .01 0M12 2v2M12 20v2M2 12h2M20 12h2M12 12h.01",
	"t_flow": "M2 8c3-4 6-4 10 0s7 4 10 0M2 16c3-4 6-4 10 0s7 4 10 0",
	"t_short": "M12 3a9 9 0 1 0 9 9M12 7v5l4 2M17 3l4 0 0 4",
	"t_siphon": "M4 4h16l-6 8v8l-4-3v-5z",
	"t_leech": "M12 20C4 14 4 7 8 7c2 0 4 2 4 3c0-1 2-3 4-3c4 0 4 7-4 13zM12 2v3M7 3l1 2M17 3l-1 2",
	"t_echo": "M12 11a1 1 0 1 0 .01 0M8 8a6 6 0 0 0 0 8M16 8a6 6 0 0 1 0 8M5 5a10 10 0 0 0 0 14M19 5a10 10 0 0 1 0 14",
	"t_fleet": "M4 18h16c0-3-4-4-7-5l-2-7H5zM2 9h2M1 13h3",
	"t_catalyst": "M9 2h6M10 2v7L4 20h16L14 9V2M7 15h10M11 18h.01M14 12h.01",
	"t_study": "M12 6c-3-3-7-3-10-2v14c3-1 7-1 10 2c3-3 7-3 10-2V4c-3-1-7-1-10 2zM12 6v14",
	"t_medic": "M3 8h18v12H3zM8 8V4h8v4M12 11v6M9 14h6",
	"t_salvage": "M4 9l8-5 8 5v8l-8 5-8-5zM4 9l8 5 8-5M12 14v8",
	"t_sense": "M12 2l3 7 7 3-7 3-3 7-3-7-7-3 7-3z",
	"lock": "M5 11h14v10H5zM8 11V7a4 4 0 0 1 8 0v4M12 15v2",
	"t_wander": "M12 3a9 9 0 1 0 .01 0M15 9l-2 5-5 2 2-5z",
}

static var _made := {}


static func picture(id: String, wide := 26) -> Texture2D:
	var key := "%s %d" % [id, wide]
	if not _made.has(key):
		_made[key] = DPITexture.create_from_string("<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 24 24' fill='none' stroke='#ffffff' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'><path d='%s'/></svg>" % [wide, wide, LINES.get(id, "M5 5h14v14H5z")])
	return _made[key]
