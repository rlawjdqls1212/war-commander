extends RefCounted

## One portable font chain for controls, custom map labels and 3D signage.
## Explicit fallbacks keep Korean and tactical symbols identical on every PC.
const PRIMARY : FontFile = preload("res://assets/distribution/fonts/NanumGothic-Regular.ttf")
const SYMBOLS : FontFile = preload("res://assets/distribution/fonts/DejaVuSans.ttf")

static var _regular_font : Font
static var _bold_font : Font


static func regular() -> Font:
	if _regular_font == null:
		var primary : FontFile = PRIMARY.duplicate() as FontFile
		var symbols : FontFile = SYMBOLS.duplicate() as FontFile
		primary.allow_system_fallback = false
		symbols.allow_system_fallback = false
		primary.fallbacks = [symbols]
		_regular_font = primary
	return _regular_font


static func bold() -> Font:
	if _bold_font == null:
		var font := FontVariation.new()
		font.base_font = regular()
		font.variation_embolden = 0.35
		_bold_font = font
	return _bold_font
