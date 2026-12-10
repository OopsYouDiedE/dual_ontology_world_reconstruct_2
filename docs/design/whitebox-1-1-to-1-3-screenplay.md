# 白盒三幕连续剧剧本：`1-1` 至 `1-3`（中英双语制作稿）
# Whitebox Three-Act Continuous Screenplay: `1-1` to `1-3` (Bilingual Production Script)

> **适用范围 / Scope**：`levels/whitebox/1-1/`（`test_wake_light_anchor`）、`levels/whitebox/1-2/`（`test_room_puzzle_hub`）、`levels/whitebox/1-3/`（`test_commissary_blackout`）  
> **世界观锚点 / World Anchor**：1900 年代阈限建筑世界（1900 Liminal World）——电力照明、白炽顶灯、床头台灯、墙壁开关、光锚重构、实木黄铜测绘沙盘、菲利多尔残局黑马棋子、渗涌黑焦油、铁栅门与防爆门闩。  
> **严格禁忌 / Hard World Invariants**：**严禁出现怀表（zero pocket watch）、严禁出现煤气灯/瓦斯灯（zero gas lantern）**。全篇所有时间流逝仅通过建筑湿度、焦油水位、电网负荷与顶灯熄灭潮来呈现。

---

## 一、三幕叙事弧线与时间轴总览 / Three-Act Arc & Timeline Matrix

| 关卡 / Level | `level_id` | 场景名称 / Setting | 建筑时钟相位 / Clock Phase | 环境与物理态 / Environmental State | 核心机制 / Core Mechanics | 跨关信物 / Carry-over Motif | 收束转场 / Exit Transition |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **1-1** | `test_wake_light_anchor` | 卧房与悬空廊<br>Bedroom & Suspended Corridor | **00:00 干爽期**<br>Dry Phase | 空气干爽、砖石干燥；仅在关灯黑暗态发生空间重排 | 床头灯入睡异变、菲利多尔残局赢取**黑马棋子**、通风管逃生、走廊关灯重构深渊光锚桥 | 取得**黑马棋子**（`chess_knight`） | 推开悬空廊出口门，却发现整栋楼等待拼装 |
| **1-2** | `test_room_puzzle_hub` | 中心测绘厅<br>Center Survey Hall | **10:00 墙根泛潮期**<br>Damp Baseboard Phase | 墙脚与砖缝开始泛潮，隐现黑焦油湿痕 | 9×9 中心测绘沙盘拼装房间、解锁地标蓝图（东档案室/南库房/西工坊）与紫铜保险丝/黄铜手轮、黑马共鸣、接通光学桥与供电 | **黑马棋子**在衣袋中与蓝图/沙盘产生微弱共鸣 | 登上终局测绘塔（+2），经由**下行铁栅门**降入底楼配给库 |
| **1-3** | `test_commissary_blackout` | 断电配给室<br>Commissary Blackout | **15:00–20:00 焦油上涨与熄灯高潮期**<br>Tar Surge & Blackout Climax | 黑焦油沿地板缝渗涌上涨；电力负荷过载触发分区熄灯与局部塌陷 | 清理 2 区货箱、3 区局部关灯消墙、抢集 4 份配给、触发 Z4→Z3→Z2→Z1 停电潮与应急延时开关（+5s）、冲入西侧庇护所 | 4 份罐头配给 + 一盏顽强的庇护所灯 | 退入西侧庇护所，拉下**北墙门闩**封门过夜 |

---

## 二、旁白人设与配音制作规范 / Narrator Persona & Voice Spec

- **人设 / Persona**：`Dry Sarcastic Narrator / 复盘嘲讽旁白`（说话人标签：`旁白`）
- **声线与语感 / Voice & Delivery**：冷静、克制、略带冷幽默的英语复盘旁白（配简体中文字幕），仿佛一位在事后翻阅案卷、对这位“大名鼎鼎的侦探”屡次犯傻既无奈又忍不住刻薄点评的旁观记录者。不嘶吼、不煽情、不做惊悚片尖叫式解说；越到危急关头，语调越保持事不关己的体面与反讽。
- **调度契约 / Scheduling Contract**：
  - `schema_version`: `1`
  - `min_vo_gap_s`: `5.5`（各关 manifest 统一基准间隔）
  - **优先级 / Priority**：`1`（P1 主线节点，允许场景同步抢占）高于 `2`（P2 环境预警 / 玩家行为动态吐槽）
  - **音频规格 / Audio Spec**：Ogg Vorbis 单声道，`-af "loudnorm=I=-17:TP=-1.5:LRA=9" -c:a libvorbis -q:a 5`，严格遵守黑暗态绝对静音（Dark-Shift Mute）与关键音效留白窗口。
  - **总线分配 / Voice Bus**：`1-1` 使用 `L1Voice`，`1-2` 使用 `L2Voice`，`1-3` 使用 `L3Voice`。

---

## 三、第一幕（`1-1`）：卧房与悬空廊 / Act I: Bedroom & Suspended Corridor
**相位 / Phase**：`00:00` 干爽期（Dry Phase）  
**Manifest**：`levels/whitebox/1-1/audio/vo/vo_manifest.json`

### 场景 1.1：昨夜入睡与醒来异变 / Scene 1.1: Last Night's Sleep & The Morning Anomaly
- **[画面 / Visual]** 干燥整洁的 1900 年代客卧。侦探疲惫归来，拉灭白炽顶灯，仅留床头台灯微光入睡。转场黑屏伴有低频沉闷的结构错位声。次日醒来，灯光仍亮，但房门、外窗与半数家具已无声消失，只剩光洁完整的墙面与通风口。
- **[机制 / Gameplay]** 玩家在卧室巡查异常；若再次关灯试探，黑暗重排反馈立即强化“光即锚定、暗即变动”的第一定律。
- **[旁白 / VO]**
  - `sleep_intro`（P1, `vo_l1_01_sleep_intro.ogg`）
    - **EN**: "Last night, our celebrated detective arrived exhausted, turned off the ceiling light, and trusted a single bedside lamp to hold the room together. Truly, a masterclass in optimism."
    - **ZH**: "昨晚，我们这位大名鼎鼎的侦探疲惫归来，关了顶灯，指望一盏床头灯撑住整间屋子。真是盲目乐观的典范。"
  - `wake_reveal`（P1, `vo_l1_02_wake_reveal.ogg`）
    - **EN**: "By morning, the door, the window, and half the furniture had quietly resigned from reality. Still, our detective seemed genuinely surprised. Remarkable."
    - **ZH**: "到了今早，门、窗和半屋子家具都悄然辞职了。可咱们的侦探居然还一脸惊讶，真是难得。"
  - `bedroom_dark_probe`（P2, `vo_l1_03_bedroom_dark_probe.ogg`）
    - **EN**: "Ah, switching the light off again. Because trusting the dark worked out so splendidly last night."
    - **ZH**: "哦，又把灯关了。毕竟昨晚信任黑暗的结果可真是太辉煌了。"

### 场景 1.2：菲利多尔残局与黑马棋子 / Scene 1.2: Philidor's Endgame & The Black Knight
- **[画面 / Visual]** 卧室案几上摆着一盘未竟的国际象棋**菲利多尔残局**（Philidor Endgame）。灯光下木纹干爽清晰。
- **[机制 / Gameplay]** 玩家切入棋盘特写完成残局解法；获胜后，棋盘弹出并解锁可拾取的关键信物——**黑马棋子**（`chess_knight`），收入随身栏位。此棋子将成为贯穿 `1-1` 至 `1-2` 测绘厅共鸣的伏笔。

### 场景 1.3：通风管脱困与悬空廊深渊 / Scene 1.3: Air Duct Escape & The Suspended Abyss
- **[画面 / Visual]** 侦探钻过积灰通风管，跌落至干爽但孤悬于深渊之上的悬空长廊。身后通风口随即封死；前方断崖隔绝出口，走廊一侧立着可旋转照射方向的工作灯与墙面开关。
- **[机制 / Gameplay]** 玩家清理杂物、关闭照明触发黑暗重排——昨晚在卧室“辞职”的家具在暗中重新排列，拼成横跨深渊的**光锚桥**；重新开灯将其锁定，安全渡桥并推开出口门。
- **[旁白 / VO]**
  - `vent_exit`（P1, `vo_l1_04_vent_exit.ogg`）
    - **EN**: "Crawling through a dusty air duct like a common burglar. Dignity was never part of the detective's toolkit anyway."
    - **ZH**: "像个寻常窃贼一样钻过积灰的通风管。反正体面从来也不在侦探的工具箱里。"
  - `look_back_seal`（P2, `vo_l1_05_look_back_seal.ogg`）
    - **EN**: "Looking back won't bring the bedroom back, Detective. That case is already closed."
    - **ZH**: "回头看也变不回那间卧室的，侦探。那桩案子已经结案了。"
  - `abyss_fall`（P2, `vo_l1_06_abyss_fall.ogg`）
    - **EN**: "A bold investigative leap into nothingness. Sadly, gravity still refuses to cooperate with genius."
    - **ZH**: "纵身跃入虚无，好一番大胆勘察。可惜重力依然拒绝配合天才。"
  - `switch_spam`（P2, `vo_l1_07_switch_spam.ogg`）
    - **EN**: "Yes, keep flicking the switch, Detective. Surely the laws of reality will yield to impatience."
    - **ZH**: "对，接着狂按开关吧，侦探。现实法则肯定会向急性子屈服的。"
  - `corridor_hint`（P2, `vo_l1_08_corridor_hint.ogg`）
    - **EN**: "Staring at a brightly lit wall and expecting it to move. Truly, the finest investigative mind of the century."
    - **ZH**: "盯着一堵亮堂堂的墙指望它自己挪开。不愧是本世纪最顶尖的侦探头脑。"
  - `bridge_aha`（P1, `vo_l1_09_bridge_aha.ogg`）
    - **EN**: "Well, look at that. The detective finally noticed the furniture from last night was moonlighting as a bridge. Better late than never."
    - **ZH**: "哟，瞧瞧。侦探总算发现昨晚消失的家具正兼职当桥呢。晚悟总比不悟强。"
  - `exit_cliffhanger`（P1, `vo_l1_10_exit_cliffhanger.ogg`）
    - **EN**: "And so, with misplaced confidence, our detective opened the exit—only to discover the whole building was still waiting to be pieced together."
    - **ZH**: "于是，咱们的侦探带着莫名的自信推开了出口——却发现整栋楼都还等着重新拼装。"

---

## 四、第二幕（`1-2`）：中心测绘厅 / Act II: Center Survey Hall
**相位 / Phase**：`10:00` 墙根泛潮期（Damp Baseboard Phase）  
**Manifest**：`levels/whitebox/1-2/audio/vo/vo_manifest.json`

### 场景 2.1：推门落锁与测绘沙盘 / Scene 2.1: Locked Entry & The Survey Board
- **[画面 / Visual]** 接续 `1-1` 出口门推开的一瞬：侦探迈入宽敞挑高的**中心测绘厅**（`HB`），身后的来路重门“咔哒”自动落锁。大厅中央矗立着一座 9×9 格的实木黄铜测绘沙盘，微缩呈现整层建筑的虚空与待拼房块；远端高处可见尚未通电的**终局测绘塔**（`EXIT`, +2 层高）。
- **[机制 / Gameplay]** 玩家仅在立于中心测绘厅内部时可激活沙盘操控模式（位置锁定防卡死），在 9×9 网格中旋转、落子或回收房间板块，并实时看到可行走路径、电力回路与光束预览。
- **[旁白 / VO]**
  - `l2_01_arrival`（P1, `vo_l2_01_arrival.ogg`）
    - **EN**: "The door clicked shut behind our detective, revealing a grand survey hall where the building itself sat disassembled on a table. Architecture, apparently, was now a do-it-yourself affair."
    - **ZH**: "门在侦探身后咔哒落锁，眼前是一座宏阔的中心测绘厅——整栋楼都被拆散摆在沙盘上。看来建筑学如今改行做自助拼装了。"
  - `l2_02_board_open`（P1, `vo_l2_02_board_open.ogg`）
    - **EN**: "Standing bolt upright inside the survey hall, the detective began sliding entire stone rooms across the map. If only rearranging one's questionable life choices were quite so tidy."
    - **ZH**: "侦探稳稳立在测绘厅中央，开始把一整间一整间的石室在图纸上挪来挪去。要是整理自己那些堪忧的人生选择也能这么利索就好了。"

### 场景 2.2：地标探索、蓝图回收与黑马共鸣 / Scene 2.2: Landmarks, Blueprints & Black Knight Resonance
- **[画面 / Visual]** 随着沙盘板块连通，侦探依次步入周遭固定地标——**东档案室**（`EastArchive`）、**南库房**（`SouthVault`）、**西工坊**（`WestWorkshop`）。每当拾取新的测绘蓝图或关键器件（**紫铜保险丝** `copper_fuse`、**黄铜手轮** `brass_handwheel`），衣袋中来自 `1-1` 的**黑马棋子**便发出低沉的木质震颤与微弱共鸣，仿佛在回应建筑棋盘的重新落子。
- **[环境演化 / World Clock 10:00]** 随着探索推进，空气不再像 `1-1` 那样干爽。大厅与回廊的踢脚线、墙根砖缝逐渐泛出深色水渍与黏稠微光——**墙根泛潮期**正式到来，黑焦油开始从石缝深处渗出。
- **[旁白 / VO]**
  - `l2_03_landmark_unlock`（P1, `vo_l2_03_landmark_unlock.ogg`）
    - **EN**: "A fresh blueprint claimed, and the black knight from the bedroom hummed quietly in the detective's pocket. Even carved timber seemed impatient for a coherent floor plan."
    - **ZH**: "一张新蓝图入手，卧室里赢来的黑马棋子也在衣袋里轻轻发颤。连块木雕棋子都等不及想要张靠谱的平面图了。"
  - `l2_04_tar_damp_warning`（P2, `vo_l2_04_tar_damp_warning.ogg`）
    - **EN**: "Notice the dark damp creeping along the baseboards, Detective. The building is sweating black tar—which, by most housekeeping standards, suggests you should stop admiring the masonry."
    - **ZH**: "留神墙根底下渗出来的湿痕，侦探。这栋楼已经开始往外冒黑焦油了——按大多数管家手册的标准，这说明你该别再欣赏砖石工艺了。"

### 场景 2.3：光学桥贯通与终局塔下行 / Scene 2.3: Light Bridge Alignment & Iron Grate Descent
- **[画面 / Visual]** 玩家在沙盘上精准拼接光学廊道与供电节点，一道明亮的光束横贯虚空，将断壑缝合成稳固的**光学桥**；终局测绘塔的供电指示灯由暗转亮。侦探跨桥登塔，打开地板中央的**下行铁栅门**，顺梯降入幽冷潮湿的底楼配给库。
- **[旁白 / VO]**
  - `l2_05_light_bridge`（P1, `vo_l2_05_light_bridge.ogg`）
    - **EN**: "A beam of light stitched the gulf together, and the exit tower hummed to life. Naturally, our detective looked pleased—having only rewired half the floor to cross a hallway."
    - **ZH**: "一道光束把断壑缝成了桥，终局测绘塔也随之通电作响。侦探自然满脸得意——毕竟只拆改了半层楼的线路就过了一条走廊。"
  - `l2_06_exit_descent`（P1, `vo_l2_06_exit_descent.ogg`）
    - **EN**: "Down through the iron grate of the survey tower, into the damp belly of the commissary below. When a building sinks into darkness, our detective heroically descends to meet it."
    - **ZH**: "穿过测绘塔的铁栅门一路下行，钻进底楼潮冷的配给室腹地。大楼越往暗处沉，咱们的侦探越是英勇地迎头往下跳。"

---

## 五、第三幕（`1-3`）：断电配给室 / Act III: Commissary Blackout
**相位 / Phase**：`15:00–20:00` 焦油上涨与熄灯高潮期（Tar Surge & Blackout Climax）  
**Manifest**：`levels/whitebox/1-3/audio/vo/vo_manifest.json`

### 场景 3.1：降入配给库与焦油渗涌 / Scene 3.1: Descent into the Commissary & Rising Tar
- **[画面 / Visual]** 侦探从铁栅门落地（出生朝向西北 52°），第一帧视野同时框住西侧**庇护所门廊**、门楣上四颗待点亮的红色配给指示灯（`ShelterPips`）以及近处第一份配给箱。地面沟槽与墙脚已不再只是潮气——黏稠漆黑的**黑焦油**正缓缓从地板缝隙渗涌上涨。
- **[机制 / Gameplay]** 玩家需在 1–4 区之间规划路线抢集 4 份罐头配给：清理 2 区挡路木箱（`clear_z2_clutter`），并在 3 区利用拉闸短时关灯（`1.15s` 不可逆黑暗消墙）打通捷径与深区配给。
- **[旁白 / VO]**
  - `l3_01_arrival_blackout`（P1, `vo_l3_01_arrival_blackout.ogg`）
    - **EN**: "Welcome to the commissary: four rations required, one shelter door waiting to the west, and a power grid clearly drafted by an optimist. Do try to shop briskly, Detective."
    - **ZH**: "欢迎来到配给库：四份配给缺一不可，西侧一扇庇护所大门静候光临，外加一套显然由乐天派设计的电网。采购的时候手脚麻利点吧，侦探。"
  - `l3_02_tar_rising`（P2, `vo_l3_02_tar_rising.ogg`）
    - **EN**: "Black tar is welling up through the floor seams now, thick as ink and twice as persistent. Whatever the building is digesting down here, I doubt it has dietary restrictions."
    - **ZH**: "黑焦油正从地板缝里咕嘟往上涌，浓得像墨汁，还比墨汁缠人一倍。不管这栋楼在底下消化什么，我猜它都不挑食。"
  - `l3_03_first_ration`（P1, `vo_l3_03_first_ration.ogg`）
    - **EN**: "One ration secured, three more scattered through the aisles. Nothing says distinguished nineteenth-century sleuthing quite like scavenging tinned supplies before the lights give out."
    - **ZH**: "一份配给到手，还有三份散在货架过道里。没有什么比赶在停电前抢收罐头更能彰显体面的世纪末侦探风范了。"

### 场景 3.2：分区熄灯潮与庇护所冲刺 / Scene 3.2: Zone Blackout Cascade & Shelter Dash
- **[画面 / Visual]** 第 4 份配给刚一落袋，西侧庇护所信标灯转为炽亮翠绿（`BeaconBar`），但电网瞬间失衡——**分区熄灯潮**自深处向西席卷而来：`Z4 (0.0s) → Z3 (6.5s) → Z2 (12.5s) → Z1 (19.0s)`。每个区域在彻底断电前给出 `2.0s` 急促频闪预警，断电瞬间 Z4 与 Z2 局部地板塌陷，陷入致命深暗（暴露超过 `2.5s` 即被黑暗吞噬重来）。
- **[机制 / Gameplay]** 玩家沿回程门廊全速撤离，可顺手拍下**应急延时开关**（`delay_blackout`），为 Z2 与 Z1 额外争得 `+5.0s` 宝贵供电窗口，在灯光紧追脚后跟熄灭的刹那跃入西侧庇护所。
- **[旁白 / VO]**
  - `l3_04_deep_dark_flicker`（P1, `vo_l3_04_deep_dark_flicker.ogg`）
    - **EN**: "There go the overhead circuits, snapping off zone by zone like impatient ushers. If you linger in the dark now, Detective, the floor itself may decide to withdraw its support."
    - **ZH**: "顶灯回路开始逐区啪嗒熄灭，活像不耐烦的剧场引座员。这会儿要是还赖在暗处，侦探，连脚下的地板都可能撤回对你的支持。"
  - `l3_05_shelter_dash`（P1, `vo_l3_05_shelter_dash.ogg`）
    - **EN**: "Pockets full, lights dying at your heels, and the shelter beacon glowing green to the west. Run, Detective—graceful dignity can wait until morning."
    - **ZH**: "兜里塞满，灯光紧追在脚后跟后面熄灭，西侧庇护所的信标已经亮绿。跑吧，侦探——从容体面可以留到明天早上再说。"

### 场景 3.3：北墙门闩落位与过夜收束 / Scene 3.3: North-Wall Latch Sealed & Nightfall Closure
- **[画面 / Visual]** 侦探冲入西侧庇护所（`x < -2.1`），转身拉下**北墙门闩**（`ShelterLatch`）。镜头顺势转向东侧门口，厚重的庇护所防爆门轰然合拢落锁，将门外彻底沉没的黑暗与上涨黑焦油隔绝在外。室内仅余一盏稳定的白炽灯与四份配给——第一夜正式开始。
- **[旁白 / VO]**
  - `l3_06_latch_sealed`（P1, `vo_l3_06_latch_sealed.ogg`）
    - **EN**: "The north-wall latch slammed home, locking the blackness and the rising tar outside. Four rations, one stubborn lamp, and a whole night left to survive. Well played—for now."
    - **ZH**: "北墙门闩哐当落位，把漆黑与上涨的焦油一并挡在门外。四份配给，一盏倔强的灯，还有一整夜要熬过去。干得漂亮——至少眼下如此。"

---

## 六、跨关配音清单与程序触发对照表 / Cross-Level VO & Trigger Reference

### Level `1-2`（`levels/whitebox/1-2/audio/vo/vo_manifest.json`）

| 顺序 | `id` | 文件名 / Filename | Priority | 建议程序挂钩点 / Suggested Hook (`RoomPuzzleHubLevel.gd`) |
| :---: | :--- | :--- | :---: | :--- |
| 01 | `l2_01_arrival` | `vo_l2_01_arrival.ogg` | 1 | 关卡首次就绪、玩家落地 `HB` 中心测绘厅后延迟 `0.8s` |
| 02 | `l2_02_board_open` | `vo_l2_02_board_open.ogg` | 1 | 首次调用 `_set_board_mode(true)` 打开测绘沙盘 |
| 03 | `l2_03_landmark_unlock` | `vo_l2_03_landmark_unlock.ogg` | 1 | 首次完成任一地标发现（`discover_east` / `discover_south` / `discover_west`）或关键道具拾取 |
| 04 | `l2_04_tar_damp_warning` | `vo_l2_04_tar_damp_warning.ogg` | 2 | 解锁至少 1 处地标且关卡运行满 90s（或进入 10:00 墙根泛潮表现段） |
| 05 | `l2_05_light_bridge` | `vo_l2_05_light_bridge.ogg` | 1 | `_on_board_state_changed(ev)` 首次检测到光学桥/终局塔通路接通 |
| 06 | `l2_06_exit_descent` | `vo_l2_06_exit_descent.ogg` | 1 | 玩家抵达终局测绘塔（`EXIT`）并触发下行铁栅门转场 |

### Level `1-3`（`levels/whitebox/1-3/audio/vo/vo_manifest.json`）

| 顺序 | `id` | 文件名 / Filename | Priority | 建议程序挂钩点 / Suggested Hook (`CommissaryBlackoutLevel.gd`) |
| :---: | :--- | :--- | :---: | :--- |
| 01 | `l3_01_arrival_blackout` | `vo_l3_01_arrival_blackout.ogg` | 1 | 首次进入配给库、出生镜头稳定后延迟 `0.6s` |
| 02 | `l3_02_tar_rising` | `vo_l3_02_tar_rising.ogg` | 2 | 玩家离开出生点深入配给区（进入 Z2/Z3）或拾取第 2 份配给前环境触发 |
| 03 | `l3_03_first_ration` | `vo_l3_03_first_ration.ogg` | 1 | `_on_level_action` 首次使 `food_count == 1` |
| 04 | `l3_04_deep_dark_flicker` | `vo_l3_04_deep_dark_flicker.ogg` | 1 | `food_count >= FOOD_REQUIRED` 首次置 `blackout_active = true`、Z4 顶灯开始频闪 |
| 05 | `l3_05_shelter_dash` | `vo_l3_05_shelter_dash.ogg` | 1 | `blackout_active` 期间触发 `delay_blackout` 或 Z3 彻底熄灯后玩家向西折返 |
| 06 | `l3_06_latch_sealed` | `vo_l3_06_latch_sealed.ogg` | 1 | `seal_shelter` 动作成功置 `victory = true`、北墙门闩落位封门 |
