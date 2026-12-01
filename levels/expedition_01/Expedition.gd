extends Node3D
signal returned
# Read-only test observer; no listeners during ordinary play.
signal audit_action(kind:String, detail:String)
const Kit=preload("ExpeditionKit.gd")
const Relay=preload("ServiceSignal.gd")
const OIL_PICKUP:=35.
const Cast=preload("res://gameplay/crossing/ProductionCast.gd")
const R18n=preload("res://framework/ui/R18n.gd")
const VoiceSynth=preload("res://framework/ui/VoiceSynth.gd")
const EssenceSurgeShader=preload("res://levels/expedition_01/EssenceSurge.gdshader")
const Feel=preload("res://framework/level/FeelProfile.gd")
const RenderProfile=preload("res://framework/rendering/AcademyRenderProfile.gd")
const Stage=preload("res://framework/rendering/AcademyStage.gd")
const UnifiedInput=preload("res://framework/level/AcademyUnifiedInput.gd")
const LevelPipeline=preload("res://framework/level/AcademyLevelPipeline.gd")
const LevelRuntime=preload("res://framework/level/AcademyLevelRuntime.gd")
const InteractionSchema=preload("res://framework/interaction/AcademyInteractionSchema.gd")
var kit:=Kit.new()
var walker:=CharacterBody3D.new()
var eye:=Camera3D.new()
## Mouse look still to apply (radians: x yaw, y pitch), eased in per frame so turns don't snap.
var look_pending:=Vector2.ZERO
var survey:=Camera3D.new()
var hale:=Node3D.new()
var trail:=PackedVector3Array()
var hud:=Label.new() # Route diagnostics only (F3).
var review_hud:=Label.new()
var book_controls:Label:
	get: return manual_ui.controls
var plinth:=MeshInstance3D.new()
var review_witness:=Node3D.new()
var warning:=AudioStreamPlayer3D.new()
var hunter:=preload("AuditoryStalker.gd").new()
var manual:PanelContainer:
	get: return manual_ui.panel
var page:RichTextLabel:
	get: return manual_ui.page
var caption_toast:=Label.new()
var toast_time:=0.
var lantern:=OmniLight3D.new()
var hale_lantern:=OmniLight3D.new()
var hale_prop:Node3D
var hale_rig:Skeleton3D
var hale_hand:=-1
var north_beacon:=OmniLight3D.new()
const NORTH_READY_NOTICE:="北窗的灯亮了。"
var north_ready_signaled:=false
var ambient_bed:=AudioStreamPlayer.new()
var player_lamp:Node3D
var darkroom_mix:=0.
var evidence_thought_delay:=-1.
var demo_single_time:=0.
var demo_locked:=false
var archive:=preload("ArchiveWitness.gd").new()
const GAZE_LOCK_TIME:=2.35
# --- movement feel ---------------------------------------------------------
enum { ST_QUIET, ST_WALK, ST_RUN }
const SPEEDS := [1.55, 3.8, 6.4]
const ACCEL_GROUND:=26.
const ACCEL_TURN:=52.
const ACCEL_STOP:=34.
const ACCEL_QUIET:=44.
const AIR_CONTROL:=.20
const STEP_HEIGHT:=.19
const JUMP_SPEED:=4.35
const COYOTE:=.12
const GRAVITY_RISE:=15.5
const GRAVITY_FALL:=19.5
var stance:=ST_WALK
var stance_blend:=1.
var jump_buffer:=0.
var coyote:=0.
var aim:=0.
var aiming:=false
var land_dip:=0.
var last_vy:=0.
var air_peak:=0.
var _lamp_sway:=Vector2.ZERO
var _lamp_prev_yaw:=0.
var _lamp_prev_pitch:=0.
var catwalk_oil_grace:=0.
var solo_bridge_timer:=0.
var genome:={
	"base_oil_drain":0.22,"dark_oil_drain":1.05,"catwalk_oil_drain":1.75,
	"both_lamp_exposure_rate":0.55,"solo_bridge_sonar_interval":4.8,
	"solo_bridge_sonar_exposure":0.68,"hunter_rage_speed":5.4,"catwalk_grace_sec":3.5
}
var trust_line_cd:=0.
## Hale's orders are one TeammateInteractable group in the shared interaction HUD (Q calls him
## up, E / 1-4 / mouse wheel pick the order). This level is the provider (teammate_orders).
const Teammate=preload("res://framework/interaction/TeammateInteractable.gd")
var hale_ix:Teammate
## Body part each order's hotspot sits on (Detroit mode): hand = stop / act, shoulder = pull back,
## head = ask, body = come / go.
const ORDER_PART:={"try_gate":"hand","north":"body","trail":"body","hold":"hand","quiet_pace":"shoulder","lamp_toggle":"hand","advise":"head","check_in":"head"}
var mouse_lifecycle:=preload("ExpeditionMouse.gd").new()
const Contracts=preload("ExpeditionContracts.gd")
var contracts:=Contracts.new()
var region:=""
var niche_taken:=false
var pump_balanced:=false
var region_card_time:=0.
var fail_reason:=""
var prior_seer:=Contracts.Seer.NONE
var hale_stuck:=0.
const HALE_TURN_RATE:=TAU # radians per second
const HALE_FACE_SPEED:=.35
var hale_chasing:=false
var hale_yielded:=false
var hale_yield_left:=0.
var hale_yield_dir:=Vector3.ZERO
var hale_yaw_before_step:=0.
var hale_face_motion:=true
var hale_last:=Vector3.ZERO
var rule_breach_flash:=0.
const HALE_WAIT:=Vector3(1.12,0.,1.19)
const HALE_ENTER:=Vector3(-2.87,0.,.87)
var plate_finish:=ShaderMaterial.new()
var sight_blend:=0.
var overload_blend:=0.
var plate_presence:=1.
var plate_spill:=OmniLight3D.new()
var prompt:=Label.new()
var prompt_notice:=Label.new()
var dual_ui:DualModeInteractionHud
var runtime:AcademyLevelRuntime
var level_capabilities:Dictionary=LevelPipeline.capabilities_expedition()
var read_book:=false
var running:=false
var subtitle_id:=""
var crossing:=false
var crossing_locked:=false
var trial_near_bank:=false
var crossing_in_hale_view:=false
var checkpoint_oil:=65.
var checkpoint_item:=false
var metal_foot:=AudioStreamPlayer3D.new()
var metal_beat:=0.
var emergency:=OmniLight3D.new()
var siren:=AudioStreamPlayer3D.new()
var gallery_bell:=AudioStreamPlayer.new()
var gallery_impact:=AudioStreamPlayer.new()
var gallery_tail:=0.
var north_pause:=0.
var left_north_window:=false
var halo:=OmniLight3D.new()
var finished:=false
var shell_closed:=false
var detail_view:=-1
var mode:=-1
const Sound=preload("FeedbackSound.gd")
const Polish=preload("ExpeditionPolish.gd")
const ManualUi=preload("ExpeditionManual.gd")
var polish:=Polish.new()
var manual_ui:=ManualUi.new()
var book_page:int:
	get: return manual_ui.current_page
	set(v): manual_ui.current_page=v
var look_sens:=.0022
var demo_grace:=1.
var observers:=-1
var phase:=0.
var stride:=0.
## Shared AcademyCaptions owned by the unified runtime (UnifiedDialoguePresenter.captions).
var captions:Node
var cues:={}
var foot:=AudioStreamPlayer.new()
var chime:=AudioStreamPlayer.new()
var board_audio:=AudioStreamPlayer3D.new()
var sounds:={}
var tutorial_room:=false
var hale_gate_attempt:=false
var hale_gate_target:=Vector3.ZERO
const HALE_GATE_DURATION:=1.14
var hale_gate_effort:=0.
# Stand east of the green doorway, clear of both its mouth and the hall center.
const HALE_ARCHIVE_LOOKOUT:=Vector3(32.65,0.,1.28)
var hale_gate_guide:=0
var hale_gate_guide_wait:=0.
var hale_speed:=0.
var hale_loco:AnimationNodeStateMachinePlayback
var hale_clip:=&""
var watch_route:=PackedVector3Array()
var hale_return_path:=PackedVector3Array()
var shortcut_open:=false
var return_started:=false
var return_gate_open:=false
var shaft_mix:=0.
var shaft_bed:=AudioStreamPlayer.new()
var score:=AudioStreamPlayer.new()
var shortcut_used:=false
var exit_open:=false
var reunited:=false
var exit_requested:=false
var learned:=false
var released:=false
var collected:=false
var equipped:=false
var taken:=false
var clock_taken:=false
var service_signal:=Relay.new()
var relay_focus:=-1
var mcp_controls:=false
var posting:=false
var holding:=false
var command_path:=PackedVector3Array()
var oil:=65.0
var distraction:=0.
var hazard:=0
var lamp_on:=true
var run_time:=0.
var pair_loud:=false
var both_lamp:=false
var stomp_cool:=0.
var hale_hold:=false
var hale_rejoin_wait:=0.
var solo_escape:=false
const SOLO_HATCH:=Vector3(-2.6,1.4,1.34)
const STELE_A:=Vector3(31.5,1.5,17.40)
const STELE_B:=Vector3(52.3,2.04,22.47)
const STELE_TEXT_ZH:={
	"sound":"【井壁刻文 · 同声律】它没有眼睛，只数回声。两双鞋底同时落在铁网上，井底会听成一顿活祭——一人迈步，另一人必须屏息站死。",
	"light":"【井壁刻文 · 独灯律】深井之下只容一盏灯芯。两盏煤油灯同时爆响，会被它错认成两道脚步。按 R 掐灭自己的火苗，借同伴的微光过桥。"}
const STELE_TEXT_EN:={
	"sound":"[Shaft Wall Inscription · Unison Rule] It has no eyes—only counts echoes. Two soles hitting the iron grate together read as a feast below; one walks while the other holds breath and stillness.",
	"light":"[Shaft Wall Inscription · Single-Lamp Rule] Only one wick may burn beneath the shaft. Two crackling kerosene flames read as two pairs of boots. Press R to douse your light and borrow your partner's glow."}
const HALE_TALK_ZH:={
	"talk_rules":"别把随身抄本和这里的记录当废纸。昨夜值班的人宁可从里面反锁隔离闸，也没敢再多看井口一眼。",
	"talk_b4":"墙上的字像是撤离前用铅笔仓促划上去的……火漆封条都没来得及撕，他们走得太急了。",
	"talk_well":"脚下铁网每响一下，我后背都在发凉。你盯着前面，我替你听着井底。",
	"talk_exit":"大厅的摆撑不了多久了。你拿好校准件先走，我断后。",
	"talk_idle":"……听见上面公共大厅的动静了吗？摆速偏得越来越厉害了。我们得抓紧。"}
const HALE_TALK_EN:={
	"talk_rules":"Don't treat the copy and watch logs as scrap paper. Whoever was on watch last night bolted the isolating gate from inside rather than look down that well one more second.",
	"talk_b4":"Those words were scratched into the plaster in pencil in a rush... they never even tore off the wax seals.",
	"talk_well":"Every ring from the iron grate under us sends a chill up my spine. Watch ahead—I'll listen to the shaft.",
	"talk_exit":"The pendulum in the hall won't hold much longer. Take the unit and go—I'll guard the rear.",
	"talk_idle":"...Hear that overhead in the Public Hall? The pendulum drift is getting worse. We need to hurry."}
var hall_hale_named:=true
var hall_hale_met:=true
var hall_knows_gravity:=true
var hall_pendulum_measured:=false
var hall_rules_held:=true
var hall_watch_held:=true
var hall_lamp_held:=true
var hall_hale_trust:=0.0
var retry:=0.
var _hale_voice:Node
var hale_lamp_off:=false
var hale_quiet:=false
var _wing_shift:MeshInstance3D
var _wing_surges:Array[Dictionary]=[]
var _wing_instability:=0.0
var notice:=""
var msg_time:=0.
var last_pos:=Vector3.ZERO
func apply_hall_context(ctx:Dictionary)->void:
	if ctx.has("hale_named"):hall_hale_named=bool(ctx.hale_named)
	if ctx.has("hale_met"):hall_hale_met=bool(ctx.hale_met)
	if ctx.has("knows_gravity"):hall_knows_gravity=bool(ctx.knows_gravity)
	if ctx.has("pendulum_measured"):hall_pendulum_measured=bool(ctx.pendulum_measured)
	if ctx.has("rules_held"):hall_rules_held=bool(ctx.rules_held)
	if ctx.has("watch_held"):hall_watch_held=bool(ctx.watch_held)
	if ctx.has("lamp_held"):hall_lamp_held=bool(ctx.lamp_held)
	if ctx.has("hale_trust"):hall_hale_trust=float(ctx.hale_trust)
	_sync_hale_identity()

func hale_display_name()->String:
	if hall_hale_named:return R18n.pick("霍铎","Hale")
	return R18n.pick("那人","The man")

func _with_hale_name(text:String)->String:
	return text.replace("Hale", hale_display_name())

func _sync_hale_identity()->void:
	if is_instance_valid(hale_ix):
		hale_ix.title_zh="霍铎" if hall_hale_named else "那人"
		hale_ix.title_en="Hale" if hall_hale_named else "The man"

func _load_genome()->void:
	var path:="res://levels/expedition_01/level_genome.json"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--genome="):path=arg.trim_prefix("--genome=")
	if FileAccess.file_exists(path):
		var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			for k in parsed.keys():genome[k]=parsed[k]

func _ready()->void:
	_load_genome()
	add_child(kit);kit.build();light_stage();review_props()
	var c:=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=.32;shape.height=1.75;c.shape=shape;c.position.y=.875;walker.add_child(c);walker.floor_max_angle=deg_to_rad(60);walker.floor_constant_speed=true;walker.floor_snap_length=.28;add_child(walker);walker.position=Vector3(1,.03,0);walker.rotation.y=-PI/2;walker.add_child(eye);eye.position.y=1.57;eye.fov=73;eye.current=true
	add_child(hale);Cast.attach_hero(hale,"hale");setup_hale_animation();hale.position=Vector3(3.15,0,1.22);hale.rotation.y=PI*.5;add_child(survey);survey.far=600;survey.projection=Camera3D.PROJECTION_ORTHOGONAL
	var canvas:=CanvasLayer.new();canvas.layer=8;add_child(canvas);canvas.add_child(hud);hud.position=Vector2(22,17);hud.add_theme_font_size_override("font_size",17);hud.add_theme_constant_override("outline_size",6)
	for a in ["expedition_quiet","expedition_use","expedition_section","expedition_watch","expedition_shell","expedition_detail","expedition_hop","expedition_lamp","expedition_stomp"]:
		if not InputMap.has_action(a):InputMap.add_action(a)
	mouse_lifecycle.release()
	mouse_lifecycle.set_focused(get_window().has_focus())
	get_window().focus_entered.connect(_on_focus_entered)
	get_window().focus_exited.connect(_release_focus)
	var font:=Polish.make_font()
	hud.add_theme_font_override("font",font);hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(review_hud);review_hud.position=hud.position;review_hud.hide()
	review_hud.add_theme_font_override("font",font);review_hud.add_theme_constant_override("outline_size",6)
	review_hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	# Unified runtime: interaction UI and bottom captions are the shared components every level
	# uses; this level advances captions on its own clock. Hale is a TeammateInteractable group.
	runtime=LevelRuntime.install(self,canvas,level_capabilities,{"mode_pill_y":18.0,"caption_bottom":-72.0,"auto_refresh":false,"caption_auto_advance":false})
	dual_ui=runtime.dual_ui;captions=runtime.dialogue.captions
	runtime.set_view_provider(_expedition_interaction_view)
	runtime.interactions.register_provider("expedition",_expedition_interaction_groups)
	hale_ix=Teammate.new();hale_ix.name="HaleOrders";hale_ix.interactable_id="hale"
	_sync_hale_identity();hale.add_child(hale_ix)
	hale_ix.provider_path=hale_ix.get_path_to(self)
	runtime.teammate_called.connect(_on_teammate_called)
	canvas.add_child(caption_toast);caption_toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	caption_toast.offset_left=-460.;caption_toast.offset_top=-176.;caption_toast.offset_right=-28.;caption_toast.offset_bottom=-140.
	caption_toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	caption_toast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	caption_toast.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	caption_toast.add_theme_font_override("font",font);caption_toast.add_theme_font_size_override("font_size",17)
	caption_toast.add_theme_constant_override("outline_size",6);caption_toast.hide()
	plate_finish.shader=preload("GazePlate.gdshader");kit.test_board.material_override=plate_finish
	add_child(plate_spill);plate_spill.position=Vector3(23.85,1.2,11.75)
	plate_spill.light_color=Color("ec512e");plate_spill.omni_range=4.4;plate_spill.omni_attenuation=2.1;plate_spill.light_energy=0.
	player_lamp=Node3D.new();eye.add_child(player_lamp);player_lamp.position=Vector3(.34,-.42,-.25)
	player_lamp.add_child(lantern);lantern.position=Vector3(0,.065,-.08)
	lantern.light_color=Color("ffd09b");lantern.shadow_enabled=true
	RenderProfile.tune_omni_light(lantern,"lantern")
	_lamp_prev_yaw=walker.rotation.y;_lamp_prev_pitch=eye.rotation.x
	hale_prop=build_lantern(Vector3(-.27,1.06,.27));hale_prop.hide()
	hale_rig=hale.get_meta("skeleton")
	hale_hand=hale_rig.find_bone("mixamorig_LeftHand")
	if hale_hand<0:hale_hand=hale_rig.find_bone("hand_l")
	hale_prop.add_child(hale_lantern);hale_lantern.position=Vector3(0,.08,.13)
	hale_lantern.light_color=Color("f6c184");hale_lantern.omni_range=3.6;hale_lantern.light_energy=.42
	add_child(north_beacon);north_beacon.position=kit.north_spot.global_position+Vector3(.38,1.8,-.9)
	north_beacon.light_color=Color("ffca80");north_beacon.omni_range=3.5;north_beacon.light_energy=.85;north_beacon.hide()
	kit.section=kit.get_child(0);kit.plaque(R18n.pick("公共大厅 · 北翼入口","PUBLIC HALL · NORTH WING"),Vector3(.25,2.94,0),1.62,PI*.5)
	kit.section=kit.get_child(2);kit.plaque(R18n.pick("北窗","NORTH WINDOW"),kit.polar(10.9,1.5*PI,6.82),.68)
	sounds=Sound.clips()
	add_child(ambient_bed);ambient_bed.stream=sounds.ambience;ambient_bed.volume_db=-26.;ambient_bed.play()
	add_child(shaft_bed);shaft_bed.stream=sounds.shaft;shaft_bed.volume_db=-70.;shaft_bed.play()
	add_child(score);score.stream=sounds.cello;score.volume_db=-70.
	sound_at("opening_tail",Vector3(-.58,1.15,0),-24.,9.)
	add_child(gallery_bell);gallery_bell.stream=sounds.gallery_bell
	add_child(gallery_impact);gallery_impact.stream=sounds.gallery_impact
	add_child(foot);add_child(chime);add_child(board_audio);foot.volume_db=-21;chime.volume_db=-14;board_audio.position=Vector3(23.85,.4,12.02);board_audio.max_distance=12;board_audio.volume_db=-9
	for pos in [Vector3(23.6,2.1,4.),Vector3(24.65,2.7,8.1),Vector3(20.95,2.25,9.05),Vector3(23.85,2.4,12),Vector3(36.3,2.4,8.2),Vector3(.8,2.55,0)]:
		var lamp:=OmniLight3D.new();lamp.position=pos;lamp.omni_range=4.;lamp.light_energy=.62;lamp.light_color=Color("ffebc5");lamp.omni_attenuation=1.3;lamp.shadow_enabled=false;add_child(lamp)
	var annex:=OmniLight3D.new();add_child(annex);annex.position=Vector3(-3.4,2.22,0)
	annex.omni_range=6.2;annex.light_energy=2.4;annex.light_color=Color("ffc475");annex.shadow_enabled=true
	for marker in kit.find_children("GalleryLamp*","Marker3D",true,false):
		var service_light:=OmniLight3D.new();add_child(service_light);service_light.position=marker.global_position
		service_light.omni_range=6.;service_light.light_energy=.81;service_light.light_color=Color("ffd99d");service_light.shadow_enabled=false
		service_light.shadow_bias=.06;service_light.shadow_normal_bias=.5
	add_child(hunter);hale.add_child(metal_foot);metal_foot.stream=sounds.iron;metal_foot.volume_db=-12;add_child(siren);siren.position=Vector3(73.15,5.25,9.25);siren.max_distance=24.;siren.volume_db=-17.
	add_child(halo);halo.position=Vector3(31,2.1,2.9);halo.light_color=Color("ffbd70");halo.omni_range=6;halo.light_energy=1.4;halo.shadow_enabled=true
	add_child(emergency);emergency.position=Vector3(73.15,5.25,9.25);emergency.light_color=Color("ff5234");emergency.omni_range=5.6;emergency.omni_attenuation=1.7;emergency.hide()
	canvas.add_child(prompt);prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER);prompt.offset_left=-320;prompt.offset_right=320;prompt.offset_top=23;prompt.offset_bottom=68;prompt.vertical_alignment=VERTICAL_ALIGNMENT_TOP;prompt.add_theme_font_size_override("font_size",19);prompt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;prompt.add_theme_font_override("font",font);prompt.add_theme_constant_override("outline_size",6);prompt.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.add_child(prompt_notice);prompt_notice.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt_notice.offset_left=-340;prompt_notice.offset_right=340;prompt_notice.offset_top=52;prompt_notice.offset_bottom=80
	prompt_notice.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	prompt_notice.add_theme_font_override("font",font);prompt_notice.add_theme_font_size_override("font_size",16)
	prompt_notice.add_theme_constant_override("outline_size",6)
	prompt_notice.add_theme_color_override("font_color",Color("ffcf9a"))
	prompt_notice.mouse_filter=Control.MOUSE_FILTER_IGNORE;prompt_notice.hide()
	manual_ui.setup(canvas, font)
	add_child(polish);polish.setup(self,canvas,hud)
	polish.sound_requested.connect(sound_at)
	archive.line_requested.connect(line_once)
	archive.toast_requested.connect(toast)
	archive.sound_requested.connect(sound_at)
	archive.camera_kick_requested.connect(polish.kick)
	archive.trail_reset_requested.connect(func(points: PackedVector3Array, clear_hold: bool) -> void:
		trail.clear()
		if not points.is_empty(): trail.append_array(points)
		if clear_hold: hale_hold = false)
	archive.annotation_unlocked.connect(func(delay: float) -> void:
		cues["evidence"] = true
		evidence_thought_delay = delay)
	contracts.reset()
	contracts.trust = clampi(int(round(hall_hale_trust)) + 1, 0, 2)
	update_target()
	toast(R18n.t("hud.start_toast"))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--rogue-mcp-dir="):mcp_controls=true
	if mcp_controls:
		for action in ["expedition_look_left","expedition_look_right","expedition_look_up","expedition_look_down"]:
			if not InputMap.has_action(action):InputMap.add_action(action)
		if OS.get_cmdline_user_args().has("--expedition-b4-review"):
			read_book=true
			cues["start"]=true;cues["gate"]=true
			walker.position=Vector3(28.40,.03,14.06);hale.position=Vector3(26.9,0,14.06)

func polish_snapshot()->Dictionary:
	return {
		"walker": walker,
		"eye": eye,
		"walker_pos": walker.position,
		"section_mode": mode,
		"manual_node": manual_ui.panel,
		"manual_visible": manual_ui.is_open(),
		"debug_hud": hud,
		"prompt_node": prompt,
		"finished": finished,
		"aim": aim,
		"oil": oil,
		"lamp_on": lamp_on,
		"released": released,
		"collected": collected,
		"phase": phase,
		"in_return_gallery": in_return_gallery(walker.position),
		"hunter_visible": hunter.visible,
		"hunter_state": hunter.state,
		"hunter_exposure": hunter.exposure,
		"hunter_pos": hunter.position,
		"retry": retry,
		"stride": stride,
		"quiet_posture": speed_quiet(),
		"both_lamp": both_lamp,
		"pair_loud": pair_loud,
		"running": running,
		"demo_locked": demo_locked,
		"run_time": run_time,
		"tutorial_room": tutorial_room,
		"has_start_cue": cues.has("start"),
		"has_gate_cue": cues.has("gate"),
		"has_sealed_cue": cues.has("sealed_well"),
		"hale_order": hale_order_text(),
		"hale_name": hale_display_name(),
		"fail_reason": fail_reason,
		"contracts": contracts,
	}

func toggle_book()->void:
	_release_mouse()
	Teammate.cancel_pointing()
	var opened:=manual_ui.toggle(archive.note,cues.has("stele_sound"),cues.has("stele_light"))
	read_book=manual_ui.has_opened
	if opened:
		toast_time=0.;caption_toast.hide()
		play_ui("page",-19.)
	else:play_ui("book_close",-19.)
	prompt.visible=not opened;prompt_notice.visible=not opened and prompt_notice.text!=""
	captions.visible=not opened;polish.on_book(opened)
	polish.sync_debug_visibility()

func render_book()->void:
	manual_ui.render(archive.note,cues.has("stele_sound"),cues.has("stele_light"))
func play_ui(kind:String,db:float)->void:
	chime.stream=sounds[kind];chime.volume_db=db;chime.play()
func build_lantern(offset:Vector3)->Node3D:
	var prop:=Node3D.new();hale.add_child(prop);prop.position=offset
	var frame:=RenderProfile.make_hall_finish(Color("795732"),.54,.045)
	var flame:=StandardMaterial3D.new();flame.albedo_color=Color("ffbf6c");flame.emission_enabled=true;flame.emission=Color("ffaf51");flame.emission_energy_multiplier=2.5
	for y in [-.066,.066]:
		var cap:=MeshInstance3D.new();cap.mesh=BoxMesh.new();cap.mesh.size=Vector3(.15,.024,.115);cap.material_override=frame;prop.add_child(cap);cap.position.y=y
	for x in [-.061,.061]:
		for z in [-.047,.047]:
			var rib:=MeshInstance3D.new();rib.mesh=BoxMesh.new();rib.mesh.size=Vector3(.013,.12,.013);rib.material_override=frame;prop.add_child(rib);rib.position=Vector3(x,0,z)
	var handle:=MeshInstance3D.new();handle.mesh=TorusMesh.new();handle.mesh.inner_radius=.039;handle.mesh.outer_radius=.047;handle.rotation.x=PI*.5;handle.position.y=.095;handle.material_override=frame;prop.add_child(handle)
	var wick:=MeshInstance3D.new();wick.mesh=SphereMesh.new();wick.mesh.radius=.024;wick.mesh.height=.078;wick.material_override=flame;prop.add_child(wick)
	return prop
func toast(text:String)->void:
	audit_action.emit("feedback",text)
	caption_toast.text=text;caption_toast.show();toast_time=captions.reading_time(text)
# Keep close-range distance gain from turning small mechanical cues into stingers.
const CLOSE_CUE_CAPS := {"opening_tail": -17., "gate": -8., "airlock": -8., "relay_tap": -16., "relay_answer": -12.}
func sound_at(kind:String,pos:Vector3,db:float,distance:=90.)->void:
	var audio:=AudioStreamPlayer3D.new();add_child(audio);audio.position=pos;audio.stream=sounds[kind]
	audio.volume_db=db;audio.max_distance=distance
	if kind.begins_with("relay_"):audio.unit_size=2.
	if CLOSE_CUE_CAPS.has(kind):audio.max_db=CLOSE_CUE_CAPS[kind]
	audio.finished.connect(audio.queue_free);audio.play()
func light_stage()->void:
	# The Public Hall and every night-watch room render on this same stage.
	var w:=WorldEnvironment.new();add_child(w)
	var stage_nodes:=LevelPipeline.bootstrap_viewport(get_viewport(),w,level_capabilities,self)
	var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-48,-33,0);sun.light_energy=.31;sun.light_color=Color("fff1dc");sun.shadow_enabled=true
	sun.directional_shadow_max_distance=64;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS;sun.directional_shadow_blend_splits=true
	sun.shadow_bias=.025;sun.shadow_normal_bias=.55;sun.light_angular_distance=.45;add_child(sun)
	for p in [Vector3(6,3.9,0),Vector3(20,4.1,0),Vector3(32,3.9,0),Vector3(24,3,5),Vector3(24,3,12),Vector3(39,3,10),Vector3(61,6,10)]:
		var l:=OmniLight3D.new();l.position=p;l.omni_range=12;l.light_energy=.52;l.light_color=Color("ffe9cb");l.omni_attenuation=1.25;add_child(l)
	# Extra fills: arcade bays that were left murky, and a cold under-light that makes the shaft floor readable.
	for x in [13.,26.]:
		var f:=OmniLight3D.new();f.position=Vector3(x,3.2,0);f.omni_range=9;f.light_energy=.38;f.light_color=Color("ffdcae");f.omni_attenuation=1.4;add_child(f)
	var well:=OmniLight3D.new();well.position=Vector3(61,-8.2,10.1);well.omni_range=16;well.light_energy=.7;well.light_color=Color("8fc4d8");well.omni_attenuation=1.2;add_child(well)
	_wing_shift=stage_nodes.essence
	_build_archive_essence_surges()

func _build_archive_essence_surges()->void:
	# Archive Wing (side wing: z > 3.2, x < 46) is far more distorted than the Public Hall,
	# with intermittent Essence Upwelling fissures erupting asynchronously along the wing.
	var spots:Array[Dictionary]=[
		{"pos":Vector3(24.0,0.0,6.2),"freq":0.62,"phase":0.4,"height":2.7},
		{"pos":Vector3(29.8,0.0,14.1),"freq":0.48,"phase":2.1,"height":2.9},
		{"pos":Vector3(36.8,0.0,14.3),"freq":0.55,"phase":4.0,"height":2.8},
		{"pos":Vector3(38.2,0.0,8.8),"freq":0.70,"phase":5.3,"height":2.6},
	]
	var root_node:=Node3D.new();root_node.name="ArchiveEssenceSurges";add_child(root_node)
	for i in spots.size():
		var cfg:Dictionary=spots[i]
		var base_pos:Vector3=cfg.pos
		var anchor:=Node3D.new();anchor.name="EssenceUpwelling_%d"%i;anchor.position=base_pos;root_node.add_child(anchor)
		# Floor fissure rift disc
		var rift_mat:=StandardMaterial3D.new()
		rift_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		rift_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		rift_mat.albedo_color=Color(0.35,0.68,1.0,0.55)
		var rift_mesh:=CylinderMesh.new();rift_mesh.top_radius=0.58;rift_mesh.bottom_radius=0.58;rift_mesh.height=0.015;rift_mesh.radial_segments=16
		var rift:=MeshInstance3D.new();rift.mesh=rift_mesh;rift.material_override=rift_mat;rift.position.y=0.018;anchor.add_child(rift)
		# Two intersecting twisted Essence plume sheets
		var plume_mats:Array[ShaderMaterial]=[]
		var h:float=float(cfg.height)
		for k in 2:
			var q:=QuadMesh.new();q.size=Vector2(1.15,h)
			var sm:=ShaderMaterial.new();sm.shader=EssenceSurgeShader;sm.render_priority=106
			sm.set_shader_parameter("seed",float(i)*3.7+float(k)*1.9)
			sm.set_shader_parameter("surge_level",0.0)
			var card:=MeshInstance3D.new();card.mesh=q;card.material_override=sm
			card.position.y=h*0.5;card.rotation.y=float(k)*PI*0.5
			card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			card.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
			anchor.add_child(card);plume_mats.append(sm)
		# Rising chromatic Essence motes
		var motes:=GPUParticles3D.new();motes.amount=18;motes.lifetime=1.9;motes.position.y=0.12
		motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pm:=ParticleProcessMaterial.new()
		pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_RING;pm.emission_ring_radius=0.45;pm.emission_ring_inner_radius=0.08
		pm.direction=Vector3.UP;pm.spread=16.0;pm.initial_velocity_min=0.7;pm.initial_velocity_max=1.55
		pm.gravity=Vector3(0.0,0.35,0.0);pm.scale_min=0.5;pm.scale_max=1.1
		motes.process_material=pm
		var mq:=QuadMesh.new();mq.size=Vector2(0.045,0.045)
		var mskin:=StandardMaterial3D.new();mskin.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mskin.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;mskin.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		mskin.albedo_color=Color("6ec0ff");mq.material=mskin;motes.draw_pass_1=mq;anchor.add_child(motes)
		# Pulsing red/blue chromatic OmniLight3D
		var glow:=OmniLight3D.new();glow.position.y=1.15;glow.omni_range=6.8;glow.light_energy=0.0;glow.shadow_enabled=false;anchor.add_child(glow)
		_wing_surges.append({"anchor":anchor,"pos":base_pos,"mats":plume_mats,"rift_mat":rift_mat,"motes":motes,"light":glow,"freq":float(cfg.freq),"phase":float(cfg.phase)})

func _update_archive_essence(dt:float)->void:
	if _wing_surges.is_empty():return
	var p:=walker.position
	var in_wing:=(p.z>3.2 and p.x>12.0 and p.x<46.0)
	var local_surge_boost:=0.0
	for s in _wing_surges:
		var raw_wave:=maxf(0.0,sin(phase*float(s.freq)+float(s.phase)))
		# Sharp intermittent upwelling eruptions (quiet simmer most of the time, periodic surges)
		var erupt:=pow(raw_wave,4.2)
		var level:=0.14+1.18*erupt
		for sm in s.mats:
			(sm as ShaderMaterial).set_shader_parameter("surge_level",level)
		var hue_mix:=0.5+0.5*sin(phase*1.7+float(s.phase))
		var col:=Color("4da8ff").lerp(Color("ff523b"),hue_mix)
		(s.rift_mat as StandardMaterial3D).albedo_color=Color(col.r,col.g,col.b,0.20+0.68*erupt)
		var l:=s.light as OmniLight3D
		l.light_color=col;l.light_energy=0.22+2.65*erupt
		(s.motes as GPUParticles3D).emitting=erupt>0.16
		var d:=p.distance_to(s.pos as Vector3)
		if d<9.5:
			local_surge_boost=maxf(local_surge_boost,erupt*(1.0-d/9.5))
	var target_instab:=(0.54+0.14*sin(phase*1.3)+0.32*local_surge_boost) if in_wing else (0.06+0.16*local_surge_boost)
	_wing_instability=lerpf(_wing_instability,clampf(target_instab,0.0,0.96),1.0-exp(-4.5*dt))
	if is_instance_valid(_wing_shift) and _wing_shift.material_override is ShaderMaterial:
		_wing_shift.visible=_wing_instability>0.01
		(_wing_shift.material_override as ShaderMaterial).set_shader_parameter("instability",_wing_instability)

func _release_mouse()->void:
	mouse_lifecycle.release()
	aiming=false

func _on_focus_entered()->void:
	mouse_lifecycle.set_focused(true)

func _release_focus()->void:
	mouse_lifecycle.set_focused(false)
	aiming=false

func _exit_tree()->void:
	get_window().focus_entered.disconnect(_on_focus_entered)
	get_window().focus_exited.disconnect(_release_focus)
	_release_focus()

func _unhandled_input(ev:InputEvent)->void:
	if finished or manual.visible or mode>=0:return
	if mouse_lifecycle.capture_world_click(ev,get_viewport()):
		get_viewport().set_input_as_handled()

func _input(ev:InputEvent)->void:
	if finished:return
	var key:=0
	if ev is InputEventKey and ev.pressed and not ev.echo:key=ev.physical_keycode
	if key==KEY_F3:
		polish.toggle_debug();get_viewport().set_input_as_handled();return
	if key==KEY_V and mode<0 and not manual.visible:
		if is_instance_valid(runtime):runtime.toggle_ui_mode()
		get_viewport().set_input_as_handled();return
	if key==KEY_F8:
		R18n.toggle_locale()
		if manual.visible:render_book()
		update_target()
		toast(R18n.t("hud.lang_switched"))
		get_viewport().set_input_as_handled();return
	var watch:=key==KEY_Q or ev.is_action_pressed("expedition_watch")
	if key==KEY_ESCAPE:
		_release_mouse()
		if manual.visible:toggle_book()
		if is_instance_valid(runtime) and runtime.is_pointing():runtime.handle_input(ev)
		elif mode>=0:mode=2;section_view()
		get_viewport().set_input_as_handled()
		return
	if key in [KEY_I,KEY_TAB]:_release_mouse()
	# Hale's group is selected in the shared HUD: E / 1-4 / mouse wheel pick his order there.
	if mode<0 and not manual.visible and retry<=0 and _hud_on_teammate() and _hud_key(ev,key):
		if runtime.handle_input(ev):
			get_viewport().set_input_as_handled();return
	if ev is InputEventKey and ev.pressed and not ev.echo and mode<0:
		if key in [KEY_I,KEY_TAB] or key in [KEY_1,KEY_KP_1]:
			toggle_book();get_viewport().set_input_as_handled();return
		if ev.physical_keycode==KEY_SHIFT and not manual.visible:running=not running;return
	if manual.visible:
		if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode in [KEY_LEFT,KEY_RIGHT]:
			book_page=posmod(book_page+(1 if ev.physical_keycode==KEY_RIGHT else -1),5);render_book();play_ui("page",-19.)
		return
	# Right mouse / LT is the steady-hand stance: half sensitivity, tighter FOV.
	if ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT:
		aiming=ev.pressed and mouse_lifecycle.focused and mode<0;return
	if ev is InputEventJoypadButton and ev.button_index==JOY_BUTTON_LEFT_SHOULDER:
		aiming=ev.pressed;return
	if ev is InputEventMouseMotion and mode<0 and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		var gain:=look_sens*Feel.aim_gain_scale(aim)
		look_pending+=Vector2(-ev.relative.x,-ev.relative.y)*gain
	if key==KEY_F4 or ev.is_action_pressed("expedition_section"):section_view();return
	if mode>=0:
		if key==KEY_F6 or ev.is_action_pressed("expedition_detail"):detail_camera();return
		if key==KEY_F5 or ev.is_action_pressed("expedition_shell"):shell_closed=not shell_closed;show_shell()
		return
	if key==KEY_BRACKETLEFT or key==KEY_BRACKETRIGHT:
		look_sens=clampf(look_sens*(1.12 if key==KEY_BRACKETRIGHT else 1./1.12),.0008,.006);say(R18n.t("hud.sens",[roundi(look_sens/.0022*100.)]));return
	if retry<=0 and bool(level_capabilities.get("allow_jump",true)) and (key==KEY_SPACE or ev.is_action_pressed("expedition_hop")):jump_buffer=.16;return
	if retry<=0 and bool(level_capabilities.get("allow_lamp",true)) and (key==KEY_R or ev.is_action_pressed("expedition_lamp")):toggle_lamp();return
	if retry<=0 and bool(level_capabilities.get("allow_stomp",true)) and (key==KEY_F or ev.is_action_pressed("expedition_stomp")):stomp();return
	if key==KEY_E or ev.is_action_pressed("expedition_use"):use()
	if watch:
		if retry>0:return
		# Q goes through the unified runtime: cancel a pointed order, or call Hale's orders up.
		var q:InputEvent=ev
		if key!=KEY_Q:
			var qk:=InputEventKey.new();qk.physical_keycode=KEY_Q;qk.pressed=true;q=qk
		runtime.handle_input(q)
		get_viewport().set_input_as_handled()
		return
func section_view()->void:
	_release_mouse()
	Teammate.cancel_pointing()
	detail_view=-1;survey.projection=Camera3D.PROJECTION_ORTHOGONAL
	mode=(mode+2)%4-1
	var gate_room:=kit.get_child(1 if mode==1 else 0)
	if kit.gate.get_parent()!=gate_room:kit.gate.reparent(gate_room,false)
	shell_closed=false;show_shell()
	plinth.visible=mode>=0;review_witness.visible=mode==2;hale.visible=mode in [-1,0]
	plinth.position.y=-10.22 if mode==2 else -.73
	for i in kit.get_child_count():kit.get_child(i).visible=mode<0 or i==mode
	if mode<0:eye.current=true;return
	var target:Vector3=[Vector3(18,1.5,0),Vector3(30,1.4,8),Vector3(61,.1,10.1)][mode];survey.size=[25.,25.,38.][mode];survey.position=target+[Vector3(-33,28,34),Vector3(19,43,32),Vector3(25,33,43)][mode];survey.look_at(target);survey.current=true
# Inspect the teaching sightline at standing eye height inside the complete building.
func detail_camera()->void:
	detail_view=(detail_view+1)%3;shell_closed=true;show_shell()
	for room in kit.get_children():room.show()
	plinth.hide();review_witness.hide();survey.projection=Camera3D.PROJECTION_PERSPECTIVE;survey.fov=Polish.BASE_FOV
	var stations:=[Vector3(24.65,1.57,7.71),Vector3(38.45,1.57,10.42),Vector3(49.4,1.57,10.5)]
	var sights:=[Vector3(23.85,.05,12.02),Vector3(36.3,1.46,7.42),Vector3(61.,.38,10.1)]
	survey.position=stations[detail_view];survey.look_at(sights[detail_view]);survey.current=true
func show_shell()->void:
	for n in kit.cut:n.visible=mode<0 or shell_closed
	for n in kit.plates:n.visible=mode>=0 and not shell_closed
func say(t:String)->void:
	notice=t;msg_time=4.
	audit_action.emit("feedback",t)
func toggle_lamp()->void:
	if not lamp_on and oil<=0.:
		say(R18n.pick("灯油已尽。","The lamp is empty."));return
	lamp_on=not lamp_on
	play_ui("cue",-16.)
	say(R18n.pick("提灯已熄。","Lantern extinguished.") if not lamp_on else R18n.pick("提灯亮了。","Lantern lit."))
	if not lamp_on and released and walker.position.x>46. and not in_return_gallery(walker.position):
		line_once("lamp_off",R18n.pick("跟紧我这盏灯。你那盏掐灭了，爆响停了。","Stay in my light. Your wick is out, crackling stopped."))
func stomp()->void:
	if stomp_cool>0.:return
	stomp_cool=6.
	audit_action.emit("confirmed","跺脚")
	foot.stream=sounds.iron;foot.pitch_scale=.88;foot.volume_db=-7.;foot.play()
	polish.kick(.14)
	if released and walker.position.x>46. and not in_return_gallery(walker.position):
		hunter.probe(walker.position)
		if hunter.state=="hunt":say(R18n.pick("脚步声越来越近。","Footsteps are closing in."))
		else:
			say(R18n.pick("井底传来脚步声。","Footsteps echo up from the shaft."))
			line_once("stomp_warn",R18n.pick("你跺什么脚？把它招过来，我们俩都得交代在这！","Why stomp like that? You'll bring it down on both of us!"))
	else:say(R18n.pick("跺脚声在拱廊里回荡。","Your stomp echoes down the arcade."))
func read_stele(kind:String)->void:
	var id:="stele_"+kind
	if cues.has(id):say(R18n.pick("刻板上的字你已经记下了。","You already noted the inscription."));return
	cues[id]=true
	play_ui("ink",-14.)
	var bank:Dictionary=STELE_TEXT_EN if R18n.is_en() else STELE_TEXT_ZH
	var rule_text:String=bank["sound"] if kind=="sound" else bank["light"]
	captions.post(id,"",rule_text)
	polish.letterbox(captions.line_time(rule_text)+.3)
	if cues.has("stele_sound") and cues.has("stele_light"):
		toast(R18n.pick("两处刻文已誊入手册","Both inscriptions copied into manual"))
func talk_to_hale()->void:
	if hale.position.distance_to(walker.position)>5.5:return
	if not hall_hale_named and not cues.has("talk_intro_name"):
		hall_hale_named=true;_sync_hale_identity()
		line_once("talk_intro_name",R18n.pick("对了，刚在大厅里还没报名字——我叫霍铎。眼下先盯着前路，有异常随时喊我。","Right, I never gave my name back in the hall—I'm Hale. Keep your eyes on the path ahead and call me if anything looks off."))
		return
	var id:="talk_idle"
	if collected:id="talk_exit"
	elif released and walker.position.x>46.:id="talk_well"
	elif in_b4(walker.position):id="talk_b4"
	elif not learned:id="talk_rules"
	if cues.has(id):id="talk_idle"
	if cues.has("talk_idle") and id=="talk_idle":
		say(_with_hale_name(R18n.pick("Hale 朝你点了点头，没有说话。","Hale nods quietly without speaking.")));return
	if id=="talk_rules" and not hall_rules_held:
		line_once(id,R18n.pick("你刚才没带床头那本守则抄本吧？这里头的门道不能凭感觉闯，遇上刻字和残页都留心看。","You left that rules booklet by your bed, didn't you? Don't wing it in here—read every inscription and torn page we find."));return
	if id=="talk_idle" and not hall_knows_gravity:
		line_once(id,R18n.pick("……听见上面大厅传下来的动静了吗？这地方不对劲，我们得抓紧找到出路。","...Hear that sound coming down from the hall overhead? Something's wrong with this place—we need to move."));return
	if id=="talk_exit" and not hall_knows_gravity:
		line_once(id,R18n.pick("稳压室撑不了多久了。你拿好源核先走，我断后。","The stabilizer won't hold much longer. Take the core and go—I'll guard the rear."));return
	var bank:Dictionary=HALE_TALK_EN if R18n.is_en() else HALE_TALK_ZH
	line_once(id,bank[id])
func hale_order_text()->String:
	if not hale_return_path.is_empty():return R18n.t("hale.returning")
	if posting:return R18n.t("hale.posting")
	if holding:return R18n.t("hale.holding")
	if hale_hold:return R18n.t("hale.hold")
	if hale_gate_attempt:return R18n.t("hale.gate")
	if archive_busy():return R18n.t("hale.archive")
	if released and walker.position.x>50.:return R18n.t("hale.bridgehead")
	if hale_quiet:return R18n.t("hale.quiet_follow")
	return R18n.t("hale.follow")
func thought(id:String,text:String)->void:
	subtitle_id=id;captions.post(id,"",text)
func near(p:Vector3,d:=2.1)->bool:return walker.position.distance_to(p)<d
func in_b4(p:Vector3)->bool:
	return (p.x>27.8 and p.x<41.8 and p.z>13.05 and p.z<=15.2) or (p.x>28.5 and p.x<40.5 and p.z>15.2 and p.z<17.68)
func aimed(pos:Vector3,reach:float,cone:=.96)->bool:
	var delta:=pos-eye.global_position
	if delta.length()>reach or (-eye.global_basis.z).dot(delta.normalized())<cone:return false
	var hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position,pos,2))
	return hit.is_empty() or Vector3(hit.position).distance_to(pos)<.65
func focus()->String:
	relay_focus=-1
	if walker.position.z>16.12 and walker.position.y>.48:
		if service_signal.open and not clock_taken and aimed(Relay.HATCH,1.85,.92):return "clock"
		if not service_signal.open:
			for i in Relay.PORTS.size():
				if aimed(Relay.PORTS[i],1.48,.94):relay_focus=i;return "relay"
			if aimed(Relay.HATCH,1.65,.94):return "clock_locked"
	if not released and walker.position.x<35.9 and aimed(Vector3(36.,1.57,0),2.,.91):return "gate"
	if not taken and walker.position.z<15.2 and aimed(Vector3(34.14,.5,14.67),2.8):return "loot"
	if aimed(Vector3(23.6,1.03,4),2.8):return "note"
	if not niche_taken and aimed(Vector3(13.9,.62,5.9),2.6,.93):return "niche_oil"
	if not pump_balanced and aimed(Vector3(39.2,1.10,3.1),2.8,.92):return "pump_valve"
	if not released and aimed(Vector3(36.3,1.35,7.72),3.):return "lever"
	if released and not collected and aimed(kit.core.position,2.8):return "core"
	if collected and not shortcut_open and aimed(kit.leaf.global_position,3.5,.94):return "return"
	if collected and not exit_open and walker.position.x>=0. and aimed(Vector3(.37,1.5,0),3.):return "exit"
	if released and not collected and aimed(kit.watch_station.global_position,2.7,.92):return "north"
	if released and walker.position.x>47.45 and near(Vector3(49,0,10),4.5) and aimed(kit.polar(12.45,1.5*PI,6.42),24,.976):return "north"
	if equipped and walker.position.x>46:
		var landing:Variant=Plane(Vector3.UP,hunter.CENTER.y).intersects_ray(eye.global_position,-eye.global_basis.z)
		if landing!=null and landing.distance_to(hunter.CENTER)<13.:return "throw"
	if not solo_escape and exit_open and walker.position.x<0. and aimed(SOLO_HATCH,2.6,.93):return "solo_exit"
	if aimed(STELE_A,2.4,.93):return "stele1"
	if kit.vault_can.visible and aimed(kit.vault_can.global_position,2.4,.94):return "vault_oil"
	if aimed(STELE_B,2.6,.93):return "stele2"
	if mode<0:
		var maintenance_target:=kit.maintenance.target(eye,walker)
		if maintenance_target!="":return maintenance_target
	if hale.visible and mode<0:
		var hd:=hale.position+Vector3.UP*1.25-eye.global_position
		var hd_len:=hd.length()
		if hd_len<5.5 and (-eye.global_basis.z).dot(hd.normalized())>.965:
			var hale_hit:=get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position,hale.position+Vector3.UP*1.25,2))
			# 命中点若在 Hale 身前（有墙隔开）则不给指令；穿过或打在他身上都算看得见。
			if hale_hit.is_empty() or Vector3(hale_hit["position"]).distance_to(eye.global_position)>=hd_len-.35:return "hale"
	return ""
func use()->void:
	if retry>0 or manual.visible:return
	var target:=focus()
	audit_action.emit("use",target)
	if target!="":polish.kick(.07)
	match target:
		"maintenance_lift","maintenance_oil":kit.maintenance.operate(target,self)
		"gate":
			polish.kick(.22)
			sound_at("gate",Vector3(36.,1.46,0),-14.,12.)
			thought("gate_test",R18n.pick("闸门从里面锁死了。前班把井区封死，连备用源核都没带出来。","Bolted from inside. Night shift sealed the shaft and left the spare core in there."))
			confirm_gate_locked()
		"note":captions.post("archive_note",R18n.pick("残页","Torn Page"),R18n.pick("“11月23日丑时。观察窗紧闭，我俯身记数时无意抬头——玻璃外那块琥珀板竟因我一人注视而凝成实面。可学徒凑过来同看的一瞬，板面骤然血红崩裂。官方守则写反了。”","\"Nov 23, 02:00. Through the shut glass, my lone gaze settled the amber plate solid. The moment my apprentice looked over my shoulder, it bled red and collapsed. The official manual has it backwards.\""))
		"niche_oil":
			if Vector2(walker.velocity.x,walker.velocity.z).length()>.85:
				say(R18n.pick("先站稳，再把油壶提起来。","Stand steady first, then lift the oil tin."))
				return
			niche_taken=true;oil=minf(100.,oil+24.);kit.niche_oil.hide()
			play_ui("cue",-16.);toast(R18n.pick("已补充灯油。","Lamp oil refilled."))
			contracts.award("niche_quiet")
			show_line("niche",R18n.pick("拿稳，别洒在铁网上。前班藏的备用油壶，走南栈桥用得上。","Steady—don't spill on the grating. Night shift stashed this reserve tin for the south catwalk."))
		"loot":
			taken=true;oil=minf(100.,oil+OIL_PICKUP);kit.oil_tin.hide()
			if released:checkpoint_oil=minf(100.,checkpoint_oil+OIL_PICKUP)
			play_ui("cue",-16.);toast(R18n.pick("已收起灯油。","Took lamp oil."))
		"clock":
			clock_taken=true;equipped=true;kit.clock_cache.hide();play_ui("cue",-16.)
			if released:checkpoint_item=true
			toast(R18n.pick("已收起节拍器。","Took metronome."))
		"relay":use_relay(relay_focus)
		"lever":
			if released or focus()!="lever":return
			archive.facts.decide("master_release",true,"player operated the B5 lever")
			hale_gate_attempt=false
			create_tween().tween_property(kit.shaft_shutter,"position:y",4.66,.90)
			released=true;polish.gate_lift(kit.gate);if kit.shaft_lamp:kit.shaft_lamp.light_color=Color(.56,.96,.74);kit.shaft_lamp.light_energy=2.2
			checkpoint_oil=oil;checkpoint_item=equipped;hunter.wake();polish.kick(.5);polish.punch(-5.);sound_at("lever",kit.panel.position,-4.);sound_at("chain",Vector3(44.5,1.5,10.1),-2.,22.);sound_at("chain",Vector3(36.,2.,0.),-5.);thought("release",R18n.pick("东侧井筒闸门和铁闸都开了，直接向东进井区。井底也有动静了。","East shaft shutter and isolating gate are both open—head east into the shaft. Something in the pit just woke."))
		"core":
			left_north_window=holding
			collected=true;hunter.rage_grace=3.0;begin_hale_return();polish.kick(.32);polish.punch(-4.);kit.core.hide();emergency.show();siren.stream=sounds.alarm;siren.play()
			thought("core",R18n.pick("拿到了，别回头！上东侧螺旋梯，撞开上层绿漆应急门撤离。","Got the core—move! Up the east spiral, through the green emergency door."))
		"return":
			shortcut_open=true;polish.kick(.38);sound_at("escape",kit.leaf.global_position,-5.)
			create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(kit.leave_pivot,"rotation:y",1.43,.42)
		"exit":
			exit_open=true;create_tween().tween_property(kit.airlock,"position:y",5.4,.45)
			sound_at("airlock",Vector3(.1,1.45,0),-6.)
		"solo_exit":
			solo_escape=true;polish.kick(.3);polish.punch(-4.)
			sound_at("airlock",SOLO_HATCH,-6.)
			if kit.solo_hatch:create_tween().tween_property(kit.solo_hatch,"position:y",kit.solo_hatch.position.y+2.05,.40)
			var solo_tw:=create_tween()
			solo_tw.tween_interval(.5)
			solo_tw.tween_callback(func()->void:
				if solo_escape and retry<=0. and not finished:finish_expedition(true))
		"vault_oil":
			oil=minf(100.,oil+20.);kit.vault_can.hide();say(R18n.pick("已收起备用灯油","Took reserve oil"))
		"pump_valve":
			pump_balanced=true;oil=minf(100.,oil+20.)
			if released:checkpoint_oil=minf(100.,checkpoint_oil+20.)
			if kit.pump_wheel:create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(kit.pump_wheel,"rotation:x",TAU,1.05)
			sound_at("lever",Vector3(39.2,1.10,3.1),-10.,14.);sound_at("chain",Vector3(40.75,2.2,3.1),-14.,14.)
			polish.kick(.18);contracts.award("pump_valve")
			toast(R18n.pick("配重泵已稳压 · 回收副箱灯油 +20%。","Counterweight balanced · +20% auxiliary oil recovered."))
		"stele1":read_stele("sound")
		"stele2":read_stele("light")
		"hale":talk_to_hale()
		"throw":
			equipped=false;polish.kick(.14);polish.punch(-2.);distraction=12.
			hunter.throw_from(eye.global_position,-eye.global_basis.z)
			if contracts.b_pardon():
				toast(R18n.pick("井底的脚步声远了。","Shaft footsteps draw back."))
				show_line("pardon",R18n.pick("脚步声远了。趁现在，轻点走。","Steps faded. Go quietly now."))
	update_target()
func use_relay(port:int)->void:
	if service_signal.pending():return
	if service_signal.heard and port==service_signal.target():
		service_signal.open=true
		create_tween().tween_property(kit.clock_shutter,"position:y",Relay.HATCH.y+.54,.40)
		sound_at("lever",Relay.HATCH,-16.,6.)
		set_relay_lamp(2,true)
		toast(R18n.pick("中央柜门已打开。","Center locker unlocked."))
		return
	if not service_signal.on_felt(walker.position,port):
		toast(R18n.pick("毡垫能压住脚音。","Felt dampens footsteps."))
		return
	set_relay_lamp(0,false);set_relay_lamp(1,false)
	service_signal.strike(port)
	sound_at("relay_tap",Relay.PORTS[port],-14.,6.)
	toast(R18n.pick("等一等，听回声……","Wait—listen for the reply..."))
func set_relay_lamp(id:int,active:bool)->void:
	var mat:Material=kit.relay_lamps[id].material_override
	var col:=Color("94ffd0") if active else Color("ffd580")
	var gain:=1.65 if active else .18
	if mat is ShaderMaterial:
		mat.set_shader_parameter("pigment",col)
		mat.set_shader_parameter("emission_gain",gain)
	elif mat is StandardMaterial3D:
		mat.emission=col;mat.emission_energy_multiplier=gain
func update_service_signal(dt:float)->void:
	var speed:=Vector2(walker.velocity.x,walker.velocity.z).length()
	var event:=service_signal.advance(dt,walker.position,speed)
	if event.is_empty():return
	var target:=service_signal.target()
	var clear:=event in ["pulse","answer"]
	sound_at("relay_answer",Relay.PORTS[target],-8. if clear else -34.,8.)
	if event=="answer":
		set_relay_lamp(target,true)
		toast(R18n.pick("%s传来两声敲击。"%("西侧" if target==0 else "东侧"),"Two taps echoed from the %s bay."%("west" if target==0 else "east")))
	elif event=="masked":toast(R18n.pick("敲击的回声被脚步盖住了。","Footsteps drowned out the relay echo."))
func relay_hint()->String:
	if service_signal.pending():return R18n.pick("聆听回声……","Listening for echo...")
	if service_signal.heard and relay_focus==service_signal.target():return R18n.pick("[E] 扳动柜闩","[E] Unlatch Locker")
	if service_signal.on_felt(walker.position,relay_focus):return R18n.pick("[E] 敲击","[E] Strike Signal")
	return R18n.pick("站上毡垫聆听","Step onto the felt to listen")
func finish_expedition(solo:=false)->void:
	if finished:return
	Teammate.cancel_pointing()
	if manual.visible:toggle_book()
	finished=true;_release_mouse()
	if solo:
		var solo_ending:Tween=polish.finish(R18n.pick("孤 身 撤 离","SOLO EVACUATION"),_with_hale_name(R18n.pick("备用源核已送回稳压室 · 气密滑门在身后合拢 · Hale 的提灯仍停在井区深处","Spare core returned to Stabilizer · The slide sealed behind you · Hale's lantern still burns inside the caisson")))
		solo_ending.finished.connect(func():returned.emit())
	else:
		var ending:Tween=polish.finish(R18n.pick("撤 离 成 功","EXPEDITION COMPLETE"),_with_hale_name(R18n.pick("傅科摆重新锚定 · 实证批注已永久刻入《外勤手册》 · 与 Hale 并肩归返","Foucault pendulum stabilized · Field annotations archived permanently · Returned alive with Hale")))
		# The host removes this scene on return. Give the fade and title time to play first.
		ending.finished.connect(func():returned.emit())
	captions.hide();caption_toast.hide();prompt.hide();siren.stop();hunter.stop_audio()
func begin_hale_return()->void:
	if not (holding or posting):
		# The south bypass also rejoins the evacuation route: Hale waits by the west entrance.
		if archive.beat in [archive.Beat.WINDOW,archive.Beat.WITHDRAW,archive.Beat.DOOR,archive.Beat.WAIT,archive.Beat.PEEK]:
			archive.facts.decide("hale_recall",true,"return via the B2 bank and B1")
			# Rejoin from the B2 bank via B1, rather than cutting through archive walls.
			hale_return_path=PackedVector3Array([Vector3(26.28,0.,8.5),Vector3(26.28,0.,4.93),Vector3(31.,0.,4.93),Vector3(31.,0.,0.),Vector3(2.4,0.,0.),HALE_WAIT])
		elif hale.position.x>46.:
			hale_return_path=PackedVector3Array([Vector3(48.3,0.,10.1),Vector3(38.7,0.,10.1),Vector3(38.7,0.,0.),Vector3(2.4,0.,0.),HALE_WAIT])
		return
	var traversed:=watch_route.size() if holding else watch_route.size()-command_path.size()
	hale_return_path.clear()
	for i in range(traversed-1,-1,-1):hale_return_path.append(watch_route[i])
	for point in [Vector3(48.3,0.,10.1),Vector3(38.7,0.,10.1),Vector3(38.7,0.,0.),Vector3(34.,0.,0.),Vector3(2.4,0.,0.),HALE_WAIT]:hale_return_path.append(point)
	holding=false;posting=false;command_path.clear();trail.clear()
## Hale's own beats are driving him: the archive demonstration, a gate try, a return or the shortcut.
func archive_busy()->bool:
	return archive.beat!=archive.Beat.FOLLOW and archive.beat!=archive.Beat.DONE
func hale_busy()->bool:
	return not hale_return_path.is_empty() or shortcut_used or hale_gate_attempt or archive_busy()
## He follows only on the walkways; past the bridgehead he waits for you.
func follow_reach()->bool:
	return not (released and walker.position.x>50.)
func hale_ready_for_north()->bool:
	return released and not collected and not (posting or holding) and not hale_busy() \
		and archive.beat==archive.Beat.DONE and hale.position.distance_to(walker.position)<=6.

## Hale's HUD group offers only orders that can actually be carried out right now, so every
## choice changes what Hale does.
func order_options()->Array:
	var items:Array=[]
	if focus()=="gate" and not released and not hale_busy() and not (posting or holding) and hale.position.distance_to(walker.position)<10.:
		items.append({"id":"try_gate","title":_with_hale_name(R18n.pick("让 Hale 试闸","Ask Hale to Try the Gate")),"hint":R18n.pick("请他用全身力气试拉铁闸。","Have him put his weight on the gate.")})
	if posting or holding:
		items.append({"id":"north","title":_with_hale_name(R18n.pick("召回 Hale","Recall Hale")),"hint":R18n.pick("他会沿原路下梯，回到你身后。","He comes back down the stair the way he went up.")})
	elif hale_ready_for_north():
		items.append({"id":"north","title":R18n.pick("去北窗盯桥","Post at North Window"),"hint":R18n.pick("他从北窗盯住桥面，你可以熄灯快步通过；他上梯的铁网声会引动井底。","He holds the span from the north window so you can douse your lamp and cross; his iron-stair steps draw the shaft.")})
	if follow_reach() and not hale_busy() and not (posting or holding):
		if hale_hold:
			items.append({"id":"trail","title":R18n.pick("跟紧我","Stay Close"),"hint":R18n.pick("他沿你走过的路跟上来。","He catches up along the way you walked.")})
		else:
			items.append({"id":"hold","title":R18n.pick("原地待命","Hold Here"),"hint":R18n.pick("请他在这里等你。","Have him wait here for you.")})
		if hale_quiet:
			items.append({"id":"quiet_pace","title":R18n.pick("恢复步速","Normal Pace"),"hint":R18n.pick("恢复正常步行速度跟进。","Resume normal walking speed.")})
		else:
			items.append({"id":"quiet_pace","title":R18n.pick("压低脚步","Quiet Steps"),"hint":R18n.pick("遵守同声律，放轻脚步避免惊动井底。","Tread lightly to avoid overlapping footsteps.")})
		if released:
			if hale_lamp_off:
				items.append({"id":"lamp_toggle","title":R18n.pick("让他亮灯","Raise Lantern"),"hint":R18n.pick("请他重新点亮提灯照亮后方。","Have him raise his lantern to light the rear.")})
			else:
				items.append({"id":"lamp_toggle","title":R18n.pick("让他熄灯","Douse Lantern"),"hint":R18n.pick("遵守独灯律，由你来掌灯。","Observe Single-Lamp Rule—you carry the light.")})
	if hale_in_earshot() or contracts.trust>=2:
		items.append({"id":"advise","title":R18n.pick("察看周围","Check Surroundings"),"hint":R18n.pick("请他听声辨位并汇报当前风险。","Ask what he hears, sees, or warns about.")})
	if hale.position.distance_to(walker.position)<5.5 and not hale_busy():
		items.append({"id":"check_in","title":_with_hale_name(R18n.pick("简短交谈","Talk to Hale")),"hint":_with_hale_name(R18n.pick("与 Hale 核对眼下处境。","Check in with Hale about the situation."))})
	return items

## The order the prompt promises for what you aim at (Hale, the gate, the north window).
func quick_order_id()->String:
	match focus():
		"hale":return "trail" if hale_hold else "hold"
		"gate":return "try_gate"
		"north":return "north"
	return ""

## TeammateInteractable provider: Hale's live orders as HUD hotspots. The aimed-at order leads
## (gate: try it, north window: post / recall), so Q then E carries it out; looking straight at
## Hale, E stays "Talk" and his hold / follow order comes second.
func teammate_orders()->Array:
	if finished or retry>0 or manual.visible or mode>=0:return []
	var items:=order_options()
	var lead:Array=["check_in",quick_order_id()] if focus()=="hale" else [quick_order_id()]
	for want in lead.duplicate():
		if items.any(func(it):return it.id==want):continue
		lead.erase(want)
	for k in range(lead.size()-1,-1,-1):
		for i in items.size():
			if items[i].id==lead[k]:
				items.push_front(items.pop_at(i));break
	var out:Array=[]
	for it in items:
		var part:String=ORDER_PART.get(it.id,"body")
		if it.id=="north" and (posting or holding):part="shoulder"
		out.append({"id":it.id,"verb_zh":it.title,"verb_en":it.title,"hint":it.hint,"part":part,"urgent":false,"needs_point":false})
	return out

## TeammateInteractable provider: a picked hotspot runs the order.
func on_teammate_order(id:String,_ctx:Dictionary)->void:
	if retry>0 or finished:return
	pick_order(id)
	update_target()

## Q called Hale up and his group is still summoned.
func _hale_called()->bool:
	return is_instance_valid(hale_ix) and hale_ix.summoned() and Teammate._now()-_hale_called_ms<Teammate.SUMMON_SECONDS

func _on_teammate_called(mate:Node)->void:
	if mate==hale_ix:_hale_called_ms=Teammate._now()
	if mate==null:
		if mode<0:say(_with_hale_name(R18n.pick("Hale 腾不出手：%s","Hale can't take an order: %s")%hale_order_text()))
		return
	# Start on the first (aimed-at) order.
	if is_instance_valid(dual_ui):dual_ui.set_cplus_index(0)

## True while the shared HUD's selection is a teammate group (Hale's orders or his pointing).
func _hud_on_teammate()->bool:
	if not is_instance_valid(runtime) or not is_instance_valid(dual_ui) or not dual_ui.is_selected_active():return false
	var snap:Dictionary=dual_ui.get_state_snapshot()
	var sel:=str(snap.get("cplus_focus_group","")) if str(snap.get("mode",""))=="cplus" else str(snap.get("detroit_focus_id",""))
	for g in runtime.interactions.last_groups():
		if not bool(g.get("teammate",false)):continue
		var gid:=str(g.get("id",""))
		if sel==gid or sel.begins_with(gid+"."):return true
	return false

## E and the mouse wheel always reach Hale's selected group. Number keys pick his orders only
## while he is called up with Q: otherwise 1 stays the handbook shortcut, even standing by him.
func _hud_key(ev:InputEvent,key:int)->bool:
	if key==KEY_E or ev.is_action_pressed("expedition_use"):return true
	if key in [KEY_1,KEY_2,KEY_3,KEY_4]:return _hale_called()
	return ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]

func pick_order(id:String)->void:
	audit_action.emit("order",id)
	if id in ["try_gate","north","trail","hold"]:hale_gate_guide=0
	if id in ["north","trail","hold"]:hale_gate_attempt=false
	match id:
		"try_gate":
			if hale_gate_attempt:return
			hale_hold=false;hale_gate_attempt=true;hale_gate_effort=HALE_GATE_DURATION
			hale_gate_target=kit.gate_spots[0 if walker.position.z>=0. else 1].global_position
		"north":
			if posting or holding:
				# Back down the way he climbed, then onto your trail: never through the shaft wall.
				var traversed:=watch_route.size() if holding else watch_route.size()-command_path.size()
				hale_return_path.clear()
				for i in range(traversed-1,-1,-1):hale_return_path.append(watch_route[i])
				posting=false;holding=false;north_pause=0.;command_path.clear()
				say(_with_hale_name(R18n.pick("已召回 Hale，他沿原路下梯。","Hale recalled. He's coming back down the stair.")))
				return
			var hale_available:=hale_ready_for_north()
			if not archive.facts.decide("north_order",hale_available,"Hale reached the shaft" if hale_available else "Hale has not reached the shaft"):
				say(_with_hale_name(R18n.pick("Hale 还没跟到桥头。","Hale hasn't reached the bridgehead yet.")));return
			hale_hold=false;posting=true;north_pause=maxf(.25,.55-.12*contracts.trust);command_path=kit.stair_path.duplicate()
			command_path.insert(0,kit.west_stair_entry())
			for i in 19:command_path.append(kit.polar(12.45,PI+(PI*.5)*i/19.,4.8))
			command_path.append(kit.north_spot.global_position)
			watch_route=command_path.duplicate()
			captions.post("north_order",R18n.pick("我","Me"),R18n.pick("上二层北窗盯死桥面，我熄灯冲过去。档案翼里你亲眼见过，单道视线就能锁稳琥珀。","Take the north window and lock the span—I'll douse my lamp and run. You saw it in the archive: one gaze holds it solid.")
				if archive.facts.evaluate("hale_comparison") else R18n.pick("上二层北窗盯住桥面，别移眼。我过桥时不低头看。","Take the north window and keep eyes on the span. I won't look down while crossing."))
		"trail":
			holding=false;posting=false;command_path.clear()
			hale_hold=false;say(_with_hale_name(R18n.pick("Hale 跟上来了。","Hale falls in behind you.")))
		"hold":
			# The trail keeps recording, so he can follow your exact route when called.
			hale_hold=true;holding=false;posting=false;command_path.clear()
			say(_with_hale_name(R18n.pick("Hale 留在原地等你。","Hale holds here for you.")))
		"quiet_pace":
			hale_quiet=not hale_quiet
			show_line("quiet_ack",R18n.pick("明白，我放轻脚步。","Got it—keeping my steps quiet.") if hale_quiet else R18n.pick("好，我跟上正常步速。","Alright, back to normal pace."))
		"lamp_toggle":
			hale_lamp_off=not hale_lamp_off
			show_line("lamp_ack",R18n.pick("我把灯压暗了，你来照路。","My lantern is doused—lead the light.") if hale_lamp_off else R18n.pick("提灯重新点亮了。","Lantern's back up."))
		"check_in":
			talk_to_hale()
		"advise":
			if not hale_in_earshot():
				say(_with_hale_name(R18n.pick("离 Hale 太远，听不清。","Too far from Hale to hear him.")));return
			var reply:=hale_hears_well()
			if reply.is_empty() and released and lamp_on and not hale_lamp_off:
				reply=R18n.pick("注意独灯律——咱俩的灯现在都亮着，最好熄一盏。","Watch the Single-Lamp Rule—both our lanterns are lit right now.")
			if reply.is_empty() and oil<28.:
				reply=R18n.pick("你的灯油快见底了，留意墙龛和补油阀。","Your oil is running low—check the niches or counterweight valve.")
			if contracts.a_state=="overlap" and archive.gaze!=Vector3.ZERO:reply=R18n.pick("我还盯着那块板。你那边怎么样？","Still holding eyes on that plate. How does it look on your side?")
			show_line("advise",reply if not reply.is_empty() else R18n.pick("暂时没有异常动静，我们可以继续推进。","All quiet for now—we can keep moving."))
## Scripted path (tests, recorders): the aimed order if any, else the most specific available.
func order()->void:
	var items:=order_options()
	if items.is_empty():return
	var aimed_id:=quick_order_id()
	for it in items:
		if it.id==aimed_id:pick_order(aimed_id);return
	for want in ["north","try_gate","trail","hold"]:
		for it in items:
			if it.id==want:pick_order(want);return
	pick_order(items[0].id)

## A stored hunt state is not an audible cue. The escape gallery has a separate mix.
func hale_hears_well()->String:
	if not released or not hale_in_earshot() or not hunter.voice.playing:return ""
	for pos:Vector3 in [walker.global_position,hale.global_position]:
		if pos.x<=46. or in_return_gallery(pos) or pos.distance_to(hunter.voice.global_position)>=hunter.voice.max_distance:return ""
	if hunter.voice.stream==sounds.scream:return R18n.pick("听见那一声了吗？就在井里。先别动。","Hear that cry? Down in the well. Hold still.")
	if hunter.voice.stream==sounds.rumble:return R18n.pick("嘘，下面响了一声。","Hush—something shifted down below.")
	return ""

func hale_report()->void:
	if trust_line_cd>0. or manual.visible or finished:return
	var line:=hale_hears_well()
	if line.is_empty():return
	trust_line_cd=5.2
	show_line("hale_read",line)

func stance_speed()->float:
	return SPEEDS[stance]

## Quiet beats everything: holding Ctrl at a sprint drops to 1.55 m/s in one
## tick, which is what makes the contract-B tally a real decision.
func update_stance(dt:float)->void:
	var quiet:=Input.is_physical_key_pressed(KEY_CTRL) or Input.is_action_pressed("expedition_quiet")
	stance=ST_QUIET if quiet else ST_RUN if running else ST_WALK
	stance_blend=lerpf(stance_blend,float(stance),1.-exp(-9.*dt))
	aim=lerpf(aim,1. if aiming else 0.,1.-exp(-11.*dt))

## Landings absorb into the lens and stop the stride, so a drop never plays a
## footstep on the same frame it touches down.
func _surface_underfoot()->String:
	for i in walker.get_slide_collision_count():
		var contact:=walker.get_slide_collision(i)
		if contact.get_normal().y<.7:continue
		var surface:=str(contact.get_collider().get_parent().name)
		if "SouthServiceWalk" in surface or "Span" in surface or "InspectionDeck" in surface or "ServiceIncline" in surface or contact.get_collider().is_in_group("expedition_iron_tread"):return "iron"
		elif "Plate" in surface:return "wood"
	return "stone"

func landing_check(was_grounded:bool)->void:
	var grounded:=walker.is_on_floor()
	if was_grounded and not grounded:air_peak=walker.velocity.y
	if grounded:
		if not was_grounded and last_vy<-Feel.LAND_MIN_SPEED:
			land_dip=Feel.landing_dip(last_vy)
			stride=0.
			polish.on_land(last_vy)
			var kind:=_surface_underfoot()
			var muffled:=service_signal.on_felt(walker.position,0) or service_signal.on_felt(walker.position,1)
			foot.stream=sounds.quiet if speed_quiet() or muffled else sounds[kind]
			foot.pitch_scale=randf_range(.84,.94)
			foot.volume_db=-32. if muffled else (-25. if speed_quiet() else clampf(-20.+(-last_vy-3.)*1.2,-20.,-13.))
			foot.play()
		air_peak=0.
	last_vy=walker.velocity.y

func _process(dt:float)->void:
	if look_pending==Vector2.ZERO:return
	if finished or mode>=0 or Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:look_pending=Vector2.ZERO;return
	var step:=Stage.look_step(look_pending,dt);look_pending-=step
	walker.rotate_y(step.x);eye.rotation.x=clampf(eye.rotation.x+step.y,-1.48,1.48)

func _physics_process(dt:float)->void:
	if finished:
		for track in [ambient_bed,shaft_bed,score]:
			track.volume_db=move_toward(track.volume_db,-72.,46.*dt)
			if track.volume_db<=-72. and track.playing:track.stop()
		return
	if manual.visible:return
	prompt.visible=mode<0;captions.visible=mode<0
	review_hud.visible=mode>=0
	if mode>=0 and detail_view>=0:review_hud.text="EYE HEIGHT   /   %s     F6  next sightline    F4  leave"%["B2 · OBSERVATION WINDOW","B5 · MASTER RELEASE","C1 · GAZE SPAN"][detail_view];return
	if mode>=0:review_hud.text="SECTION PLATE  %s    /    F4  next view   /   F5  shell or cutaway   /   F6  eye height"%["A · IMMERSION ARCADE","B · ARCHIVE WING","C · SOURCE CAISSON"][mode];return
	if mcp_controls:
		var turn:=Input.get_vector("expedition_look_left","expedition_look_right","expedition_look_up","expedition_look_down")
		walker.rotate_y(-turn.x*dt*1.8);eye.rotation.x=clampf(eye.rotation.x-turn.y*dt*1.8,-1.48,1.48)
	run_time+=dt
	stomp_cool=maxf(0.,stomp_cool-dt)
	var axis:=Input.get_vector("move_left","move_right","move_up","move_down");var dir:=walker.basis*Vector3(axis.x,0,axis.y)
	update_stance(dt)
	var speed:=stance_speed()
	if retry>0:
		retry-=dt;if retry<=0:reset_at_checkpoint()
	else:
		var current:=Vector2(walker.velocity.x,walker.velocity.z);var wish:=Vector2(dir.x,dir.z)*speed
		# Three gear steps with a soft start, a hard reversal and a short glide-to-stop.
		# Air control keeps a fifth of the ground authority so jumps commit to their arc.
		var grounded:=walker.is_on_floor()
		var planar:=Feel.step_planar_velocity(current,wish,dt,grounded,ACCEL_GROUND,ACCEL_TURN,ACCEL_STOP,AIR_CONTROL,stance==ST_QUIET)
		walker.velocity.x=planar.x;walker.velocity.z=planar.y
		# Jump: one buffered press, a 120 ms coyote window and a short apex hang.
		jump_buffer=maxf(0.,jump_buffer-dt);coyote=maxf(0.,coyote-dt)
		if grounded:coyote=COYOTE
		if jump_buffer>0. and (grounded or coyote>0.):
			audit_action.emit("confirmed","起跳")
			walker.velocity.y=JUMP_SPEED;jump_buffer=0.;coyote=0.
			polish.kick(.10);sound_at("quiet",walker.position,-30.,8.)
		# Rising gravity is lighter than the fall so a short hop clears a 0.19 m riser and lands fast.
		walker.velocity.y-=GRAVITY_RISE*dt if walker.velocity.y>0. else GRAVITY_FALL*dt
		# Low tread risers: lift only on a grounded horizontal obstruction and verify clearance.
		var step:=dir*speed*dt
		if grounded and step.length_squared()>.00001 and walker.test_move(walker.transform,step) and not walker.test_move(walker.transform,Vector3.UP*STEP_HEIGHT):
			var up:=walker.transform;up.origin.y+=STEP_HEIGHT
			if not walker.test_move(up,step):walker.position.y+=STEP_HEIGHT
		walker.move_and_slide()
		landing_check(grounded)
		walking_feedback(dt);update_service_signal(dt)
		update_return_route(walker.position)
		if exit_open and walker.position.x<kit.AIRLOCK_DEPTH:exit_requested=true
		if not solo_escape and exit_requested and walker.position.x<kit.AIRLOCK_DEPTH and hale.position.x< -1.85 and hale_return_path.is_empty() and not captions.entries.has("Hale"):
			finish_expedition();return
		var prior:=hale.position;advance_hale(dt);animate_hale(prior,dt);rules(dt)
	msg_time-=dt;distraction=maxf(0,distraction-dt)
	captions.advance(dt)
	toast_time-=dt;caption_toast.visible=toast_time>0. and mode<0
	update_north_signal()
	update_lantern(dt)
	update_soundscape(dt)
	if evidence_thought_delay>0.:
		evidence_thought_delay-=dt
		if evidence_thought_delay<=0.:thought("thought",_with_hale_name(R18n.pick("确认了：单人凝视锁稳，双人同视会崩。写进手册，Hale 才会信。","Confirmed: lone gaze locks it, dual gaze breaks it. Logging this in the manual so Hale sees it.")))
	update_target()
	hud.modulate=Color.WHITE
	var hints:={"gate":R18n.t("prompt.gate_busy") if hale_gate_attempt else R18n.t("prompt.gate"),"note":R18n.t("prompt.note"),"loot":R18n.t("prompt.loot"),"clock":R18n.t("prompt.clock"),"clock_locked":R18n.t("prompt.clock_locked"),"lever":R18n.t("prompt.lever"),"core":R18n.t("prompt.core"),"return":R18n.t("prompt.return"),"exit":R18n.t("prompt.exit"),"north":R18n.t("prompt.north_recall") if holding or posting else (R18n.t("prompt.north_post") if hale_ready_for_north() else R18n.t("prompt.north_wait")),"throw":R18n.t("prompt.throw"),"hale":R18n.t("prompt.hale",[R18n.t("prompt.hale_hold") if not hale_hold else R18n.t("prompt.hale_follow")]),"solo_exit":R18n.t("prompt.solo_exit"),"stele1":R18n.t("prompt.stele1"),"stele2":R18n.t("prompt.stele2")}
	hints["maintenance_lift"]=R18n.t("prompt.maint_lift")
	hints["maintenance_oil"]=R18n.t("prompt.maint_oil")
	hints["vault_oil"]=R18n.t("prompt.vault_oil")
	hints["niche_oil"]=R18n.t("prompt.niche_oil")
	hints["pump_valve"]=R18n.t("prompt.pump_valve")
	var seen:=focus();polish.focus_id=seen
	var hint:=relay_hint() if seen=="relay" else str(hints.get(seen,""))
	# Two lines, never one replacing the other: the action line stays pinned to
	# the reticle while the notice line reports state changes underneath it.
	prompt.text=_with_hale_name(hint)
	prompt.modulate.a=0.0 if is_instance_valid(dual_ui) else 1.0
	prompt_notice.visible=mode<0 and not manual.visible
	prompt_notice.text=notice if msg_time>0. else ""
	prompt.offset_top=23 if hint!="" or msg_time>0. else 10
	_sync_expedition_dual_ui(seen, hints)
func in_return_gallery(p:Vector3)->bool:
	return return_started and (p.x>75.55 or p.z>25.15 or (absf(p.x-kit.RETURN_WEST)<1.45 and p.z>=kit.RETURN_GATE_Z-.2))

func update_return_route(p:Vector3)->void:
	if shortcut_open and p.x>75.60 and p.y>4.48 and absf(p.z-12.45)<1.0:
		if not return_started:
			hunter.stop_audio();siren.stop();gallery_tail=0.
			gallery_bell.volume_db=-22.;gallery_bell.play()
			gallery_impact.volume_db=-22.;gallery_impact.play()
		return_started=true
	if not return_started or absf(p.x-kit.RETURN_WEST)>1.18 or p.y>.60:return
	if not return_gate_open and p.z>kit.RETURN_GATE_Z and p.z<14.5:
		return_gate_open=true
		var gate:Node3D=kit.return_exit_gate
		create_tween().tween_property(gate,"position:y",2.74,.62).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		sound_at("chain",gate.position+Vector3.UP*1.6,-17.,12.)
	if return_gate_open and p.z<kit.RETURN_GATE_Z-.12:shortcut_used=true

func update_soundscape(dt:float)->void:
	if return_started:
		gallery_tail+=dt
		var fadeout:=1. if shortcut_used else smoothstep(.55,6.4,gallery_tail)
		var tail_gain:=linear_to_db(maxf(.002,pow(1.-fadeout,1.55)))
		gallery_bell.volume_db=-19.+tail_gain
		gallery_impact.volume_db=-20.+tail_gain
		if fadeout>=1.:
			gallery_bell.stop();gallery_impact.stop()
	var p:=walker.position
	var shaft:=released and p.x>46.2 and not in_return_gallery(p)
	shaft_mix=move_toward(shaft_mix,1. if shaft else 0.,dt*.72)
	ambient_bed.volume_db=linear_to_db(lerpf(.056,.029,shaft_mix))
	shaft_bed.volume_db=linear_to_db(maxf(.00032,shaft_mix*.080))
	if shaft and not score.playing:score.play()
	elif not shaft and shaft_mix<=0. and score.playing:score.stop()
	score.volume_db=linear_to_db(maxf(.00032,shaft_mix*(.041 if collected else .025)))

func update_lantern(dt:float)->void:
	_update_archive_essence(dt)
	var p:=walker.position
	var dark:=in_b4(p)
	darkroom_mix=move_toward(darkroom_mix,1. if dark else 0.,dt*4.)
	var env:Environment=get_world_3d().environment
	var atmo:=RenderProfile.atmosphere_for(region if region!="" else "arcade",darkroom_mix)
	var grade_k:=Feel.exp_damp(3.2,dt)
	env.ambient_light_energy=lerpf(env.ambient_light_energy,float(atmo.ambient),grade_k)
	env.fog_light_color=env.fog_light_color.lerp(atmo.fog_color,grade_k)
	env.fog_density=lerpf(env.fog_density,float(atmo.fog_density),grade_k)
	env.sdfgi_energy=lerpf(.90,.48,darkroom_mix)
	var fuel:=sqrt(oil/100.)
	var low_oil:=clampf(1.-oil/28.,0.,1.)
	var flicker:=1.+(.045+.055*low_oil)*sin(phase*15.7)+(.026+.034*low_oil)*sin(phase*27.3)
	lantern.light_color=Color("ffd09b").lerp(Color("ff7e3d"),low_oil*.75)
	if not lamp_on:lantern.light_energy=0.
	else:lantern.light_energy=(1.18+.54*darkroom_mix)*fuel*flicker
	lantern.omni_range=lerpf(1.45,6.9,fuel)
	var dyaw:=wrapf(walker.rotation.y-_lamp_prev_yaw,-PI,PI)
	var dpitch:=eye.rotation.x-_lamp_prev_pitch
	_lamp_prev_yaw=walker.rotation.y;_lamp_prev_pitch=eye.rotation.x
	var local_v:=walker.basis.inverse()*Vector3(walker.velocity.x,0.,walker.velocity.z)
	var target_sway:=Vector2(clampf(-dyaw*.28-local_v.x*.008,-.055,.055),clampf(-dpitch*.22-walker.velocity.y*.006,-.045,.045))
	_lamp_sway=_lamp_sway.lerp(target_sway,Feel.exp_damp(10.,dt))
	var aim_tuck:=Vector3(-.055,.028,.04)*aim
	player_lamp.position=Vector3(.34+.020*sin(TAU*stride)+_lamp_sway.x,-.42+.019*cos(TAU*stride)+_lamp_sway.y-polish.land_dip*.45,-.25)+aim_tuck
	player_lamp.rotation=Vector3(_lamp_sway.y*1.4,0.,-_lamp_sway.x*2.0)
	hale_prop.visible=released
	if released and hale_hand>=0:
		var grip:=hale.to_local(hale_rig.to_global(hale_rig.get_bone_global_pose(hale_hand).origin))
		hale_prop.position=grip+Vector3(0,-.14,.032)
	if posting or holding:hale_lamp_off=false
	hale_lantern.light_energy=0. if hale_lamp_off else (1.22 if posting else .48)*flicker
func update_target()->void:
	var goal:=R18n.t("goal.arcade")
	if exit_requested:goal=R18n.t("goal.enter_hall")
	elif shortcut_used:goal=R18n.t("goal.return_hall")
	elif return_started:goal=R18n.t("goal.return_gallery")
	elif collected:goal=R18n.t("goal.evacuate")
	elif holding:goal=R18n.t("goal.bridge_go")
	elif posting:goal=R18n.t("goal.hale_think") if north_pause>0. else R18n.t("goal.hale_north")
	elif released:goal=R18n.t("goal.enter_shaft")
	elif archive.in_trial(walker.position) and walker.position.z<13.65:
		goal=R18n.t("goal.trial_cross") if demo_locked else R18n.t("goal.trial_lock")
	elif learned or equipped or walker.position.x>27.8 and walker.position.z>9.:
		goal=R18n.t("goal.control_room")
	elif archive.in_window(walker.position) and not archive.paired:
		goal=R18n.t("goal.window_opt")
	elif tutorial_room or archive.paired:goal=R18n.t("goal.through_b3")
	elif cues.has("gate"):goal=R18n.t("goal.archive_door")
	hud.text=R18n.t("hud.step_prefix",[_with_hale_name(goal)])
var iron_footfall:=false
func walking_feedback(dt:float)->void:
	iron_footfall=false
	var distance:=Vector2(walker.get_position_delta().x,walker.get_position_delta().z).length()
	if walker.is_on_floor() and distance>.001:
		stride+=distance/Feel.stride_for_stance(stance)
		if stride>=1.:
			stride=fmod(stride,1.);var kind:=_surface_underfoot()
			iron_footfall=kind=="iron"
			var muffled:=service_signal.on_felt(walker.position,0) or service_signal.on_felt(walker.position,1)
			var quiet_now:=speed_quiet()
			foot.stream=sounds.quiet if quiet_now or muffled else sounds[kind]
			var pitch_bias:=-.05 if quiet_now else (.04 if running else 0.)
			foot.pitch_scale=randf_range(.94,1.06)+pitch_bias
			var iron_boost:=1.8 if (kind=="iron" and not quiet_now and not muffled) else 0.
			foot.volume_db=(-34. if muffled else -27. if quiet_now else (-17. if running else -21.))+iron_boost;foot.play()

func speed_quiet()->bool:return Input.is_physical_key_pressed(KEY_CTRL) or Input.is_action_pressed("expedition_quiet")
func setup_hale_animation()->void:
	var ca := hale.get_meta("character_animator", null) as CharacterAnimator
	if ca != null:
		ca.activate()
func animate_hale(prior:Vector3,dt:float)->void:
	var d:=hale.position-prior;d.y=0;var speed:=d.length()/maxf(dt,.00001)
	hale_speed=lerpf(hale_speed,speed,1.-exp(-10.*dt))
	var pushing:=hale_gate_attempt and hale.position.distance_to(hale_gate_target)<.025
	var ca := hale.get_meta("character_animator", null) as CharacterAnimator
	if ca != null:
		ca.drive_locomotion(0.0 if pushing else hale_speed, dt)
		if pushing:
			ca.set_pose(&"gate_effort")
		elif archive.pose != &"":
			ca.set_pose(archive.pose)
		else:
			ca.clear_pose()
		if archive.gaze != Vector3.ZERO:
			ca.set_look_target(archive.gaze)
		elif hale_speed < 0.25 and is_instance_valid(walker) and hale.position.distance_to(walker.position) < 6.0:
			ca.set_look_target(walker.position + Vector3(0.0, 1.55, 0.0))
		else:
			ca.clear_look_target()
		hale_clip = ca.current_clip()
	var target_yaw:=hale.rotation.y
	if hale_face_motion and speed>HALE_FACE_SPEED and hale_speed>HALE_FACE_SPEED and not pushing and archive.pose==&"" and archive.gaze==Vector3.ZERO:
		target_yaw=atan2(d.x,d.z)
	var yaw_diff:=angle_difference(hale_yaw_before_step,target_yaw)
	hale.rotation.y=wrapf(hale_yaw_before_step+clampf(yaw_diff,-HALE_TURN_RATE*dt,HALE_TURN_RATE*dt),-PI,PI)
func line_once(id:String,text:String)->void:
	if cues.has(id):return
	# Only mark delivered when Hale is actually in earshot so rushing ahead
	# does not permanently swallow critical narrative cues.
	if not hale_in_earshot():return
	cues[id]=true
	show_line(id,text)
func hale_in_earshot()->bool:
	return hale.global_position.distance_squared_to(walker.global_position)<=64.

func show_line(id:String,text:String)->void:
	# Caption and voice cue share a local hearing range. Story cues still record normally.
	if not hale_in_earshot():return
	if id in Polish.CINEMATIC_LINES:polish.letterbox(captions.line_time(text)+.4)
	subtitle_id=id;captions.post(id,hale_display_name(),text.trim_prefix("Hale：").trim_prefix("霍铎：").trim_prefix("那人："),"Hale");play_ui("cue",-23.)
func announce_north_ready()->void:
	if hale_in_earshot():
		show_line("north_ready",R18n.pick("快过桥，别看脚下！北窗就位，桥面锁稳了。","Cross now, eyes off the deck! North window set, span is solid."))
		north_ready_signaled=true

func update_north_signal()->void:
	north_beacon.visible=holding
	if not holding:
		north_ready_signaled=false
		if caption_toast.text==NORTH_READY_NOTICE or caption_toast.text=="North window lamp is lit.":
			toast_time=0.;caption_toast.hide()
		return
	if north_ready_signaled:return
	var lamp:Vector3=north_beacon.global_position
	if not eye.is_position_in_frustum(lamp):return
	# Stone can hide the light; the north window's glazing transmits it.
	var ray:=PhysicsRayQueryParameters3D.create(eye.global_position,lamp,2)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return
	north_ready_signaled=true
	toast(R18n.pick(NORTH_READY_NOTICE,"North window lamp is lit."))

func confirm_gate_locked()->void:
	cues["gate"]=true
func advance_hale(dt:float)->void:
	hale_yaw_before_step=hale.rotation.y
	hale_face_motion=true
	# Your footsteps are recorded whatever Hale is doing, so any order can hand him a walkable route.
	if last_pos.distance_to(walker.position)>.23:
		trail.append(walker.position);last_pos=walker.position
		if trail.size()>720:trail.remove_at(0)
	var separation:=hale.position-walker.position
	separation.y=0.
	var gap:=separation.length()
	if gap>1.6:hale_yielded=false
	if not hale_return_path.is_empty() or shortcut_used or hale_gate_attempt or posting or holding or hale_hold or (released and walker.position.x>50.):
		reset_hale_pursuit()
	if shortcut_used or not hale_return_path.is_empty():hale_gate_guide=0
	if not hale_return_path.is_empty():
		var next:=hale_return_path[0]
		hale.position=hale.position.move_toward(next,dt*5.8)
		if hale.position.distance_to(next)<.03:hale_return_path.remove_at(0)
		return
	if shortcut_used and not reunited and walker.position.x<9. and hale.position.distance_to(walker.position)<7.:
		reunited=true;sound_at("hale_breath",hale.position+Vector3.UP*1.46,-29.,8.)
		show_line("reunion",R18n.pick("源核拿到了？快进锚定厅。我贴北廊盲区摸下来的，差点在楼梯口撞上。","Got the core? Into Anchor Hall, now. Hugged the north blind-piers—barely beat it to the stairs.") if left_north_window else R18n.pick("没事就好，快进锚定厅交差。警铃一响整面井壁都在震。","Glad you're alive—into Anchor Hall! Whole caisson shook when the alarm tripped."))
		return
	if shortcut_used and not hale_gate_attempt:
		var destination:=HALE_ENTER if exit_open and walker.position.x<.35 else HALE_WAIT
		if hale.position.distance_to(destination)>.02:
			hale.position=hale.position.move_toward(destination,dt*3.0)
		else:
			var delta:=walker.position-hale.position
			if delta.length()>1.05:hale.rotation.y=lerp_angle(hale.rotation.y,atan2(delta.x,delta.z),1.-exp(-8.*dt))
		return
	if hale_gate_attempt:
		if released or walker.position.x<31. or absf(walker.position.z)>2.:
			hale_gate_attempt=false
		else:
			if hale.position.distance_to(hale_gate_target)>.025:
				hale.position=hale.position.move_toward(hale_gate_target,dt*3.8)
			else:
				hale.rotation.y=lerp_angle(hale.rotation.y,PI*.5,1.-exp(-15.*dt))
				var before:=HALE_GATE_DURATION-hale_gate_effort
				hale_gate_effort-=dt
				for hit in [.36,.69]:
					if before<hit and before+dt>=hit:sound_at("gate",Vector3(35.97,1.24,hale_gate_target.z),-13.,12.)

				if hale_gate_effort<=0.:
					hale_gate_attempt=false;confirm_gate_locked()
					if walker.position.x>=33.2 and not hale_hold and not posting and not holding:
						show_line("hale_gate",R18n.pick("拉杆卡死了，走右侧绿漆门绕档案翼。里面落了机械插销，复位手柄在总控室。","Dead-bolted. Take the green door back there to the Archive Wing—master release is in Control."))
						hale_gate_guide=1
						cues["sealed_well"]=true
			return
	if archive.step(self,dt):
		hale_gate_guide=0
		reset_hale_pursuit()
		return
	if hale_gate_guide>0 and step_hale_gate_guide(dt):return
	if posting:
		if north_pause>0.:
			north_pause=maxf(0.,north_pause-dt)
			if north_pause==0.:show_line("post",R18n.pick("行，这次信你。我上北窗，亮灯你就迈步。","Alright, I'm with you. Taking the north window—cross when my lantern lights."))
			return
		if command_path.is_empty():
			posting=false;holding=true;hale.rotation.y=lerp_angle(hale.rotation.y,0.,1.-exp(-8.*dt))
			announce_north_ready()
			return
		var budget:=9.6*dt
		while budget>0. and not command_path.is_empty():
			var distance:=hale.position.distance_to(command_path[0])
			hale.position=hale.position.move_toward(command_path[0],budget);budget-=distance
			if budget>=0.:command_path.remove_at(0)
	elif holding:
		hale.rotation.y=lerp_angle(hale.rotation.y,0.,1.-exp(-6.*dt))
	else:
		# Q 的留守令：Hale 原地驻守并面向玩家；离得太远会自己归队。
		if hale_hold:
			if hale.position.distance_to(walker.position)>26.:
				hale_hold=false;show_line("hale_catchup",R18n.pick("等等我！——你走得太远了！","Wait for me! You've gone too far!"))
			else:
				var hold_face:=walker.position-hale.position
				if Vector2(hold_face.x,hold_face.z).length()>.45:
					hale.rotation.y=lerp_angle(hale.rotation.y,atan2(hold_face.x,hold_face.z),1.-exp(-6.*dt))
			return
		if released and walker.position.x>50.:return
		if gap>2.6:hale_chasing=true
		elif gap<1.6:hale_chasing=false
		# Keep the sampled route through doors and around corners, even when stopped.
		if last_pos.distance_to(walker.position)>.23:trail.append(walker.position);last_pos=walker.position
		if gap<.9 and not hale_yielded:
			hale_yielded=true
			var side:=Vector3(-separation.z,0.,separation.x).normalized() if gap>.001 else walker.basis.x
			for direction in [side,-side]:
				if hale_can_yield(direction):
					hale_yield_dir=direction;hale_yield_left=.65
					break
		if hale_yield_left>0.:
			var stride:=minf(hale_yield_left,dt*2.)
			hale.position+=hale_yield_dir*stride;hale_yield_left-=stride
			hale_face_motion=false
			return
		if not hale_chasing:return
		# Preserve the existing long-distance recovery and suppress facing on its teleport frame.
		if hale.position.distance_to(walker.position)>13.:
			hale_stuck+=dt
			if hale_stuck>6. and not trail.is_empty():
				hale.position=trail[0];hale_stuck=0.
				hale_face_motion=false
				show_line("stuck",R18n.pick("……这儿有点窄，我绕了一下。","...Tight squeeze. I went round."))
				return
		else:hale_stuck=0.
		rejoin_trail(dt)
		if not trail.is_empty():
			hale.position=hale.position.move_toward(trail[0],(2.35 if hale_quiet else 4.7)*dt)
			if hale.position.distance_to(trail[0])<.055:trail.remove_at(0)
## Skip trail points Hale no longer needs: jump ahead to the nearest one in clear sight, so
## after a hold, a recall or a scripted walk he takes the shortest walkable way back to you.
func rejoin_trail(dt:float)->void:
	hale_rejoin_wait-=dt
	if trail.size()<2 or hale_rejoin_wait>0.:return
	hale_rejoin_wait=.25
	var best:=0
	var best_d:=hale.position.distance_to(trail[0])
	for i in range(1,mini(trail.size(),240)):
		var d:=hale.position.distance_to(trail[i])
		if d<best_d-.5 and hale_sees(trail[i]):best=i;best_d=d
	if best>0:trail=trail.slice(best)
func hale_sees(point:Vector3)->bool:
	var space:=get_world_3d().direct_space_state
	var from:=hale.position+Vector3.UP*.72
	var ray:=PhysicsRayQueryParameters3D.create(from,point+Vector3.UP*.72,5,[walker.get_rid()])
	return space.intersect_ray(ray).is_empty()
func step_hale_gate_guide(dt:float)->bool:
	var p:=walker.position
	# Entering the archive, continuing down the hall, and explicit orders all
	# hand movement straight back to the existing follower.
	if released or posting or holding or hale_hold or p.x<32.05 or absf(p.z)>2.:
		hale_gate_guide=0
		return false
	reset_hale_pursuit()
	if last_pos.distance_to(p)>.23:trail.append(p);last_pos=p
	if hale_gate_guide<3:
		var target:=Vector3(33.2,0.,hale_gate_target.z) if hale_gate_guide==1 else HALE_ARCHIVE_LOOKOUT
		var step:=target-hale.position
		if step.length()>.03:
			# Plant the turn after the shove, then walk along the flank of the hall.
			var heading:=atan2(step.x,step.z)
			if absf(angle_difference(hale.rotation.y,heading))>.55:
				hale_face_motion=false;hale.rotation.y=heading
			else:hale.position=hale.position.move_toward(target,dt*2.55)
		else:
			hale_gate_guide+=1
			if hale_gate_guide==3:hale_gate_guide_wait=2.2
	else:
		var look:=p-hale.position
		if Vector2(look.x,look.z).length()>.45:hale.rotation.y=atan2(look.x,look.z)
		hale_gate_guide_wait-=dt
		if hale_gate_guide_wait<=0.:hale_gate_guide=0
	return true
func reset_hale_pursuit()->void:
	hale_chasing=false;hale_yield_left=0.;hale_stuck=0.
func hale_can_yield(direction:Vector3)->bool:
	var space:=get_world_3d().direct_space_state
	var chest:=hale.position+Vector3.UP*.72
	var clear:=PhysicsRayQueryParameters3D.create(chest,chest+direction*.90,5,[walker.get_rid()])
	if not space.intersect_ray(clear).is_empty():return false
	var foot:=hale.position+direction*.65
	var floor_ray:=PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.35,foot-Vector3.UP*.45,5,[walker.get_rid()])
	return not space.intersect_ray(floor_ray).is_empty()
func rules(dt:float)->void:
	var p:=walker.position
	pair_loud=false;both_lamp=false
	update_demo(p,dt)
	contract_hooks(p,dt)
	var hale_near:=hale.visible and p.distance_to(hale.position)<5.5
	var at_entry:=not released and not tutorial_room and p.x>=.3 and p.x<7. and absf(p.z)<1.9
	var at_gate:=not released and p.x>30. and p.x<36. and absf(p.z)<2.3
	var at_detour:=not released and p.x>28.2 and p.x<33.8 and p.z>4.4 and p.z<7.1
	var active_hale: String = captions.entries.get("Hale", {}).get("id", "")
	match active_hale:
		"start":
			if not (at_entry and hale_near):captions.remove_speaker("Hale")
		"sealed_well":
			if not (at_gate and hale_near):captions.remove_speaker("Hale")
		"collapse":
			if not (at_detour and hale_near):captions.remove_speaker("Hale")
		"rule_sound", "rule_light":
			if not hale_near:captions.remove_speaker("Hale")
	if hale_near and not captions.entries.has("Hale"):
		if at_entry and not cues.has("gate"):
			if hall_knows_gravity and not hall_pendulum_measured:
				line_once("start",R18n.pick("先沿主廊去试闸。前头隔离闸被人从里面反锁了，大厅那根傅科摆摆得不对劲，这地方的重力有问题，别耽搁。","Check the gate down the hall first. The isolating gate ahead is bolted from inside, and the hall's Foucault pendulum isn't swinging right—gravity's off in here, let's not dawdle."))
			elif hall_knows_gravity:
				line_once("start",R18n.pick("先沿主廊去试闸。前头隔离闸被人从里面反锁了，大厅那根傅科摆还在偏心慢摆，周期拖到八秒多。","Check the gate down the hall first. The isolating gate ahead is bolted from inside, and the hall's Foucault pendulum is still drifting slow past eight seconds."))
			else:
				line_once("start",R18n.pick("先沿主廊往前看看。前头有道铁闸被人从里面锁死了，先去试一下能不能推开。","Let's head down the main corridor first. There's an iron gate ahead bolted from the inside—let's see if it gives."))
		elif at_gate and cues.has("gate"):
			line_once("sealed_well",R18n.pick("推不开，先看右侧绿门。里面落了插销，得走档案翼绕过去。","Won't budge—check that green door on the right. Bolted inside; we'll bypass through the Archive Wing."))
		elif at_detour:
			line_once("collapse",R18n.pick("前面塌死了，穿档案翼绕去总控室。断梁是新的，像是昨夜落闸震塌的。","Blocked—cut through the Archive Wing to Control. Fresh splinters; probably came down when they slammed the gate."))
	if not released and not tutorial_room and p.x>30. and p.x<36. and absf(p.z)<2.3:
		halo.light_energy=2.3
	if lamp_on:oil=maxf(0.,oil-dt*.11)



	var radial:=Vector2(p.x-kit.CX,p.z-kit.CZ)
	# Give the caisson bed and west spiral a chance to catch a falling player.
	var fall_limit:float=kit.SHAFT_FLOOR_Y-.55 if radial.length_squared()<=kit.SHAFT_RECOVERY_RADIUS*kit.SHAFT_RECOVERY_RADIUS else -1.8
	if p.y<fall_limit:fail(R18n.pick("坠入深井","Fell into the shaft"));return
	var service:=radial.y>2.65 and radial.length()>12.35 and radial.length()<14.25 and absf(p.y)<.35
	var drain:float=float(genome.catwalk_oil_drain) if service else (float(genome.dark_oil_drain) if in_b4(p) else (float(genome.base_oil_drain) if lamp_on and p.x>2.0 else 0.))
	if drain>0.:oil=maxf(0.,oil-dt*drain)
	if lamp_on and oil<=0.:lamp_on=false
	var grace_lim:float=float(genome.catwalk_grace_sec)
	if service and oil<=0:
		catwalk_oil_grace+=dt
		if lamp_on:lamp_on=false;polish.kick(.18)
		notice=R18n.t("warn.catwalk_oil",[maxf(0.,grace_lim-catwalk_oil_grace)]);msg_time=.25
		if catwalk_oil_grace>=grace_lim:fail(R18n.pick("检修栈桥：灯油耗尽","Service catwalk: lamp oil exhausted"));return
	else:
		catwalk_oil_grace=0.
	if released and not collected and p.x>47.5 and hale.position.x<42.0 and not cues.has("solo_shaft_warn"):
		cues["solo_shaft_warn"]=true
		thought("solo_shaft_warn",_with_hale_name(R18n.pick("Hale 落在后面了。没北窗盯桥也没诱饵，单走主桥会被井底回声盯上。","Left Hale behind. Without north-window cover or a lure, solo-crossing will draw shaft sonar.")))
	if released and not collected and not cues.has("shaft_doubt") and p.x>47.2 and p.x<51.9 and aimed(Vector3(53.5,.08,10.1),8.,.90):
		cues["shaft_doubt"]=true
		thought("shaft_doubt",R18n.pick("前面就是琥珀桥，和 B3 试板同材质。底下十米有东西听声巡逻，压低动静。","Amber span ahead—same material as the B3 plate. Something blind is pacing ten meters below; keep quiet."))
	var on_bridge:=absf(p.x-61)<9 and absf(p.z-10.1)<1.8 and absf(p.y)<.5
	if on_bridge:
		var aim:=-eye.global_basis.z
		var hit:Variant=Plane(Vector3.UP,0).intersects_ray(eye.global_position,aim)
		var looking:=hit!=null and absf(hit.x-61)<9 and absf(hit.z-10.1)<1.8
		var eye_h:=hale.position+Vector3.UP*1.62
		var watching:=(holding or (posting and hale.position.y>=4.7)) and sees_span(eye_h)
		var watchers:=int(watching)+int(looking);hazard=hazard+1 if watchers!=1 else 0
		if not watching and distraction<=0.:solo_bridge_timer+=dt
		else:solo_bridge_timer=0.
		if hazard==1 or hazard==25:warning.play()
		if hazard>0:notice=R18n.pick("桥面泛红，开始摇晃","The span flushes red and shudders") if watchers==2 else R18n.pick("桥面在下沉","The span is sinking");msg_time=.2
		paint_bridge(Color("bf4335") if watchers==2 else Color("765337") if watchers==0 else Color("94b7be"),.30 if watchers else .13,dt)
		if hazard>=(40 if watchers==2 else 60):fail(R18n.pick("桥面过载","Span overloaded"))
	else:
		hazard=0;solo_bridge_timer=0.;paint_bridge(Color("94b7be") if holding else Color("a9824f"),.30 if holding else .19,dt)
	if released and not in_return_gallery(p):
		var grate:=posting and hale_speed>.35 and hale.position.y>1.
		metal_beat-=dt
		if grate and metal_beat<=0:metal_foot.play();metal_beat=.55
		var loud:=walker.is_on_floor() and Vector2(walker.velocity.x,walker.velocity.z).length()>2.35
		# 规则怪谈判定：同声律（两人同声 exposure×2）／独灯律（双灯 exposure×1.5 + 额外耗油）。
		if p.x>46.:
			var hale_noisy:=grate or (hale_speed>4.2 and hale.position.x>46. and hale.position.y<1.6)
			pair_loud=loud and hale_noisy
			both_lamp=lamp_on and hale_prop.visible and not posting and not holding and hale.position.x>46. and not in_return_gallery(hale.position) and absf(hale.position.y-p.y)<3.0
		var heat:=1.
		var direct_exp:=0.
		if pair_loud:
			heat*=2.
			if hale_near and not captions.entries.has("Hale"):line_once("rule_sound",R18n.pick("停一下！咱俩的脚步叠在一块儿了。","Hold still! Our footsteps just overlapped."))
		if both_lamp:
			heat*=1.5
			direct_exp+=dt*float(genome.both_lamp_exposure_rate)
			oil=maxf(0.,oil-dt*.35)
			if hale_near and not captions.entries.has("Hale"):line_once("rule_light",R18n.pick("按 R 熄灯，借我的光。两盏灯芯同时在爆响。","Press R to douse yours and share my light—both wicks are crackling."))
		var sonar_iv:float=float(genome.solo_bridge_sonar_interval)
		if on_bridge and sonar_iv>0. and solo_bridge_timer>=sonar_iv:
			solo_bridge_timer-=sonar_iv
			direct_exp+=float(genome.solo_bridge_sonar_exposure)
			polish.kick(.18);sound_at("rumble",Vector3(61.,-8.,10.1),-8.,36.)
			if not cues.has("solo_sonar"):
				cues["solo_sonar"]=true
				thought("solo_sonar",R18n.pick("井底回声扫过来了，别慢走！","Shaft sonar swept the span—don't crawl!"))
		var rage:=collected or contracts.b_remembered
		if hunter.step(dt,p,loud,grate,distraction,rage,sounds,heat,direct_exp,float(genome.hunter_rage_speed)):
			if contracts.b_remembered:fail(R18n.pick("违反契约B：它的呼唤已经记住了你的脚步","Contract B breached: the stalker knows your footsteps"))
			else:fail(R18n.pick("听觉猎手扑到了你身上","The auditory stalker caught you"))
		if hunter.bait_answered and distraction>0. and p.distance_to(hunter.voice.global_position)<hunter.voice.max_distance and not cues.has("bait_answer"):
			cues["bait_answer"]=true;polish.signal_bait()
		if collected:
			emergency.light_energy=.38+.34*(.5+.5*sin(phase*5.))
			if p.x>46. and not siren.playing:siren.play()
# Glass transmits gaze; the plate never occludes its own samples.
func current_region(p:Vector3)->String:
	if in_return_gallery(p) or p.x>75.:return "return"
	if p.x>46.2:return "underdeck" if (absf(p.z-10.1)>1.9 and p.y<-.3) else "shaft"
	if p.x>=36.0 and p.x<=41.4 and p.z<7.2 and p.z>=-2.2:return "pump"
	if p.x>=35.15 and p.x<=46.2 and p.z>=7.2 and p.z<=13.05:return "release"
	if p.x>=8.4 and p.x<=19.9 and p.z>2.2 and p.z<7.4:return "niche"
	if p.x>=19.8 and p.x<=28.0 and p.z>=9.0 and p.z<=15.4:return "trial"
	if p.z>2.2 and p.x>=19.7 and p.x<=41.85:return "archive"
	return "arcade"

func announce_region(id:String)->void:
	if id==region:return
	region=id
	var card:=Contracts.region_card(id)
	if card.is_empty():return
	if contracts.trust<3:contracts.award("visit_"+id)
	polish.card(card.title,card.rule,card.note)
	polish.threshold()

## Overlap can extinguish the board; loud iron footsteps can draw the hunter.
func contract_hooks(p:Vector3,dt:float)->void:
	announce_region(current_region(p))
	# The B2/B3 plate only: elsewhere nobody is looking at the same board.
	var board_zone:=p.x>19.6 and p.x<28.2 and p.z>7.0 and p.z<15.4
	var self_sees:=board_zone and board_seen(eye.global_position,-eye.global_basis.z)
	var hale_sees:=board_zone and archive.gaze!=Vector3.ZERO and board_seen(hale.position+Vector3.UP*1.57,archive.gaze.normalized())
	var count:=int(self_sees)+int(hale_sees)
	var hale_present:=hale.visible and p.distance_to(hale.position)<5.5
	if not board_zone:contracts.a_abandon()
	var first:int=prior_seer if prior_seer!=0 else contracts.Seer.PLAYER
	if count<2:prior_seer=contracts.Seer.PLAYER if self_sees else contracts.Seer.HALE if hale_sees else contracts.Seer.NONE
	if board_zone or contracts.a_state=="blackout":
		var ev:=contracts.a_step(dt,count,first,self_sees,hale_sees)
		if ev=="breach":
			rule_breach_flash=1.
			board_audio.stop();kit.test_board.hide();kit.test_board.get_child(0).collision_layer=0;plate_spill.light_energy=0.
			sound_at("glass_breakout",board_audio.position,-8.,18.)
			polish.kick(.55);polish.punch(6.)
			if hale_present:
				# Only the plate footprint loses support; the observation bank is stone.
				var over_plate:=absf(p.x-23.85)<.90 and absf(p.z-12.02)<1.60 and p.y>=-.10
				if over_plate:
					cues["breach_a"]=true
					show_line("breach_a",R18n.pick("板子熄了！快退回石台！","Plate died! Step back to the stone!") if hale_sees else R18n.pick("脚下！快退回石台！","Watch your step—back to the stone!"))
				else:
					line_once("breach_a",R18n.pick("刚才那声碎响，你听见了吗？","Did you hear that sharp crack just now?"))
			return
		elif ev=="release":
			archive.handoff(self)
			contracts.award("contract_a")
			if hale_present:show_line("pass_a",R18n.pick("看，波纹平了。","Look—the ripples have settled.") if hale_sees else R18n.pick("我背过身了。你那边怎么样？","I turned away. How is it on your side?"))
	trust_line_cd=maxf(0.,trust_line_cd-dt)
	if count==0:hale_report()
	# Contract B: only iron tread makes a call, and only while the hunter can hear.
	if released and p.x>46. and not in_return_gallery(p) and walker.is_on_floor():
		var loud:=Vector2(walker.velocity.x,walker.velocity.z).length()>4.6
		if loud and iron_footfall:
			var ev:=contracts.b_loud_step()
			if ev=="remembered":
				hunter.wake();polish.kick(.5);rule_breach_flash=1.
				show_line("remember_b",R18n.pick("那声音又近了。先停一下。","That sound is closer again. Stop for a moment."))
				sound_at("rumble",Vector3(54.4,-9.4,9.4),-4.,40.)
			elif ev=="call":
				polish.kick(.2);sound_at("iron",p,-14.,18.)
				show_line("call_b",contracts.b_line(equipped))
		elif not loud:
			contracts.b_quiet(dt)
	rule_breach_flash=maxf(0.,rule_breach_flash-dt*1.4)

func paint_bridge(tint:Color,glow:float,dt:float)->void:
	var m:Material=kit.bridge.material_override
	if m is ShaderMaterial:
		var cur:Color=m.get_shader_parameter("pigment")
		m.set_shader_parameter("pigment",cur.lerp(tint,1.-exp(-8.*dt)))
		m.set_shader_parameter("emission_gain",glow)
	elif m is StandardMaterial3D:
		m.albedo_color=m.albedo_color.lerp(tint,1.-exp(-8.*dt));m.emission=m.albedo_color
		m.emission_energy_multiplier=glow
func board_seen(origin:Vector3,forward:Vector3)->bool:
	var intersection:Variant=Plane(Vector3.UP,.11).intersects_ray(origin,forward)
	if intersection!=null and absf(intersection.x-23.85)<.90 and absf(intersection.z-12.02)<1.60 and origin.distance_to(intersection)<9.:
		var direct:=PhysicsRayQueryParameters3D.create(origin,intersection,2,[kit.test_board.get_child(0).get_rid()]);if get_world_3d().direct_space_state.intersect_ray(direct).is_empty():return true
	for z in [10.6,12.02,13.4]:
		var target:=Vector3(23.85,.11,z);var d:=target-origin
		if d.length()>9. or forward.dot(d.normalized())<.90:continue
		var ray:=PhysicsRayQueryParameters3D.create(origin,target,2,[kit.test_board.get_child(0).get_rid()]);if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return true
	return false
func update_demo(p:Vector3,dt:float)->void:
	phase+=dt
	var board:=kit.test_board as MeshInstance3D
	var body:=board.get_child(0) as StaticBody3D
	# contract_hooks owns the timer. No gaze, lock, or fade writes while the
	# plate is dead, including the tick on which the timer reaches zero.
	if contracts.a_state=="blackout":
		board.hide();body.collision_layer=0
		demo_single_time=0.;demo_locked=false;observers=0
		trial_near_bank=false;crossing=false;crossing_locked=false;crossing_in_hale_view=false
		plate_spill.light_energy=0.;overload_blend=0.
		return
	if not board.visible:
		board.position=Vector3(23.85,.045,12.02)
		demo_grace=1.
		board.show()
	var in_b3:=archive.in_trial(p)
	if in_b3:tutorial_room=true
	var self_sees:=board_seen(eye.global_position,-eye.global_basis.z)
	var hale_sees:=archive.gaze!=Vector3.ZERO and board_seen(hale.position+Vector3.UP*1.57,archive.gaze.normalized())
	var count:=int(self_sees)+int(hale_sees)
	archive.compare(self,count if hale.visible and p.distance_to(hale.position)<5.5 else 0,dt)
	var was_locked:=demo_locked
	var active_single:=count==1 and self_sees and in_b3 and p.y>=-.10
	if active_single:
		if demo_single_time==0. and not archive.facts.has_fact("solo_lock_b3"):
			if not cues.has("settling"):
				cues["settling"]=true
				thought("settling",R18n.pick("稳住视线两秒，别移开。只有我一个人看时，琥珀板正在凝实。","Hold steady two more seconds. With only my eyes on it, the amber plate is locking solid."))
			board_audio.stream=sounds.hum;board_audio.play()
		demo_single_time+=dt
	else:
		demo_single_time=0.
		if board_audio.playing:board_audio.stop()
	demo_locked=demo_single_time>=GAZE_LOCK_TIME
	if demo_locked and not was_locked:
		board_audio.stop();sound_at("set",board_audio.position,-7.)
		archive.record_lock(self)
	if not in_b3 or p.y<-.10:trial_near_bank=false
	elif p.z<10.45:trial_near_bank=true
	if not trial_near_bank or p.z<10.45 or (p.z<13.4 and not active_single):
		crossing=false;crossing_locked=false;crossing_in_hale_view=false
	if trial_near_bank and absf(p.x-23.85)<.92 and p.z>10.48 and p.z<12.8 and p.y>=0. and active_single:crossing=true
	if crossing and demo_locked:
		crossing_locked=true
		if active_single and archive.sees_crossing(self):crossing_in_hale_view=true
	if crossing_locked and p.z>=13.65 and p.y>=0. and count<2:
		learned=true
		archive.record_crossing(self,crossing_in_hale_view)
		trial_near_bank=false;crossing=false;crossing_locked=false;crossing_in_hale_view=false
	var changed:=count!=observers;observers=count
	demo_grace=1. if count else maxf(0.,demo_grace-dt)
	var faded:=count==0 and demo_grace<=0.
	body.collision_layer=0 if faded else 3
	var gather:=smoothstep(.48,GAZE_LOCK_TIME,demo_single_time)
	sight_blend=move_toward(sight_blend,gather if active_single else .68 if count==1 else .33,dt*3.)
	var red:=1. if count==2 else 0.
	overload_blend=move_toward(overload_blend,red,dt*(8. if count==2 else 5.5))
	plate_presence=move_toward(plate_presence,.27 if faded else 1.,dt*2.)
	plate_finish.set_shader_parameter("sight",sight_blend)
	plate_finish.set_shader_parameter("overload",overload_blend)
	plate_spill.light_energy=overload_blend*(.33+.30*sin(phase*23.)+.71*smoothstep(.73,.96,overload_blend))
	plate_finish.set_shader_parameter("presence",plate_presence)
	plate_finish.set_shader_parameter("settling",gather if active_single else 0.)
	board.position.y=move_toward(board.position.y,-.55 if faded else .045,dt*1.8)
	board.position.x=23.85+.018*overload_blend*sin(phase*42.)
	if changed and count==2:
		sound_at("glass_breakout",board_audio.position,-10.,16.)
	elif changed and count==1 and not in_b3:
		board_audio.stop()
# Three longitudinal × three transverse × three height samples. Glass is on layer 4;
# masonry is on layer 2. Stop as soon as any part of the span is visible.
func sees_span(origin:Vector3)->bool:
	var space:=get_world_3d().direct_space_state
	for x in [-7.,0.,7.]:
		for z in [-1.35,0.,1.35]:
			for h in [.04,.10,.16]:
				var ray:=PhysicsRayQueryParameters3D.create(origin,Vector3(kit.CX+x,h,kit.CZ+z),2)
				if space.intersect_ray(ray).is_empty():return true
	return false
func fail(reason:String)->void:
	Teammate.cancel_pointing()
	if manual.visible:toggle_book()
	retry=3.;polish.fail_beat();fail_reason=reason
	var clause:=rule_clause_for(reason)
	notice="";msg_time=0.
	var title:=reason
	if reason.begins_with("违反契约A") or "Plate" in reason or "Contract A" in reason:title=R18n.pick("板面熄灭了","The Plate Went Dark")
	elif "过载" in reason or "overload" in reason.to_lower():title=R18n.pick("桥面塌了","The Span Collapsed")
	elif reason.begins_with("违反契约B") or "扑到" in reason or "Contract B" in reason or "stalker" in reason.to_lower():title=R18n.pick("井底的东西追上来了","Something From the Pit Caught You")
	polish.fail_card(title,clause)

## Every death is answered with the exact clause that was broken, so a retry
## teaches the rule instead of only restoring position.
func rule_clause_for(reason:String)->String:
	if "契约A" in reason or "Contract A" in reason:return R18n.pick("契约A 第二码：先看见者一秒内移开，后看见者继续注视。","Plate Rule: first seer looks away within 1s while second holds gaze.")
	if "契约B" in reason or "Contract B" in reason:return R18n.pick("契约B 第二码：连续三声呼唤，井底记住你。","Iron Rule: three loud call-outs make the shaft remember you.")
	if "过载" in reason or "overload" in reason.to_lower():return R18n.pick("契约A 第一码：同一块板面，每次只容一人注视。","Plate Rule: only one gaze may hold a span at a time.")
	if "扑到" in reason or "stalker" in reason.to_lower():return R18n.pick("契约B 第一码：铁网上的每一步都被听成一次呼唤。","Iron Rule: loud steps on the grate carry straight down the well.")
	if "灯油" in reason or "oil" in reason.to_lower():return R18n.pick("灯油读数归零。","Lamp oil ran empty.")
	if "源井" in reason or "caisson" in reason.to_lower() or "fell" in reason.to_lower():return R18n.pick("离开可站立的桥面。","Stepped off walkable footing.")
	return ""
func reset_at_checkpoint()->void:
	hale_gate_guide=0
	shortcut_open=false;shortcut_used=false;return_started=false;return_gate_open=false;north_pause=0.;gallery_bell.stop();gallery_impact.stop();kit.return_exit_gate.position.y=0.;siren.volume_db=-17.;exit_requested=false;exit_open=false;solo_escape=false;reunited=false;evidence_thought_delay=-1.;cues.erase("bait_answer")
	kit.leave_pivot.rotation.y=0.;kit.airlock.position.y=2.4;hale_return_path.clear()
	hale_gate_attempt=false
	crossing=false;crossing_locked=false;distraction=0.;running=false;collected=false;kit.core.show();siren.stop();emergency.hide();cues.erase("core");cues.erase("post");captions.clear()
	if released:hunter.wake();oil=checkpoint_oil;equipped=checkpoint_item
	else:
		taken=false;clock_taken=false;equipped=false;oil=65.;kit.oil_tin.show();kit.clock_cache.show()
		niche_taken=false;kit.niche_oil.show();pump_balanced=false
		service_signal=Relay.new();kit.clock_shutter.position.y=Relay.HATCH.y
		for i in 3:set_relay_lamp(i,false)
	kit.test_board.show();kit.vault_can.show();contracts.soft_reset();prior_seer=0
	archive.reset_motion(released)
	trial_near_bank=false;crossing_in_hale_view=false;demo_single_time=0.;demo_locked=false
	region=""
	walker.position=Vector3(38.6,.15,10) if released else Vector3(1,.1,0);walker.velocity=Vector3.ZERO;hale.position=walker.position+Vector3(.1,0,.7);polish.reset_beat();hazard=0;holding=false;posting=false;trail.clear();command_path.clear()
	reset_hale_pursuit();hale_yielded=false;last_pos=walker.position;hale_speed=0.
	lamp_on=true;stomp_cool=0.;hale_hold=false;pair_loud=false;both_lamp=false;catwalk_oil_grace=0.;solo_bridge_timer=0.
	if released:show_line("checkpoint",R18n.pick("……我在这儿。缓口气，我看看你有没有伤着。","...I'm here. Catch your breath—let me check if you're hurt."))
func observation()->Dictionary:return {"phase":"first_expedition","section":mode,"position":str(walker.position),"checkpoint":released,"learned":learned,"paired_gaze":archive.paired,"annotated":archive.note,"plate_observers":observers,"core":collected,"hale_posted":holding}

func mcp_observe()->Dictionary:
	var state:=observation()
	state["archive_evidence"]=archive.facts.snapshot()
	var point:=walker.position
	state.merge({"feet":[point.x,point.y,point.z],"yaw":walker.rotation.y,"pitch":eye.rotation.x,
		"b4":in_b4(point),"oil":snappedf(oil,.01),"oil_taken":taken,"metronome":equipped,"clock_taken":clock_taken,
		"relay_source":service_signal.source,"relay_target":service_signal.target(),
		"relay_heard":service_signal.heard,"locker_open":service_signal.open,
		"focus":focus(),"relay_focus":relay_focus,"prompt":prompt.text,
		"service_caption":caption_toast.text if caption_toast.visible else "",
		"lamp_on":lamp_on,"run_time":snappedf(run_time,.01),"hale_hold":hale_hold,
		"pair_loud":pair_loud,"both_lamp":both_lamp,"hale_order":hale_order_text(),"hale_name":hale_display_name(),
		"mouse_captured":Input.mouse_mode==Input.MOUSE_MODE_CAPTURED,"window_focused":mouse_lifecycle.focused,
		"hovered":str(get_viewport().gui_get_hovered_control().get_path()) if get_viewport().gui_get_hovered_control() else ""},true)
	return state

func review_props()->void:
	var ground:=PlaneMesh.new();ground.size=Vector2(400,400);plinth.mesh=ground;var g:=StandardMaterial3D.new();g.albedo_color=Color("a0998e");plinth.material_override=g;add_child(plinth);plinth.hide()
	add_child(review_witness);review_witness.position=kit.polar(12.45,PI*1.5,4.8);Cast.attach_hero(review_witness,"hale");review_witness.rotation.y=PI
	var cone:=MeshInstance3D.new();var mesh:=CylinderMesh.new();var target:=Vector3(61,.05,10.1);var top:=review_witness.position+Vector3.UP*1.6;mesh.height=top.distance_to(target);mesh.top_radius=.025;mesh.bottom_radius=1.45;cone.mesh=mesh;var m:=StandardMaterial3D.new();m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(.18,.75,.77,.27);cone.material_override=m;review_witness.add_child(cone);cone.global_position=(target+top)*.5;cone.global_basis=Basis(Quaternion(Vector3.UP,(top-target).normalized()));review_witness.hide()
	warning.stream=Sound.SPRING;warning.volume_db=-9.;warning.position=Vector3(61,1,10.1);add_child(warning)


## Scene-side interaction data for the unified runtime. This level only publishes
## AcademyInteractionSchema descriptors; the runtime's director presents them.
var _ix_seen:=""
var _hud_was_on_hale:=false
var _hale_called_ms:=-100000.0  # seconds of game time (Teammate._now)
var _ix_hints:Dictionary={}

func _sync_expedition_dual_ui(seen:String, hints:Dictionary)->void:
	if not is_instance_valid(runtime):return
	_ix_seen=seen;_ix_hints=hints
	# Looking straight at Hale selects his order group like an aimed-at object.
	if seen=="hale" and is_instance_valid(hale_ix) and not hale_ix.summoned():hale_ix.summon(.2)
	runtime.refresh_interactions()
	# Hale's group newly selected: start on his leading (aimed-at) order, not a stale index.
	var on_hale:=_hud_on_teammate()
	if on_hale and not _hud_was_on_hale:dual_ui.set_cplus_index(0)
	_hud_was_on_hale=on_hale

func _expedition_interaction_view()->Dictionary:
	var vp_rect:=get_viewport().get_visible_rect()
	return {
		"camera": eye,
		"rect": vp_rect,
		"vp_size": vp_rect.size,
		"player_pos": walker.position,
		"can_show": mode<0 and not manual.visible and not finished and retry<=0.,
	}

func _expedition_interaction_groups()->Array:
	# While Hale is called up (Q) his group owns the selection; aimed objects stop forcing theirs.
	var seen:=_ix_seen if not (is_instance_valid(hale_ix) and hale_ix.summoned()) else ""
	var hints:=_ix_hints
	var groups:Array[Dictionary]=[]
	var add_pt:=func(id:String, title:String, wpos:Vector3, custom_verb:String=""):
		var verb:String=custom_verb if custom_verb!="" else str(hints.get(id, title))
		groups.append(InteractionSchema.single(id, title, wpos, verb, use, {"force_selected": seen==id}))
	if not released:
		add_pt.call("gate", R18n.pick("北翼闸门","North Gate"), Vector3(36.0, 1.57, 0.0))
		add_pt.call("lever", R18n.pick("主释放杆","Master Lever"), Vector3(36.3, 1.35, 7.72))
	if not taken:
		add_pt.call("loot", R18n.pick("补给箱","Supply Crate"), Vector3(34.14, 0.5, 14.67))
	add_pt.call("note", R18n.pick("残页记录","Torn Page"), Vector3(23.6, 1.03, 4.0))
	if not niche_taken:
		add_pt.call("niche_oil", R18n.pick("壁龛灯油","Niche Oil"), Vector3(13.9, 0.62, 5.9))
	if not pump_balanced:
		add_pt.call("pump_valve", R18n.pick("平衡泵阀","Pump Valve"), Vector3(39.2, 1.10, 3.1))
	if released and not collected:
		add_pt.call("core", R18n.pick("备用源核","Spare Core"), kit.core.position)
		add_pt.call("north", R18n.pick("北窗观测位","North Window"), kit.watch_station.global_position)
	if collected and not shortcut_open:
		add_pt.call("return", R18n.pick("折返通道","Return Gate"), kit.leaf.global_position)
	if collected and not exit_open:
		add_pt.call("exit", R18n.pick("大厅出口","Hall Exit"), Vector3(0.37, 1.5, 0.0))
	if not solo_escape and exit_open:
		add_pt.call("solo_exit", R18n.pick("单人应急闸","Solo Hatch"), SOLO_HATCH)
	add_pt.call("stele1", R18n.pick("铭文碑 A","Stele A"), STELE_A)
	add_pt.call("stele2", R18n.pick("铭文碑 B","Stele B"), STELE_B)
	if kit.vault_can.visible:
		add_pt.call("vault_oil", R18n.pick("库房灯油","Vault Oil"), kit.vault_can.global_position)
	if service_signal.open and not clock_taken:
		add_pt.call("clock", R18n.pick("机械摆钟","Service Clock"), Relay.HATCH)
	elif not service_signal.open and seen=="relay" and relay_focus>=0 and relay_focus<Relay.PORTS.size():
		add_pt.call("relay", R18n.pick("中继端口","Relay Port"), Relay.PORTS[relay_focus], relay_hint())
	# Hale is not listed here: his TeammateInteractable (HaleOrders) publishes his order group.
	return groups
