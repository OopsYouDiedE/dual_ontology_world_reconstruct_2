extends CanvasLayer
## Burned-in review panel for autoplay recordings (tools only). Top right, out of the way of
## the game's own HUD: who is playing, what they mean to do, which keys / mouse they use right
## now, how far a gaze has charged, the caption bar's quiet gap, the last story triggers (what
## fired, from which trigger, whether it reached the screen) and the pass / miss of each check.


var pilot
var persona_zh := ""
var seed_value := 0
var _panel: PanelContainer
var _text: RichTextLabel
var _accum := 0.0

func setup(p, name_zh: String, s: int) -> void:
	pilot = p
	persona_zh = name_zh
	seed_value = s
	layer = 120
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.05, 0.72)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -470
	_panel.offset_right = -10
	_panel.offset_top = 96
	add_child(_panel)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.custom_minimum_size = Vector2(450, 0)
	_text.add_theme_font_size_override("normal_font_size", 13)
	_text.add_theme_font_size_override("bold_font_size", 13)
	_panel.add_child(_text)

func _process(dt: float) -> void:
	_accum += dt
	if _accum < 0.05 or pilot == null:
		return
	_accum = 0.0
	_text.text = _compose()

func _key(on: bool, label: String) -> String:
	return "[bgcolor=#c9a35b][color=#111] %s [/color][/bgcolor]" % label if on else "[color=#59606b] %s [/color]" % label

func _compose() -> String:
	var g = pilot.game
	var eng = g._story.engine
	var lines := PackedStringArray()
	lines.append("[b][color=#f0d394]自动试玩 · %s[/color][/b]  种子 %d   游戏内 %s   录像 %s" % [persona_zh, seed_value, eng.clock_text() if g._story.active else "--:--", _mmss(pilot.t)])
	lines.append("[color=#c4bfb5]意图：[/color]%s" % pilot.intent)
	var h: Dictionary = pilot.held
	var keys := _key(h.get("move_up", false), "W") + _key(h.get("move_left", false), "A") + _key(h.get("move_down", false), "S") + _key(h.get("move_right", false), "D") + _key(h.get("rogue_sprint", false), "⇧跑")
	var flash: String = pilot.last_key
	keys += "   " + (("[bgcolor=#e26d4f][color=#fff] %s [/color][/bgcolor]" % flash) if flash != "" else "[color=#59606b] 按键 [/color]")
	keys += "   鼠标 %s" % ("[color=#f0d394]%4d px/s[/color]" % int(pilot.mouse_px) if pilot.mouse_px > 40 else "[color=#59606b]静止[/color]")
	lines.append(keys)
	var gz: Dictionary = g._story._gaze
	var gaze_txt := "—"
	for k in gz:
		gaze_txt = "%s %.2f / %.2f s" % [k, float(gz[k]), g._story.GAZE_HOLD]
	var quiet := float(eng.get_var("story.quiet_s"))
	var busy: bool = pilot.caption_busy()
	lines.append("凝视蓄力：%s    字幕：%s  安静 %.1f s%s" % [gaze_txt, "[color=#f0d394]显示中[/color]" if busy else "空", minf(quiet, 99.0), "（≥2.5 才放被动台词）" if quiet < 2.5 else ""])
	if str(g.modal) != "":
		return "
".join(lines)  # a page is open: keep the panel to three lines
	lines.append("[color=#c4bfb5]—— 剧情触发（台词 ← 触发方式）——[/color]")
	var shown := 0
	for i in range(pilot.posts.size() - 1, -1, -1):
		if shown >= 6:
			break
		var r: Dictionary = pilot.posts[i]
		var age: float = pilot.t - float(r.t)
		var col := "#f2efe9" if age < 4.0 else "#8d95a3"
		lines.append("[color=%s]%s  %s ← %s%s%s[/color]" % [col, _mmss(r.t), r.id, r.trigger, " 被动" if r.passive else "", "" if r.shown else " [color=#e26d4f](未上屏)[/color]"])
		shown += 1
	if shown == 0:
		lines.append("[color=#59606b]（还没有）[/color]")
	lines.append("[color=#c4bfb5]—— 检查 ——[/color]")
	var checks := 0
	for i in range(pilot.expectations.size() - 1, -1, -1):
		if checks >= 4:
			break
		var x: Dictionary = pilot.expectations[i]
		var mark := "[color=#8d95a3]…[/color]"
		if x.done:
			mark = "[color=#7fd18b]✓[/color]" if x.ok else ("[color=#e0c070]△[/color]" if x.soft else "[color=#ef6b62]✗[/color]")
		lines.append("%s %s" % [mark, pilot._expect_text(x)])
		checks += 1
	return "\n".join(lines)

static func _mmss(sec: float) -> String:
	return "%02d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]
