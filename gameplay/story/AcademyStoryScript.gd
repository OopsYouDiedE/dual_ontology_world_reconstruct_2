extends RefCounted
class_name AcademyStoryScript
## THE story script of The Sleeping Academy (the story twin of AcademyRuleBook). Every line any
## character says or thinks in a story scene comes from SCRIPT below and nowhere else: hosts
## report triggers and object variables, StoryEngine picks the cue. Grammar: StoryDslCompiler.
## Source screenplay: docs/design/opening-0338-story.md (《沉睡学院》开局剧本).
##
## Reading a cue:  ON = what the player does or sees · WHEN = the object state it needs ·
## BY = who speaks · DO = what it changes · CALL = what the host acts out · ZH / EN = the line.
## Debug it in the editor: the 「剧情」 dock (addons/story_director) lists every cue below with
## why it can or cannot play under the state you set — or under the running game's state.

const Engine_ := preload("res://framework/story/StoryEngine.gd")

const SCRIPT := """
# ═══ 场景 ═══════════════════════════════════════════════════════════════════
SCENE public_hall 公共大厅 · 开局 | Public Hall · Opening
CLOCK 03:38 10
SCENE public_hall_after 公共大厅 · 首次出征归来 | Public Hall · After the first sortie
CLOCK 05:10 10

# ═══ 说话人 ═════════════════════════════════════════════════════════════════
SPEAKER hale 霍铎 | Hale

# ═══ 物体与变量（宿主维护的标注“宿主”，其余只由本脚本 DO 改写）═══════════════════
OBJECT player 主角 | Protagonist
VAR player.awake_s num 0 宿主：交还控制后的自由活动秒数
VAR player.walk_s num 0 宿主：累计行走秒数
VAR player.left_wing bool false 宿主：走出了西侧廊屏风
VAR player.in_nave bool false 宿主：此刻站在中殿
VAR player.amnesia bool false 意识到醒前记忆空白
VAR player.woozy bool false 察觉走路发飘发晃
VAR player.not_kidnapped bool false 已排除绑架
VAR player.knows_gravity bool false 认定重力异常（亲手测摆，或听霍铎讲过傅科摆）

OBJECT neighbor_bed 隔壁行军床 | Neighbouring cot
VAR neighbor_bed.touched bool false 摸过毯子的余温

OBJECT watch 机械怀表 | Pocket watch
VAR watch.held bool false 拿在手里

OBJECT lamp 煤油提灯 | Kerosene lantern
VAR lamp.held bool false 拎在手里

OBJECT rules 守则抄本 | Rules copy
VAR rules.held bool false 带在身上
VAR rules.read bool false 翻开读过八条守则

OBJECT log 值班簿 | Watch log
VAR log.read bool false 读过末页

OBJECT north_gate 北翼门缝 | North Wing door
VAR north_gate.seen bool false 亲眼看过门缝白雾
VAR north_gate.mist num 1 1..3 白雾外扩档位（时变）
VAR north_gate.warned bool false 霍铎软提醒过带齐东西

OBJECT pendulum 傅科摆 | Foucault pendulum
VAR pendulum.seen bool false 走近观察过摆锤与外圈刻度（可持怀表自测）
VAR pendulum.timing bool false 宿主：三拍掐表进行中
VAR pendulum.timed bool false 亲手三拍掐准 8.1 秒
VAR pendulum.fails num 0 掐偏次数

OBJECT hale 霍铎 | Hale
VAR hale.met bool false 已照面
VAR hale.named bool false 他报过名字（之前字幕与名牌只称“那人”）
VAR hale.trust num 0 -1..1 关系：-1 戒备 · 0 务实 · 1 信任（常规台词只分 <0 戒备 / >=0 正常合作）
VAR hale.asked_name bool false 他反问过“你是谁”
VAR hale.offered_test bool false 他说过“不信可以自己测”（解锁三拍掐表）
VAR hale.called bool false 03:45 隔空招呼过
VAR hale.urged bool false 已提议一起去北门

OBJECT tower 钟楼 | Clock tower
VAR tower.clicked bool false 03:54 听见预上弦
VAR tower.bell bool false 04:00 钟声敲过

ALIAS hale hale.named 那人 | The man

# ═══ 触发 ═══════════════════════════════════════════════════════════════════
TRIGGER event wake 睁眼坐起（开场 2.5 秒后交还控制）
TRIGGER event scene_loaded 场景载入完成
TRIGGER event timing_success 三拍均掐准
TRIGGER event timing_fail 某一拍按早或按晚
TRIGGER event door_try 推北翼门
TRIGGER enter left_wing 走出西侧廊屏风
TRIGGER enter nave 走进中殿（傅科摆周围）
TRIGGER gaze vault 抬头望拱顶
TRIGGER gaze high_window 望向高窗
TRIGGER gaze vault_pivot 在摆下仰望悬点
TRIGGER gaze beds 侧廊的空床
TRIGGER gaze neighbor_bed 隔壁那张床
TRIGGER gaze stool 床头柜（怀表与提灯都还没拿）
TRIGGER gaze lamp 煤油提灯
TRIGGER gaze rules 床头的守则抄本
TRIGGER gaze desk 值班书案
TRIGGER gaze refectory 东侧廊食堂的长桌
TRIGGER gaze north_gate 北翼门缝
TRIGGER gaze pendulum_far 从侧廊远望傅科摆
TRIGGER gaze pendulum 走近看摆与外圈刻度
TRIGGER interact neighbor_bed 摸隔壁床铺
TRIGGER interact watch 拿起怀表
TRIGGER interact watch_check 低头看表（T）
TRIGGER interact lamp 拎起提灯
TRIGGER interact rules 翻开抄本
TRIGGER interact log 翻值班簿末页
TRIGGER interact north_gate 靠近查看门缝
TRIGGER interact pendulum 在摆旁按交互（掐表）
TRIGGER interact hale 走近霍铎
TRIGGER choice hale 对霍铎说的话

# ═══ 宿主动作 ═══════════════════════════════════════════════════════════════
HOOK hale_stand 霍铎合上怀表盖，站起身打量主角
HOOK hale_wave 霍铎起身抬手示意别急，目光扫过主角空着的手
HOOK hale_step 霍铎收起怀表起身迈出两步
HOOK hale_look_up 霍铎抬头听一瞬，下意识低头看表
HOOK hale_block_door 霍铎伸手拦在门框前（本次不开门）
HOOK hale_join 霍铎跟上主角
HOOK start_timing 进入三拍掐表
HOOK open_handbook 收起抄本并可在手册里翻看
HOOK open_north_door 推开北翼门（出征）
HOOK mist_spread 门缝白雾外扩半步（仍低于鞋面）
HOOK tower_click 远处高处齿轮预上弦“咔嗒”
HOOK bell_toll 远处青铜钟敲四下
HOOK dust_fall 拱顶震落几粒灰尘

# ═══════════════════════════════════════════════════════════════════════════
IN public_hall
# ── 二、序幕：苏醒与异常体感 ────────────────────────────────────────────────

CUE wake_where
ON event wake
BY thought
ZH ……我在哪？
EN ...Where am I?

CUE wake_memory
ON tick
WHEN any(player.awake_s >= 4.5 | rules.read | hale.asked_name) AND not player.amnesia
BY thought
DO player.amnesia = true
NOTE 自由活动约四五秒后；翻过抄本或被霍铎反问“你是谁”则提前
ZH 我昨晚……睡在哪来着？……想不起来。
EN Where did I sleep last night...? I can't remember.

CUE wake_woozy
ON tick
WHEN player.walk_s >= 6 AND not player.knows_gravity
BY thought
DO player.woozy = true
NOTE 大厅等效重力偏低且略带水平倾角，内耳先于理智察觉
ZH 我昨晚是喝酒喝多了吗？为什么感觉身体轻飘飘，还晃晃悠悠？
EN Did I drink too much last night? Why do I feel so light, and so unsteady on my feet?

# ── 三-1 西侧廊的行军床与空床 ────────────────────────────────────────────────

CUE beds_alone
ON gaze beds
WHEN not hale.met AND not player.left_wing
BY thought
ZH 不止一张床。可整间大厅安静得像只剩我一个人。
EN More than one bed. Yet the whole hall is so quiet it's as if I'm the only one here.

CUE refectory_glance
ON gaze refectory
BY thought
NOTE 东侧廊尽头的回报：走到这里不白走一趟
ZH 长桌上碗碟摆得整整齐齐，炉膛里还有余烬……可这一侧也一个人都没有。
EN Bowls laid out neatly on the long table, embers still in the hearth... and not a soul on this side either.

CUE neighbor_warm
ON interact neighbor_bed
WHEN not hale.met
BY thought
DO neighbor_bed.touched = true
ZH 隔壁那张床的毯子掀开了，手背碰上去还有一点余温。有人刚起不久。
EN The blanket on the next cot is thrown back, and it's still a little warm against my hand. Someone got up not long ago.

CUE neighbor_was_hale
ON gaze neighbor_bed | interact neighbor_bed
WHEN hale.met
BY thought
ZH 原来刚才睡在隔壁的是他。醒得比我早几分钟。
EN So he was the one sleeping in the next cot. He woke a few minutes before me.

# ── 三-2 哥特肋拱与尖顶彩窗 ──────────────────────────────────────────────────

CUE vault_church
ON gaze vault | enter left_wing
BY thought
ZH 石拱、高窗……看起来像一座教堂。可哪有教堂在侧廊摆着一排床？
EN Stone arches, tall windows... it looks like a church. But what church keeps a row of beds in its side aisle?

CUE window_dark
ON gaze high_window
WHEN player.amnesia
PRIORITY -1
BY thought
ZH 窗外全黑，看不清外面是街区还是山坡。窗框关得很死，没有破口。
EN It's pitch black outside; I can't tell whether it's streets or a hillside. The frames are shut tight, not a crack in them.

CUE vault_pivot
ON gaze vault_pivot
WHEN pendulum.timed
BY thought
ZH 十余米高的拱顶正中悬着钢索，底下那根摆连着如此沉重的铁球——能把这种尺度做进大厅的，绝不是普通教堂。
EN A steel cable hangs from the crown of a vault more than ten metres up, carrying a bob that heavy—no ordinary church builds something of this scale into its hall.

# ── 三-3 床头柜上的机械怀表 ─────────────────────────────────────────────────

CUE stool_not_kidnapped
ON gaze stool
WHEN not watch.held AND not lamp.held AND not player.not_kidnapped
BY thought
DO player.not_kidnapped = true
ZH 怀表和提灯都规规矩矩放在手边，不像是绑架。
EN The watch and the lantern were set neatly within reach. This doesn't look like a kidnapping.

CUE watch_take
ON interact watch
WHEN not watch.held
BY thought
DO watch.held = true
ZH {clock_zh}，怀表正常工作，说明两天之内有人上了发条。
EN {clock_en}, and the watch is running—someone wound it within the last two days.

CUE watch_take_blank
ON interact watch
WHEN not watch.held AND not player.amnesia
PRIORITY 1
BY thought
DO watch.held = true, player.amnesia = true
NOTE 抢在“记忆空白”那句之前拿表（速通一直按 E，被动台词排不上）：看表时顺带意识到失忆
ZH {clock_zh}，表还在走，两天之内有人上过发条……可我昨晚睡在哪来着？想不起来。
EN {clock_en}, and the watch is still running—someone wound it within two days... but where did I sleep last night? I can't remember.

CUE watch_check
ON interact watch_check
WHEN watch.held
REPEAT
BY thought
ZH 机械机芯的滴答声很清脆，走时均匀。
EN The movement ticks crisply and keeps an even pace.

# ── 三-4 床尾的煤油提灯 ──────────────────────────────────────────────────────

CUE lamp_far
ON gaze lamp
WHEN not lamp.held AND not rules.read
BY thought
ZH 铁笼煤油灯，玻璃罩擦得很干净，油壶还是满的。
EN An iron-caged kerosene lantern. The glass is wiped clean and the oil tank is full.

CUE lamp_take_calm
ON interact lamp
WHEN not lamp.held AND player.not_kidnapped
BY thought
DO lamp.held = true
ZH 火焰暖黄，直直往上烧，灯罩里没有晃风。
EN The flame is warm yellow and burns straight up. No draught stirs inside the glass.

CUE lamp_take_reason
ON interact lamp
WHEN not lamp.held AND not player.not_kidnapped
BY thought
DO lamp.held = true, player.not_kidnapped = true
ZH 火焰暖黄，直直往上烧。把灯和表留在我床边的人，显然不是来绑架我的。
EN The flame is warm yellow and burns straight up. Whoever left a lamp and a watch by my bed clearly didn't come to kidnap me.

CUE lamp_rule
ON gaze lamp
WHEN rules.read
BY thought
ZH 抄本上说，正常燃烧就是暖黄、垂直向上。看来这盏灯不只是用来照路的。
EN The copy says a normal flame is warm yellow and stands straight up. So this lamp isn't only for lighting the way.

# ── 三-5 床头的《守则抄本》 ──────────────────────────────────────────────────

CUE rules_glance
ON gaze rules
WHEN not rules.read
BY thought
ZH 一本线装薄册，边角磨得发毛，翻开过很多次。
EN A thin thread-bound booklet, its corners worn soft. It's been opened many times.

CUE rules_open
ON interact rules
WHEN not rules.read
BY thought
DO rules.held = true, rules.read = true
CALL open_handbook
ZH 没有署名，只有八条守则……语气冷得像安全操作规程。是谁写上去的呢？
EN No signature, just eight rules... as cold as a safety procedure. Who wrote them?

CUE rules_reopen
ON interact rules
WHEN rules.read
REPEAT
CALL open_handbook

# ── 三-6 值班书案与三点整的值班簿 ────────────────────────────────────────────

CUE desk_glance
ON gaze desk
WHEN not log.read
BY thought
ZH 读经台样式的书案，上面摊着一本值班簿，墨迹早就干了。
EN A lectern-style desk with a watch log lying open on it. The ink dried long ago.

CUE log_read
ON interact log
WHEN not player.knows_gravity
REPEAT
BY thought
DO log.read = true
ZH 三点：公共大厅例行巡检，全院高精度仪器完好，门窗及建筑结构无外力损毁。
EN 3:00 — Routine inspection of the Public Hall. All precision instruments intact. No external damage to doors, windows or structure.

CUE log_since
ON interact log
WHEN player.knows_gravity AND time < 04:00
PRIORITY 1
BY thought
DO log.read = true
ZH 三点整的巡检还一切正常，现在才{hm_zh}。变化是这半个多小时里发生的。
EN At three sharp the inspection found nothing wrong, and it's only {hm_en} now. Whatever changed, changed in the last half hour or so.

CUE log_since_hour
ON interact log
WHEN player.knows_gravity AND time >= 04:00
PRIORITY 1
BY thought
DO log.read = true
ZH 三点整的巡检还一切正常，现在已经{hm_zh}了。变化是这一个小时里发生的。
EN At three sharp the inspection found nothing wrong, and it's already {hm_en}. Whatever changed, changed within this past hour.

# ── 三-7 北翼厚木门底缝与贴地白雾 ────────────────────────────────────────────

CUE gate_first
ON gaze north_gate | interact north_gate
WHEN not rules.read AND not north_gate.seen
BY thought
DO north_gate.seen = true
ZH 门缝底下正往里渗一层贴着石板飘的白雾，带着股湿咸的海风味。其他门窗倒都干干净净的。
EN A layer of white mist is seeping in under the door, drifting along the flagstones, with a damp, salty sea-wind smell. Every other door and window is perfectly clean.

CUE gate_rule
ON interact north_gate
WHEN rules.read AND not player.knows_gravity
BY thought
DO north_gate.seen = true
ZH 贴地白雾，还带股湿咸的海风味……抄本第一条写着不要裸手碰、不要俯身靠近。现在还没漫过鞋面，但明显是从北翼门后漏进来的。
EN Floor mist, with a damp, salty sea-wind smell... the copy's first rule says don't touch it bare-handed, don't bend down to it. It's not over my shoes yet, but it's clearly leaking in from behind the North Wing door.

CUE gate_only_exit
ON interact north_gate
WHEN player.knows_gravity
BY thought
DO north_gate.seen = true
NOTE 不强行把白雾和重力异常归因到一起
ZH 一层带海盐味的白雾按常理和重力偏折扯不上关系……可大厅其他门窗封得严严实实，唯一有动静、又能走出去的口子就只有这扇门。
EN By any common sense, a layer of sea-salt mist has nothing to do with gravity going crooked... but every other door and window here is sealed tight. The only opening with anything happening at it, and the only way out, is this door.

# ── 三-8 中央大厅的傅科摆 ────────────────────────────────────────────────────

CUE pendulum_far
ON gaze pendulum_far
WHEN player.left_wing AND not hale.met
BY thought
ZH 大厅正中挂着一具极长的黄铜傅科摆，旁边已经蹲着一个人，正低头盯着怀表和地面。
EN A very long brass Foucault pendulum hangs in the middle of the hall, and someone is already crouched beside it, eyes on a pocket watch and the floor.

CUE pendulum_close
ON gaze pendulum | interact pendulum
WHEN not hale.offered_test AND not pendulum.timed
BY thought
DO pendulum.seen = true
ZH 悬索笔直，铜锤光洁，外圈二十四根铜柱倒了两根……摆锤过底时好像绕开了正中的铜钉？先问问旁边那人在看什么。
EN The cable is straight, the bob polished, and two of the twenty-four brass pegs round the ring are down... does the bob skirt the centre pin as it passes the bottom? I should ask whoever's beside it what they're looking at.

CUE pendulum_need_watch
ON interact pendulum
WHEN any(hale.offered_test | pendulum.seen) AND not watch.held
REPEAT
BY thought
ZH 光靠默数太粗糙了，得把床头那块怀表拿过来自己掐一下。
EN Counting in my head is too rough. I need the watch from my bedside to time it myself.

CUE pendulum_start_timing
ON interact pendulum
WHEN any(hale.offered_test | pendulum.seen) AND watch.held AND not pendulum.timing
REPEAT
DO pendulum.timing = true
CALL start_timing
NOTE 盯住摆锤落到最低点掠过中心铜钉的一瞬按键：起表 → 半圈 4.05 秒 → 回摆收表 8.1 秒

CUE pendulum_after
ON gaze pendulum
WHEN pendulum.timed
BY thought
ZH 八点一秒，摆迹绕开中心铜钉，悬索和摆锤完好无损。刚才走路发飘真不是宿醉。
EN Eight point one seconds, the swing skirts the centre pin, and the cable and bob are undamaged. That light-headed walk wasn't a hangover after all.

# ── 四-1 初次照面的两种开场 ──────────────────────────────────────────────────

CUE hale_greet_kit
ON enter nave | interact hale
WHEN not hale.met AND any(watch.held | rules.held)
BY hale
DO hale.met = true
CALL hale_stand
ZH 刚醒？本来打算测完这圈就去那边床铺看看的。看你手里的东西，应该已经缓过来了。
EN Just woke up? I meant to check on the cots once I'd timed this round. From what you're carrying, you've come round already.

CUE hale_greet_empty
ON enter nave | interact hale
WHEN not hale.met AND not watch.held AND not rules.held
BY hale
DO hale.met = true
CALL hale_wave
ZH 你似乎少拿了点什么，就在你的床头。
EN You seem to have left something behind. It's at your bedside.

CUE greet_after_ignored_call
ON after hale_greet_kit | after hale_greet_empty
WHEN hale.called AND time >= 03:50
DO hale.trust -= 1
NOTE 03:45 隔空招呼后又拖了五分钟以上才过来：关系从务实降到戒备

# ── 四-2 玩家的首轮回应 ──────────────────────────────────────────────────────

CUE ask_who
ON choice hale
WHEN hale.met AND not hale.named
CHOICE 问他是谁 | Ask who he is
BY player
NOTE 中性提问，不影响关系；他报过名字后这一项收起
ZH 你是谁？你也是在这儿醒过来的？
EN Who are you? Did you wake up in here too?

CUE ask_who_wary
ON after ask_who
WHEN hale.trust < 0
BY hale
DO hale.asked_name = true, hale.named = true
ZH ……霍铎。你又是谁？
EN ...Hale. And you are?

CUE ask_who_plain
ON after ask_who
WHEN hale.trust >= 0
BY hale
DO hale.asked_name = true, hale.named = true
ZH 霍铎。那你是谁？
EN Hale. And who are you?

CUE ask_kidnap
ON choice hale
WHEN hale.met AND not hale.named AND not player.not_kidnapped
CHOICE 质问是不是他把你弄来的 | Accuse him of bringing you here
BY player
NOTE 敌意质问，单独一项：只有还没排除绑架时才会这么问，问了关系降一档
DO hale.trust -= 1
ZH 这地方是哪？是不是你把我弄进来的？
EN Where is this place? Did you bring me here?

CUE ask_kidnap_wary
ON after ask_kidnap
WHEN hale.trust < 0
BY hale
DO hale.asked_name = true
ZH 不要用绑匪的眼神看我，你又是谁？
EN Don't look at me like I'm a kidnapper. Who are you, then?

CUE ask_kidnap_calm
ON after ask_kidnap
WHEN hale.trust >= 0
BY hale
DO hale.named = true, hale.asked_name = true
ZH 霍铎。这个地方我也不知道，不过显然，把我们弄进来的，肯定不是你或者我。
EN Hale. I don't know this place either—but clearly, whoever brought us here, it wasn't you or me.

CUE ask_what
ON choice hale
WHEN hale.met AND not player.knows_gravity
NOTE 他已经讲过摆（或在门口交代过）后收起
CHOICE 问他在看什么 | Ask what he was looking at
BY player
ZH 你刚才蹲在这里看什么？
EN What were you crouched here looking at?

CUE ask_what_wary
ON after ask_what
WHEN hale.trust < 0
BY hale
DO hale.offered_test = true, player.knows_gravity = true
ZH 看这根摆——这根摆出了问题，不信你自己拿表掐。
EN This pendulum. Something's wrong with it. Don't believe me? Time it yourself.

CUE ask_what_plain
ON after ask_what
WHEN hale.trust >= 0
BY hale
DO hale.offered_test = true, player.knows_gravity = true, hale.named = true
ZH 我叫霍铎。你注意到了吗？这根傅科摆绕开了中央，而且摆的速度放慢了。如果你不信的话，拿你的表，自己也可以测验一下。
EN I'm Hale. Have you noticed? This Foucault pendulum misses the centre, and it's swinging slower. If you don't believe me, take your watch and test it yourself.

CUE tell_woozy
ON choice hale
WHEN hale.met AND player.woozy AND not pendulum.timed
NOTE 亲手掐过摆之后不必再说
CHOICE 说起走路发飘 | Mention feeling light on your feet
BY player
ZH 我刚才走过来感觉身体轻飘飘的、有点发晃，还以为是宿醉。
EN Walking over just now I felt light and a bit unsteady. I thought it was a hangover.

CUE tell_woozy_wary
ON after tell_woozy
WHEN hale.trust < 0
BY hale
DO hale.trust += 1, player.knows_gravity = true
ZH 应该是引力变低了。
EN Gravity's probably lower.

CUE tell_woozy_plain
ON after tell_woozy
WHEN hale.trust >= 0
BY hale
DO hale.trust += 1, player.knows_gravity = true
ZH 我就知道不是我一个人犯晕。我猜，应该是房间的引力变低了。
EN I knew I wasn't the only one feeling dizzy. My guess is the gravity in this room has dropped.

CUE tell_mist
ON choice hale
WHEN hale.met AND north_gate.seen
CHOICE 说起北门的白雾 | Mention the mist at the north door
BY player
ZH 北翼那扇门底缝在往里渗白雾，带海盐味。
EN White mist is seeping in under the North Wing door. It smells of sea salt.

CUE tell_mist_reply
ON after tell_mist
BY hale
DO hale.trust += 1
NOTE 两档一致：他同样不知身在何处
ZH 奇怪了，难道这个教堂在海边吗？可是窗户是黑的，也没办法判断啊。
EN Strange. Is this church by the sea? But the windows are black—there's no way to tell.

# ── 五、傅科摆三拍掐表验证 ──────────────────────────────────────────────────

CUE timing_done
ON event timing_success
WHEN not pendulum.timed
BY thought
DO pendulum.timed = true, pendulum.timing = false, player.knows_gravity = true
ZH 八点一秒……而且两次都没过中心铜钉。所以，刚才轻飘飘的感觉不是宿醉——真的是空间和重力本身出现了异常吗？可是，这又是怎么回事？
EN Eight point one seconds... and both passes missed the centre pin. So that light feeling wasn't a hangover—is it really space and gravity themselves that have gone wrong? But how could that be?

CUE timing_done_wary
ON after timing_done
WHEN hale.met AND hale.trust < 0
BY hale
DO hale.trust += 1
ZH 跟我测的一字不差。现在信了？
EN Exactly what I got. Believe me now?

CUE timing_done_plain
ON after timing_done
WHEN hale.met AND hale.trust >= 0
BY hale
DO hale.trust += 1
ZH 八点一秒，还绕开了中心。按这拱顶的高度，正常摆绝不会慢成这样——刚才脚底发飘，真不是咱俩的错觉。
EN Eight point one, and off centre too. With a vault this high, a normal pendulum would never swing that slow—that light feeling underfoot wasn't just us imagining it.

CUE timing_again
ON event timing_success
WHEN pendulum.timed
REPEAT
DO pendulum.timing = false

CUE timing_miss_wary
ON event timing_fail
WHEN hale.met AND hale.trust < 0
REPEAT
BY hale
DO pendulum.fails += 1
ZH 按偏了。盯最低点，别盯最高点，再掐一圈。
EN You missed it. Watch the lowest point, not the top. Time another round.

CUE timing_miss_plain
ON event timing_fail
WHEN hale.met AND hale.trust >= 0
REPEAT
BY hale
DO pendulum.fails += 1
ZH 别急，摆锤荡到谷底那一瞬最准——重按就行，我陪你盯着。
EN Easy. The instant the bob reaches the bottom is the most accurate. Just press again—I'll watch with you.

CUE timing_miss_solo
ON event timing_fail
WHEN not hale.met
REPEAT
BY thought
DO pendulum.fails += 1
ZH 按偏了。盯紧摆锤过最低点那一瞬，再掐一圈。
EN Missed it. Watch the exact instant the bob passes the bottom, and time another round.

# ── 六、汇聚到共同的下一步：走向北侧门廊 ────────────────────────────────────

CUE doubt_mist
ON choice hale
WHEN hale.met AND north_gate.seen AND player.knows_gravity
CHOICE 质疑白雾与重力的关系 | Question the mist and gravity link
BY player
ZH 可门缝里渗出来的只是白雾，这和重力异常能有什么关系？
EN But it's only mist seeping under the door. What could that have to do with gravity going wrong?

CUE doubt_mist_reply
ON after doubt_mist
BY hale
ZH 我也不觉得这两件事有直接关系。可大厅其余门窗都封得死死的，能走出去看一眼的，也就北边那扇门了。
EN I don't think the two are directly linked either. But every other door and window in this hall is sealed shut. The only way out to take a look is that north door.

CUE go_north_wary
ON tick
WHEN hale.met AND player.knows_gravity AND hale.trust < 0 AND not hale.urged AND story.quiet_s >= 4
BY hale
DO hale.urged = true
ZH 其余门窗都封死了，能走出去的就北边那扇门。留在这儿等天亮还是出去看看，随你。
EN Every other door and window is sealed. The only way out is that north door. Stay here till dawn or go and look—your call.

CUE go_north_plain
ON tick
WHEN hale.met AND player.knows_gravity AND hale.trust >= 0 AND not hale.urged AND story.quiet_s >= 4
BY hale
DO hale.urged = true
CALL hale_join
ZH 干坐在这间重力不对劲的大厅里也弄不清状况。窗户全黑还封着，能走出去的只有北边那扇门——门缝底下还在往里渗白雾，小心点，一起过去看看？
EN Sitting in a hall where gravity's off won't tell us anything. The windows are black and sealed; the only way out is the north door—and mist is still seeping under it. Careful. Shall we go and look together?

CUE door_no_lamp
ON event door_try
WHEN not lamp.held
REPEAT
PRIORITY 10
BY hale
DO hale.met = true
CALL hale_block_door
ZH 等等。门后头指不定黑得伸手不见五指，去把你床尾那盏煤油提灯拎上吧。
EN Wait. It could be pitch dark behind that door. Go and get the kerosene lantern at the foot of your bed.

CUE door_brief
ON event door_try
WHEN lamp.held AND not player.knows_gravity AND not hale.named
PRIORITY 8
BY hale
DO hale.met = true, hale.named = true, hale.urged = true, hale.offered_test = true, player.knows_gravity = true, player.woozy = true, player.amnesia = true, north_gate.seen = true
CALL hale_block_door, hale_join
NOTE 速通兜底：没和霍铎聊过就推门，他拦一次，分两句交代名字、同样失忆、摆慢且绕开中心（重力异常）、门缝白雾；再推即走（缺东西时仍会再提醒一次）。只差亲手掐摆
ZH 等等，先听我说两句。我叫霍铎，就睡你隔壁，怎么到这儿的我也想不起来。
EN Wait—hear me out. I'm Hale. I was in the cot next to yours, and I can't remember how I got here either.

CUE door_brief_more
ON after door_brief
BY hale
ZH 中间那根摆变慢了，还绕开正中——这里重力不对劲，你发飘不是宿醉。门缝在渗海盐味的白雾，小心，我跟你一起走。
EN That pendulum has slowed and keeps missing the centre—gravity in here is off; the light feeling isn't a hangover. Sea-salt mist is seeping under this door. Careful. I'm coming with you.

CUE door_brief_named
ON event door_try
WHEN lamp.held AND not player.knows_gravity AND hale.named
PRIORITY 8
BY hale
DO hale.met = true, hale.urged = true, hale.offered_test = true, player.knows_gravity = true, player.woozy = true, player.amnesia = true, north_gate.seen = true
CALL hale_block_door, hale_join
NOTE 同上（已报过名字），同样分两句
ZH 等等，出门前你得知道：中间那根摆变慢了，还绕开正中——这里重力不对劲，你发飘不是宿醉。
EN Wait—before we go, you should know: that pendulum has slowed and keeps missing the centre. Gravity in here is off; the light feeling isn't a hangover.

CUE door_brief_named_more
ON after door_brief_named
BY hale
ZH 我也想不起是怎么到这儿的。门缝在渗海盐味的白雾，小心，我跟你一起走。
EN I can't remember how I got here either. Sea-salt mist is seeping under this door. Careful. I'm coming with you.

CUE door_urge
ON event door_try
WHEN lamp.held AND player.knows_gravity AND not hale.urged AND hale.trust >= 0
PRIORITY 7
BY hale
DO hale.met = true, hale.urged = true
CALL hale_block_door, hale_join
NOTE 出门动机兜底：知道重力异常、但霍铎还没交代“其余门窗封死、只能走北门、一起走”就推门，他先拦下说完这句再放行，绝不静默切场
ZH 等等，一起走。其余门窗都封死了，能出去的只有这扇——门缝底下还在渗白雾。你提灯在前，我盯着脚下。
EN Wait—we go together. Every other door and window is sealed; this is the only way out, and mist is still seeping under it. You take the lantern ahead; I'll watch our footing.

CUE door_urge_wary
ON event door_try
WHEN lamp.held AND player.knows_gravity AND not hale.urged AND hale.trust < 0
PRIORITY 7
BY hale
DO hale.met = true, hale.urged = true
CALL hale_block_door, hale_join
NOTE 同上，信任为负时的口气
ZH 慢着。其余门窗都封死了，只能走这扇。你非要出去，我跟着——一个人钻进那片雾里太蠢。
EN Hold on. Everything else is sealed; this is the only way. If you're going, I'm coming—walking into that mist alone is stupid.

CUE door_kit_reminder_both
ON event door_try
WHEN lamp.held AND not watch.held AND not rules.held AND not north_gate.warned
PRIORITY 6
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（缺怀表与抄本）：再推一次门即可直接出发
ZH 床头那块怀表和薄册子不带上？刚醒什么都不记得，身上多留点线索总没错。
EN Not taking the watch and the booklet from your bedside? We woke up remembering nothing. Carrying a few more clues can't hurt.

CUE door_kit_reminder
ON event door_try
WHEN lamp.held AND watch.held AND not rules.held AND not north_gate.warned
PRIORITY 5
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（仅缺抄本）：再推一次门即可直接出发
ZH 床头那本薄册子不带上？刚醒什么都不记得，身上多留点线索总没错。
EN Not taking that thin booklet from your bedside? We woke up remembering nothing. Carrying a few more clues can't hurt.

CUE door_kit_reminder_watch
ON event door_try
WHEN lamp.held AND not watch.held AND rules.held AND not north_gate.warned
PRIORITY 5
BY hale
DO north_gate.warned = true, hale.met = true
CALL hale_block_door
NOTE 软提醒（仅缺怀表）：再推一次门即可直接出发
ZH 床头那块怀表不带上？刚醒什么都不记得，身上留块表总没错。
EN Not taking the pocket watch from your bedside? We woke up remembering nothing. Keeping a watch on you can't hurt.

CUE door_open
ON event door_try
WHEN lamp.held AND watch.held AND rules.held AND player.knows_gravity AND hale.urged
REPEAT
NOTE 不知道重力异常时，霍铎先拦下交代（door_brief）；没交代过一起走北门时先说 door_urge
CALL open_north_door

CUE door_open_warned
ON event door_try
WHEN lamp.held AND north_gate.warned AND any(not watch.held | not rules.held) AND player.knows_gravity AND hale.urged
REPEAT
CALL open_north_door

# ── 七、随时间推进的大厅变化（03:38 → 04:00 之后继续走，不强制失败）──────────

CUE t0345_call
ON time 03:45
WHEN not player.left_wing AND not hale.met
BY hale
DO hale.called = true
CALL hale_step
ZH 那边床上的——醒了吗？方便的话，过来中间看看。
EN You on the cot over there—are you awake? If you can, come and look at this in the middle.

CUE t0350_mist
ON time 03:50
DO north_gate.mist = 2
CALL mist_spread

CUE t0350_notice
ON time 03:50
WHEN player.in_nave AND not north_gate.seen AND time < 03:54
BY thought
ZH 北面那扇门底下……好像在往里冒冷气。
EN Under that north door... something cold seems to be creeping in.

CUE t0354_click
ON time 03:54
DO tower.clicked = true
CALL tower_click, hale_look_up

CUE t0354_hale
ON time 03:54
WHEN time < 04:00
BY hale
DO hale.urged = true
ZH 外面有钟楼？快四点了……别一直耗在这间大厅里，去北边那扇门看看吧。
EN There's a clock tower out there? It's nearly four... let's not keep wasting time in this hall. Let's go and check that north door.

CUE t0400_bell
ON time 04:00
DO tower.bell = true
CALL bell_toll, dust_fall

CUE t0401_hale
ON time 04:01
BY hale
DO hale.urged = true
NOTE 钟声彻底散尽后；时钟继续走，不锁死流程
ZH 四点了……听这钟声的回响，这地方比我们想的要大得多。走吧，先去北边那扇门看看。
EN Four o'clock... from the way that bell echoes, this place is far bigger than we thought. Come on. Let's check the north door first.

# ═══════════════════════════════════════════════════════════════════════════
IN public_hall_after

CUE after_kit
ON event scene_loaded
DO watch.held = true, lamp.held = true, rules.held = true, rules.read = true, hale.met = true, hale.named = true, player.knows_gravity = true

CUE after_pendulum
ON interact pendulum
REPEAT
BY thought
ZH 摆锤又稳稳掠过中心铜钉了，周期回到七秒上下。悬索和铜锤一直完好无损。
EN The bob passes cleanly over the centre pin again, and the period is back to about seven seconds. The cable and bob were never damaged.

CUE after_watch
ON interact watch_check
REPEAT
BY thought
ZH 机械机芯的滴答声很清脆，走时均匀。
EN The movement ticks crisply and keeps an even pace.

CUE after_rules
ON interact rules
REPEAT
CALL open_handbook
"""

static var _book: StoryBook

## A fresh engine over the one script (the compiled book is shared).
static func engine() -> StoryEngine:
	var e := Engine_.new()
	if _book == null:
		_book = StoryDslCompiler.compile(SCRIPT)
		if not _book.ok():
			push_error("AcademyStoryScript: " + "\n".join(_book.errors))
	e.book = _book
	e.state = StoryState.new(_book)
	e.state.reset_vars()
	return e
