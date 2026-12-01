extends SceneTree
## Contract regression. Runs the two published rules as the player would:
##   A) two lines on the plate → the first seer must break, the second must hold;
##   B) three loud iron steps → remembered, and one metronome throw pardons it.
## Also checks that a legal pass does NOT breach and that Hale reports his read.

var level
var fails:=0

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
	if ok:print("  ok  "+what)
	else:push_error("FAIL "+what);fails+=1

func frames(n:int)->void:
	for i in n:await physics_frame

func run()->void:
	level=preload("res://levels/expedition_01/Sortie.tscn").instantiate();root.add_child(level)
	await frames(6)
	var c=level.contracts

	# --- A.1 legal: the player was first, Hale joins, the player leaves, Hale holds.
	c.a_step(.1,1,c.Seer.PLAYER,true,false)
	check(c.a_state=="idle","single seer is not an overlap")
	var ev:String=c.a_step(.1,2,c.Seer.PLAYER,true,true)
	check(ev=="overlap" and c.a_role==c.Seer.PLAYER,"two lines open an overlap and record the first seer")
	check("移开" in c.a_hint(),"player-first hint tells the player to break line")
	ev=""
	for i in 8:
		ev=c.a_step(.1,1,c.Seer.PLAYER,false,true)
		if ev=="release":break
	check(ev=="release" and c.a_state=="idle","first seer leaving while the second holds closes the overlap")
	c.reset()

	# --- A.2 breach: the first seer never leaves inside the grace window.
	c.a_step(.1,2,c.Seer.PLAYER,true,true)
	ev=""
	for i in 14:
		ev=c.a_step(.12,2,c.Seer.PLAYER,true,true)
		if ev=="breach":break
	check(ev=="breach" and c.a_state=="blackout","nobody yielding past the grace window breaches contract A")
	check("先看见者" in c.a_reason,"the breach names the first seer's clause")
	c.reset()

	# --- A.3 breach: Hale saw first, the player is second and blinks first.
	c.a_step(.1,2,c.Seer.HALE,true,true)
	ev=c.a_step(.1,1,c.Seer.HALE,false,true)
	check(ev=="breach" and "后看见者" in c.a_reason,"the second seer leaving first is a breach")
	c.reset()

	# --- A.4 legal: Hale saw first and leaves, the player (second) holds.
	c.a_step(.1,2,c.Seer.HALE,true,true)
	ev=""
	for i in 8:
		ev=c.a_step(.1,1,c.Seer.HALE,true,false)
		if ev=="release":break
	check(ev=="release" and c.a_state=="idle","second seer holding the plate closes the overlap")
	c.reset()

	# --- Contract B: three loud steps make one call, three calls remember you.
	check(c.b_loud_step()=="" and c.b_beads()==1,"first loud step only fills a bead")
	c.b_loud_step()
	var ev_b:String=c.b_loud_step()
	check(ev_b=="call" and c.b_calls==1,"three loud steps are one call")
	for i in 6:c.b_loud_step()
	check(c.b_remembered,"three calls make the hunter remember you")
	check(c.b_hint()!="","the HUD line reports the remembered state")
	check(c.b_pardon(),"a metronome throw pardons the remembered state")
	check(not c.b_remembered and c.b_pardons==0,"the pardon is spent and cannot repeat")
	for i in 9:c.b_loud_step()
	check(c.b_remembered and not c.b_pardon(),"a second remember cannot be pardoned")

	# --- Quiet time erodes a partial tally instead of freezing it.
	c.reset()
	c.b_loud_step();c.b_loud_step()
	for i in 26:c.b_quiet(.2)
	check(c.b_beads()==0,"standing still lets the partial tally decay")

	# --- Manual carries both contracts on their own pages.
	var pages:Array=c.manual_pages(false)
	check(pages.size()==5 and "井区值班日志" in pages[0],"the five Chinese pages open on the shift log")
	check("观察窗交班记录" in pages[1] and "铅笔滚到了地上" in pages[1],"page 2 is a witness account from the observation window")
	check("铁网巡夜记录" in pages[2] and "送油的人跑过栈桥" in pages[2],"page 3 is a patrol account from the iron catwalk")
	var formula:=RegEx.new()
	formula.compile(r"契约\s*[AB]|第[一二三]码|[零一二两三四五六七八九十0-9]+\s*(?:秒|下|声呼唤|次跑动)|(?:合成|凑成)一声呼唤|先到的人须|先看见者|后看见者|井底听满")
	check(pages.all(func(text):return formula.search(text)==null),"initial handbook omits contract labels and exact solutions")
	var observed:Array=c.manual_pages(true,true,false)
	check("手写批注" not in pages[0] and "只剩一道目光" not in pages[0] and "手写批注" in observed[0] and "只剩一道目光" in observed[0],"comparison annotation appears only after evidence is witnessed")
	check(pages.slice(1,3)==observed.slice(1,3),"comparison evidence annotates the log without rewriting the shift accounts")
	check("留页待抄" in pages[4] and "同声律" in observed[4] and "独灯律" not in observed[4],"only a read inscription enters the transcript")

	# --- Hale's HUD group only offers orders that can run right now.
	level.walker.position=Vector3(34.6,.03,0.)
	level.hale.position=Vector3(33.4,0.,.8)
	level.eye.look_at(Vector3(36.,1.57,0.))
	var items:Array=level.order_options()
	check(items.size()>=2,"Hale offers more than one order at the gate")
	check(items.any(func(i):return i.id=="try_gate"),"the gate order is present when the gate is focused")
	check(not items.any(func(i):return i.id=="north"),"the bridge order is absent before the shaft")
	var orders:Array=level.teammate_orders()
	var order_ids:Array=orders.map(func(o):return o.id)
	check(order_ids.size()==items.size() and order_ids[0]=="try_gate" and items.all(func(i):return i.id in order_ids),"Hale's teammate orders mirror order_options with the aimed-at gate order first")
	check(orders.all(func(o):return o.part in ["head","shoulder","hand","body"] and not str(o.verb_en).is_empty() and not o.needs_point),"every order sits on a body part and needs no pointed place")
	check(level.hale.get_node_or_null("HaleOrders") is TeammateInteractable and level.hale_ix.provider()==level,"Hale carries a TeammateInteractable whose provider is the level")

	# --- Deaths are answered with the clause that was broken.
	check("契约A" in level.rule_clause_for("违反契约A：两人都不移开视线"),"contract A deaths map to the clause card")
	check("契约B" in level.rule_clause_for("违反契约B：铁网呼唤"),"contract B deaths map to the clause card")

	# Exercise the actual ray-to-contract wiring, rather than passing an invented first seer.
	level.walker.position=Vector3(24.65,.02,7.75);level.hale.position=level.archive.WINDOW
	var at_board:Vector3=level.archive.PLATE-level.hale.position-Vector3.UP*1.57
	for hale_first in [true,false]:
		level.contracts.reset();level.prior_seer=0
		level.archive.gaze=at_board if hale_first else Vector3.ZERO
		level.eye.look_at(Vector3(24.65,1.57,4.) if hale_first else level.archive.PLATE)
		level.contract_hooks(level.walker.position,.016)
		level.archive.gaze=at_board;level.eye.look_at(level.archive.PLATE)
		level.contract_hooks(level.walker.position,.016)
		check(level.contracts.a_role==(c.Seer.HALE if hale_first else c.Seer.PLAYER),"live gaze order: Hale first = %s"%hale_first)
		if hale_first:
			level.archive.gaze=Vector3.ZERO
			for tick in 42:level.contract_hooks(level.walker.position,.016)
			check(level.contracts.trust_notes.has("contract_a"),"a legal hand-off awards the live contract")
		else:
			level.archive.gaze=Vector3.ZERO;level.contract_hooks(level.walker.position,.016)
			check(level.retry==0. and level.contracts.a_state=="blackout","second seer leaving extinguishes plate without injuring the bank observer")
	print("PASS: contracts A and B, order gating, manual pages (%d checks failed)"%fails)
	level.queue_free()
	for tick in 26:
		OS.delay_msec(8)
		await process_frame
	quit(0 if fails==0 else 1)
