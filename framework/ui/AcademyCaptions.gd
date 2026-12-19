extends VBoxContainer
## A live caption per speaker; different speakers and thoughts coexist.
## Readability (XAG 104 / Netflix Simplified-Chinese timed text): every line sits on a 60%-dark
## plate; Chinese wraps at LINE_CJK characters, English at LINE_EN; a screen holds at most two
## lines, so a long line plays as consecutive pages, each on screen for at least its
## characters / READ_CPS seconds. `posted` still carries the whole line once.
signal posted(speaker:String, text:String)
const LINE_CJK:=16
const LINE_EN:=42
const READ_CPS:=8.5
const PLATE_ALPHA:=.6
const FONT_SIZE:=20
var entries:={}
var typeface:Font
var thought_face:FontVariation

func setup(font:Font)->void:
	typeface=font
	thought_face=FontVariation.new();thought_face.base_font=font
	thought_face.variation_transform=Transform2D(Vector2.RIGHT,Vector2(-.16,1.),Vector2.ZERO)
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	offset_left=56.;offset_right=-56.;offset_top=-350.;offset_bottom=-160.
	alignment=BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation",5)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(_resize_lines)

static func _is_cjk(c:int)->bool:
	return (c>=0x3400 and c<=0x9fff) or (c>=0x20000 and c<=0x323af) or (c>=0x3000 and c<=0x303f) or (c>=0xff00 and c<=0xffef)

static func _cjk_text(text:String)->bool:
	var cjk:=0
	for i in text.length():
		if _is_cjk(text.unicode_at(i)):cjk+=1
	return cjk*3>=text.length()

## Reading units of a text (one per Chinese character, ~1.8 per English word).
static func reading_units(text:String)->float:
	var units:=0.
	var in_word:=false
	for i in text.length():
		var c:=text.unicode_at(i)
		if (c>=0x3400 and c<=0x9fff) or (c>=0x20000 and c<=0x323af):
			units+=1.;in_word=false
		elif (c>=65 and c<=90) or (c>=97 and c<=122) or (c>=48 and c<=57):
			if not in_word:units+=1.8
			in_word=true
		else:
			if c in [0x3002,0xFF01,0xFF1F,0x2026,46,63,33]:units+=.55
			in_word=false
	return units

## Seconds one page stays up: never less than its characters / READ_CPS.
static func reading_time(text:String)->float:
	return clampf(.6+reading_units(text)/READ_CPS,2.,7.)

## Total time a whole line takes on screen once paged.
static func line_time(text:String)->float:
	var t:=0.
	for page in pages_of(text):t+=reading_time(page)
	return t

## Split a line into screens of at most two caption lines, breaking after punctuation.
static func pages_of(text:String,reserve:=0)->PackedStringArray:
	var cjk:=_cjk_text(text)
	var limit:=(LINE_CJK*2 if cjk else LINE_EN*2)-reserve
	var out:=PackedStringArray()
	if text.length()<=limit:
		out.append(text);return out
	var clauses:=PackedStringArray()
	var cur:=""
	for i in text.length():
		var ch:=text[i]
		cur+=ch
		var breaker:=ch in ["，","。","？","！","；","：","…","—"] if cjk else (ch==" " and i>0 and text[i-1] in [",",".","?","!",";",":"])
		if breaker and not (i+1<text.length() and text[i+1] in ["…","—","”","」","）"]):
			clauses.append(cur);cur=""
	if not cur.is_empty():clauses.append(cur)
	var page:=""
	for clause in clauses:
		while clause.length()>limit:
			var cut:=limit
			if not cjk:
				var sp:=clause.rfind(" ",limit)
				if sp>int(float(limit)*0.5):cut=sp+1
			if not page.is_empty():out.append(page.strip_edges());page=""
			out.append(clause.substr(0,cut).strip_edges());clause=clause.substr(cut)
		if page.length()+clause.length()>limit and not page.is_empty():
			out.append(page.strip_edges());page=""
		page+=clause
	if not page.strip_edges().is_empty():out.append(page.strip_edges())
	return out

func post(id:String,speaker:String,text:String,speaker_key:String="",duration_override:float=-1.0)->void:
	var key:=speaker if speaker_key.is_empty() else speaker_key
	remove_speaker(key)
	var prefix:="" if speaker.is_empty() else "%s："%speaker
	var pages:=pages_of(text,prefix.length())
	var line:=Label.new()
	line.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	line.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	# Chinese pages are broken by hand (_cjk_break) so punctuation never starts a line.
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART if not _cjk_text(text) else TextServer.AUTOWRAP_OFF
	line.max_lines_visible=2
	line.mouse_filter=Control.MOUSE_FILTER_IGNORE
	line.add_theme_font_override("font",thought_face if speaker.is_empty() else typeface)
	line.add_theme_font_size_override("font_size",FONT_SIZE)
	line.add_theme_color_override("font_color",Color("fff5e3") if speaker.is_empty() else Color("fff3df"))
	var plate:=StyleBoxFlat.new();plate.bg_color=Color(.035,.029,.023,PLATE_ALPHA if speaker.is_empty() else maxf(PLATE_ALPHA,.78));plate.set_corner_radius_all(4)
	plate.content_margin_left=18.;plate.content_margin_right=18.;plate.content_margin_top=7.;plate.content_margin_bottom=7.
	line.add_theme_stylebox_override("normal",plate)
	if speaker.is_empty():
		line.add_theme_color_override("font_outline_color",Color("27140d"))
		line.add_theme_constant_override("outline_size",6)
	add_child(line)
	entries[key]={"id":id,"speaker":speaker,"text":text,"label":line,"pages":pages,"page":0,"prefix":prefix,"remaining":0.,"duration_override":duration_override}
	_show_page(entries[key])
	posted.emit(speaker,text)

func _show_page(entry:Dictionary)->void:
	var page:String=entry.pages[entry.page]
	var line:Label=entry.label
	var shown:=str(entry.prefix)+page
	line.text=_cjk_break(shown) if _cjk_text(shown) else shown
	var base_time:=reading_time(page)
	var dur_override:float=float(entry.get("duration_override",-1.0))
	if dur_override>0.0:
		var pages_arr:PackedStringArray=entry.pages
		if pages_arr.size()<=1:
			entry.remaining=maxf(dur_override,base_time)
		else:
			var total_base:=0.0
			for p in pages_arr:total_base+=reading_time(p)
			var share:=dur_override*(base_time/total_base) if total_base>0.0 else dur_override/float(pages_arr.size())
			entry.remaining=maxf(share,base_time)
	else:
		entry.remaining=base_time
	line.modulate.a=1.
	_fit(line)

const NO_LINE_START:="，。、？！；：…—」』）》〉”’,.?!;:)"
const NO_LINE_END:="「『（《〈“‘("

## Two balanced lines for a Chinese page longer than LINE_CJK: break near the middle, preferring
## just after a pause mark, never with punctuation opening a line, never inside …… or ——.
static func _cjk_break(text:String)->String:
	var n:=text.length()
	if n<=LINE_CJK:return text
	var target:=int(ceil(n/2.))
	var best:=-1
	var best_score:=INF
	for i in range(maxi(1,n-LINE_CJK),mini(n-1,LINE_CJK)+1):
		var c:=text[i];var p:=text[i-1]
		if NO_LINE_START.contains(c) or NO_LINE_END.contains(p) or (c==p and c in ["…","—"]):continue
		var score:=absf(i-target)-(6. if p in ["，","。","？","！","；","：","…","—"] else 0.)
		if score<best_score:best_score=score;best=i
	if best<0:best=target
	return text.substr(0,best)+"\n"+text.substr(best)

## Wrap width: at most LINE_CJK Chinese characters (or LINE_EN Latin ones) per caption line, and
## a two-line page is split evenly so no line is left holding a single character.
func _fit(line:Label)->void:
	if typeface == null or not is_instance_valid(line):
		return
	var text_width:=0.
	for part in line.text.split("\n"):text_width=maxf(text_width,typeface.get_string_size(part,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x)
	var cap:=typeface.get_string_size("永".repeat(LINE_CJK),HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x if _cjk_text(line.text) else typeface.get_string_size("n".repeat(LINE_EN),HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x
	var width:=text_width
	if text_width>cap+2.:
		width=minf(cap,text_width*.5+FONT_SIZE*1.5)
	line.custom_minimum_size.x=minf(maxf(size.x,1.),ceilf(width)+38.)

func _resize_lines()->void:
	for entry in entries.values():_fit(entry.label)

func remove_speaker(speaker:String)->void:
	if not entries.has(speaker):return
	var line:Label=entries[speaker].label
	if is_instance_valid(line):
		remove_child(line)
		line.queue_free()
	entries.erase(speaker)

func clear()->void:
	for speaker in entries.keys():remove_speaker(speaker)

func advance(dt:float)->void:
	for speaker in entries.keys():
		var entry:Dictionary=entries[speaker]
		entry.remaining-=dt
		if entry.remaining<=0.:
			if int(entry.page)+1<(entry.pages as PackedStringArray).size():
				entry.page=int(entry.page)+1
				_show_page(entry)
			else:remove_speaker(speaker)
		elif int(entry.page)+1>=(entry.pages as PackedStringArray).size() and is_instance_valid(entry.label):
			entry.label.modulate.a=clampf(entry.remaining/.32,0.,1.)
