class_name NewspaperCatalog
extends RefCounted
## Static catalog of playable newspaper issues:
## 1) Legacy 1900 Sleeping Academy & Metropolitan Railway/Hotel issues (preserved verbatim).
## 2) Unified v3 1922 Eastern Empire multi-faction contested issues (NP-04, NP-05, NP-07, NP-18),
##    linked directly to EmpireSystemSchema nodes, factions, and cross-cutting incidents.

const _IssueData := preload("res://framework/documents/NewspaperIssueData.gd")
const _EmpireSchema := preload("res://framework/documents/EmpireSystemSchema.gd")

const ERA_CANON := _EmpireSchema.ERA_CANON

const ISSUE_METRO_047 := "metro_gazette_1900_047"
const ISSUE_ACADEMY_012 := "academy_chronicle_1900_012"

const ISSUE_IMPERIAL_TIMES_4812 := "imperial_times_1922_4812"
const ISSUE_JIANGHAI_CHRONICLE_2891 := "jianghai_chronicle_1922_2891"
const ISSUE_LINGNAN_GUARDIAN_4219 := "lingnan_guardian_1922_4219"
const ISSUE_DELAYED_GAZETTE_094 := "delayed_gazette_1922_094"

const _ORDERED_IDS: PackedStringArray = [
	ISSUE_METRO_047,
	ISSUE_ACADEMY_012,
	ISSUE_IMPERIAL_TIMES_4812,
	ISSUE_JIANGHAI_CHRONICLE_2891,
	ISSUE_LINGNAN_GUARDIAN_4219,
	ISSUE_DELAYED_GAZETTE_094,
]

static var _builtin_cache: Dictionary = {}


static func list_issue_ids() -> PackedStringArray:
	return _ORDERED_IDS.duplicate()


static func is_builtin_issue(issue_id: String) -> bool:
	return issue_id in _ORDERED_IDS


static func has_issue(issue_id: String) -> bool:
	return issue_id in _ORDERED_IDS or _get_selection(issue_id) != null


static func get_issue(issue_id: String) -> _IssueData:
	if _builtin_cache.has(issue_id):
		return _builtin_cache[issue_id] as _IssueData
	var built: _IssueData = null
	match issue_id:
		ISSUE_METRO_047:
			built = _IssueData.from_dict(_build_metro_gazette_047())
		ISSUE_ACADEMY_012:
			built = _IssueData.from_dict(_build_academy_chronicle_012())
		ISSUE_IMPERIAL_TIMES_4812:
			built = _IssueData.from_dict(_build_imperial_times_4812())
		ISSUE_JIANGHAI_CHRONICLE_2891:
			built = _IssueData.from_dict(_build_jianghai_chronicle_2891())
		ISSUE_LINGNAN_GUARDIAN_4219:
			built = _IssueData.from_dict(_build_lingnan_guardian_4219())
		ISSUE_DELAYED_GAZETTE_094:
			built = _IssueData.from_dict(_build_delayed_gazette_094())
		_:
			return _get_selection(issue_id)
	_builtin_cache[issue_id] = built
	return built


# Optional local proofs stay out of the playable list and world distribution.
static func _get_selection(issue_id: String) -> _IssueData:
	if not issue_id.contains("@") or not issue_id.is_valid_filename():
		return null
	var path := "res://artifacts/press/%s.json" % issue_id
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or data.get("issue_id") != issue_id:
		return null
	var issue := _IssueData.from_dict(data)
	return issue if issue.validate() and issue.front_page.has("selection") else null


static func list_issues_by_node(node_id: String) -> PackedStringArray:
	var matches := PackedStringArray()
	for issue_id in _ORDERED_IDS:
		var issue := get_issue(issue_id)
		if issue != null and node_id in issue.node_ids:
			matches.append(issue_id)
	return matches


static func list_issues_by_faction(faction_id: String) -> PackedStringArray:
	var matches := PackedStringArray()
	for issue_id in _ORDERED_IDS:
		var issue := get_issue(issue_id)
		if issue != null and faction_id in issue.stakeholder_factions:
			matches.append(issue_id)
	return matches


static func list_issues_by_incident(incident_id: String) -> PackedStringArray:
	var matches := PackedStringArray()
	for issue_id in _ORDERED_IDS:
		var issue := get_issue(issue_id)
		if issue != null and issue.incident_id == incident_id:
			matches.append(issue_id)
	return matches


static func list_issues_by_current(current_id: String) -> PackedStringArray:
	var matches := PackedStringArray()
	for issue_id in _ORDERED_IDS:
		var issue := get_issue(issue_id)
		if issue != null and current_id in issue.ideological_currents:
			matches.append(issue_id)
	return matches


static func get_press_profile(issue_id: String) -> Dictionary:
	var issue := get_issue(issue_id)
	if issue == null or issue.press_code.is_empty():
		return {}
	return _EmpireSchema.get_press(issue.press_code)


static func _build_metro_gazette_047() -> Dictionary:
	return {
		"issue_id": ISSUE_METRO_047,
		"title": "大都会联营晨报",
		"publish_date": "1900年11月14日 · 星期三",
		"edition_code": "钴蓝版 · 第47号",
		"issue_number": 47,
		"price_stamp": "每份二仙 · 联营局核准",
		"front_page": {
			"masthead": "大都会联营晨报",
			"motto": "大都会铁路与旅馆联合管理局发行 · 凡经测绘者皆可复核",
			"headline": "中心测绘厅夜间稳压告急　联营电网夜间负荷逼近红线",
			"subhead": "工务科证实深井回风湿气渗入石膏线脚，三号配电箱已切换备用铜熔丝",
			"byline": "本报工务与铁道特派记者　周承礼　发自联营总局",
			"lead": "【本报讯】昨夜子时过后，大都会铁路与旅馆联合管理局下属中心测绘厅再度录得显著踢脚线返潮。据值班测绘员报告，大厅北侧与东侧石膏踢脚线出现冷潮水渍，几乎在同一时段，联营地下电网的夜间弧光灯与稳压泵负荷读数攀升至额定上限的九成二，迫使总控室临时切断非必要走廊照明。工务科今日晨间声明称，大厅地面铜钉标尺仍处于允许公差内，但要求所有夜间通行人员严禁在无照明状态下倚靠潮湿踢脚线停留。",
			"illustration": {
				"plate_label": "铜版干板印图 · 图版 IV-B",
				"caption": "中心测绘厅北壁踢脚线夜间返潮实测示意：配电稳压表指针偏右两格。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "第二版 · 旅馆封锁令与地下铁道失物纪要",
				"column_count": 2,
				"articles": [
					{
						"headline": "世纪大旅馆304室修缮封锁延长　门楣铅封不得擅动",
						"deck": "旅馆总管处通告称管道回声尚未平息，三层西廊夜间改由单灯巡视",
						"byline": "旅馆驻站通讯员　林默",
						"paragraphs": [
							"世纪大旅馆总管处昨日下午贴出续封告示：原定于本周二解封的304号客房将继续维持木楔与铅封隔离，解封日期另行通告。此前驻店修缮匠曾尝试更换该室铸铁通风栅，但在拆下黄铜螺钉后，墙体夹层内出现持续约七秒的规则敲击声与冷潮回流。",
							"总管处重申，凡入住三层客房之旅客与受聘书记员，夜间十一时后切勿叩击304室房门，亦不得借用他室桌灯同时照入走廊同一扇镜面。若有遗留于三层衣帽架或床头屉内的私人物品，请于白昼持房牌至前台登记核领。",
						],
						"pull_quote": "“潮渍不是渗漏的结果，而是管道深处传来的又一次气压波动。”——工务科夜班记录",
						"rule_hint_id": "A-07",
					},
					{
						"headline": "地下铁路局失物招领处录得离线媒介偏移　纸本与蜡筒须对光核验",
						"deck": "多份未入总账之时刻表与票根出现字迹微移，档案科列入 I-03 核查项",
						"byline": "铁道档案股特约撰稿",
						"paragraphs": [
							"地下铁路局失物招领处本周清点积压包裹时，发现十余份夹带在旧公文包内的列车时刻表、铜版明信片及留声蜡筒与总局母本存在细微出入。部分纸页在暗室箱柜中存放超过三日后，原本印制的站名与车次会向相邻行偏移，直至移至稳定白炽或油灯光锥下才恢复可辨。",
							"档案核验员指出，此类“离线媒介缓存漂移（编号 I-03）”多发于脱离主索引目录的孤本印刷品。铁路局已通知各站务员：凡交接重要公报、平面蓝图或列车凭单，须在亮灯桌面摊平核对版号与发行日期，切忌仅凭记忆复述暗处所见之数字。",
						],
						"pull_quote": "“未经灯下复核的旧纸，往往会在你合上它的那一刻改写自己。”",
						"rule_hint_id": "I-03",
					},
				],
				"sidebars": [
					{
						"title": "工务科夜间稳压巡检录",
						"lines": [
							"23:00 — 大厅主配电箱读数平稳，铜轨干燥。",
							"23:30 — 墙角微潮，气动总管出现轻微压降。",
							"00:00 — 稳压表低鸣，非必要走廊切换至应急照明。",
							"00:30 — 负荷回落，值班员复核铅封后归档。",
						],
					},
				],
				"classifieds": [
					{
						"category": "寻物启事",
						"title": "遗失黑檀木国际象棋马一枚",
						"body": "前晚于旅馆三层阅览角不慎遗落黑檀木雕马棋子一枚，底座镶有细铜圈。拾获者请交至前台或置回棋盘木盒，必奉薄酬。",
					},
					{
						"category": "事务通告",
						"title": "见证书记员夜班值守征召",
						"body": "联营测绘处现需熟悉铅笔速记与仪表维护之见证书记员二名，须能于夜班期间保持静步巡查并如实抄录墙面读数。",
					},
				],
			},
		],
	}


static func _build_academy_chronicle_012() -> Dictionary:
	return {
		"issue_id": ISSUE_ACADEMY_012,
		"title": "沉睡学院公报",
		"publish_date": "1900年12月02日 · 星期日",
		"edition_code": "赭石版 · 第12号",
		"issue_number": 12,
		"price_stamp": "校务处配发 · 凭徽章领取",
		"front_page": {
			"masthead": "沉睡学院公报",
			"motto": "沉睡学院档案馆与天文测绘委员会联合刊印 · 宁缓勿妄",
			"headline": "一八八四至一九〇〇年编目令重申　北翼海盐雾气致傅科摆偏至八点一秒",
			"subhead": "天文测绘委员会公布最新校时公报：标准周期七点零秒与北翼实测八点一秒之间存在稳定滞后",
			"byline": "学院编目与计时委员会书记官　沈砚清",
			"lead": "【学院公报】依据校务委员会自一八八四年起颁行并延续至一九〇〇年的《总编目与静默校时令》，各翼楼档案馆须于每月首个星期日重新核验标准钟摆与气压水银柱。昨日黎明测绘结果显示，受北翼高窗渗入的浓重海盐雾气影响，悬于圆形穹顶下的黄铜傅科摆单次往返周期已由标准七点零秒拉长至八点一秒。委员会强调，该一点一秒的读数差并非悬丝松弛所致，而是北翼局部时空气压梯度变化的直接征兆；凡持表进入东档案翼与南穹库之教员，一律以挂墙机械母钟为准，不得凭怀表自行提前推算换班时刻。",
			"illustration": {
				"plate_label": "赭石蚀刻版 · 图版 II-A",
				"caption": "北翼穹顶傅科摆刻度盘实测对比：内圈细线标示 7.0s 标准刻度，外圈海盐结晶带对应 8.1s 滞后弧。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "第二版 · 档案翼巡检与廊道礼仪守则",
				"column_count": 2,
				"articles": [
					{
						"headline": "东档案翼与南穹库联合巡检纪要　配重井与铜熔丝全数复核",
						"deck": "地下回廊湿度板已更换，严禁单人同时开启两处气密闸门",
						"byline": "档案馆设备巡查组",
						"paragraphs": [
							"本星期五午后，设备巡查组对东档案翼书架区及南穹库配重井进行了例行核检。全区十二组石板湿度计中，靠近螺旋梯底部的三组表面出现细密盐霜，现已用干燥麻布拭净并补涂蜂蜡。配重井手轮与钢缆张力正常，但检修员提醒：拉动配重手柄前务必确认脚下铁网无人并行。",
							"南穹库备用油桶与十安培铜熔丝已重新清点入册。凡借取螺丝刀、手轮或测绘蓝图铜板者，须在桌面登记簿逐项写明归还时段，以免夜间应急稳压时出现器具缺口。",
						],
						"pull_quote": "“先查铜丝与灯油，再开铁门——这是学院建校十六年来唯一救过人的顺序。”",
						"rule_hint_id": "A-07",
					},
					{
						"headline": "廊道礼仪与“礼貌漠视”守则（编号 I-04）重申",
						"deck": "遇光锥边缘着旧式制服之身影时，须移开直视并维持匀速静步",
						"byline": "校务礼仪与风纪处",
						"paragraphs": [
							"近期有新任见习员在北翼长廊与雾气中的人形轮廓长时间对视，导致其所携怀表停摆并诱发局部灯焰骤暗。风纪处特此重申《沉睡学院通则》第 I-04 条——“礼貌漠视（Civil Inattention）”礼仪：当你在廊道尽头或高窗反光中察觉非登记在册的穿制服者时，应如在体面沙龙中避让生客般自然垂目，切勿高声盘问、疾跑或以强光直射其面容。",
							"实践证明，只要保持平稳静步并避免与同行者的脚步声叠拍，绝大多数雾中过客都会在七至八秒内自行退回拱廊暗处。若必须确认其是否阻挡前路，可借观察地面踢脚线与墙角阴影余光判断，不可久盯。",
						],
						"pull_quote": "“在沉睡学院，最危险的失礼不是沉默，而是盯着不该被认出的人看太久。”",
						"rule_hint_id": "I-04",
					},
				],
				"sidebars": [
					{
						"title": "摆钟与气压计校准简表",
						"lines": [
							"标准母钟周期：7.0s（中心测绘厅基准）",
							"北翼海盐雾实测：8.1s（滞后 +1.1s）",
							"气压柱读数：748 mmHg（微降，慎防夜雾）",
							"换班口令：灯油半满，步频错拍。",
						],
					},
				],
				"classifieds": [
					{
						"category": "档案馆告示",
						"title": "1884–1900 编目补录窗口开放",
						"body": "凡持有未盖章之旧报、手抄单页或测绘拓片者，请于每日上午十时送交东档案翼二号柜台统一编目。",
					},
					{
						"category": "器具调换",
						"title": "黄铜油灯棉芯与防风罩领用",
						"body": "南穹库值班室新到一批编织棉芯与琥珀色玻璃灯罩，各廊巡查员可凭旧芯以旧换新。",
					},
				],
			},
		],
	}


static func _build_imperial_times_4812() -> Dictionary:
	return {
		"issue_id": ISSUE_IMPERIAL_TIMES_4812,
		"title": "帝都时报",
		"publish_date": "%s4月19日 · 星期三" % ERA_CANON,
		"edition_code": "NP-04 · 帝都早版 · 第4812号",
		"issue_number": 4812,
		"price_stamp": "每份五分 · 邮传特准挂号",
		"press_code": "NP-04",
		"incident_id": "inc_1922_spring_parity_squeeze",
		"node_ids": [
			"node_taiyi_datum_and_pneumatic_hub",
			"node_hujiang_yarn_exchange",
			"node_hankou_nitrogen_and_spinning",
		],
		"stakeholder_factions": [
			"cabinet_finance_bureau",
			"zaibatsu_syndicates",
			"metrology_rail_technocrats",
			"interior_police_censorship",
			"academic_medical_cliques",
		],
		"ideological_currents": [
			"gongyang_constitutionalists",
			"mobian_technocrats",
			"mianren_humanists",
		],
		"censorship_stamps": [
			"内务警保处·甲字第114号复核准印",
			"财政公债司·利率表项免检通告",
		],
		"fuseji_markers": [
			"××（原涉北江口滞留棉纱查封令编号）",
			"○○（原涉汇兑十七秒平仓账户名录）",
		],
		"front_page": {
			"masthead": "帝都时报 · THE IMPERIAL TIMES",
			"motto": "枢密财政与实业公论大报 · 论衡时政，统一度量",
			"headline": "权度局重申棉纱八点五公定回潮率　财部促沪江纱交即日划一结算母钟",
			"subhead": "内阁公债司称外债贴水扩大系地方宽轨换装延误所致；社论罕见提醒：单靠行政罚则恐难弥合十七秒清算差",
			"byline": "本报京畿财经与路政记者　顾衡之　发自太一基准站",
			"lead": "【本报帝都专电】针对连日来沪江纱布交易所出现的交割拒付风波，帝国权度与铁道技术官僚联合会同财政部于昨夜发布联合通告，重申全国机械纺纱均须按公定回潮率8.5%计重，并要求各地商业清算所一律以帝国基准站经纬授时电报为唯一平仓准绳。财政部官员在吹风会上直指，近期南方数省借“检疫复测”之名在北江口滞留标准轨货列，已令春债票面贴水扩大两分。然而，本报二版同日刊登的公债银行团联合启事却对强推统一标准持保留态度，显示朝野财金同盟内部正就“保财政信用”与“保春季息票”产生微妙裂痕。",
			"illustration": {
				"plate_label": "锌版网目印图 · 承宪十一年第4812号",
				"caption": "太一气动中枢授时电报台与沪江纱布行情牌对照示意：两地收盘时间戳存在稳定17秒落差。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "第二版 · 财团广告与检阅伏字对照栏",
				"column_count": 2,
				"articles": [
					{
						"headline": "北江口换装站滞留棉纱逾四千包　铁道部与检疫所互推责任",
						"deck": "1435毫米干线与1067毫米省线接驳口积压严重，原定三日检疫单延至九日",
						"byline": "驻北江口特约通讯员　陆景明",
						"paragraphs": [
							"本报记者在北江口转运场实测发现，逾四千包来自汉口与岭南的十六支棉纱仍堆置在敞棚月台，外包装已出现返潮结块。铁道部驻站工程师指责省属检疫所擅自加收二次熏蒸费，并援引××号密令拒绝放行；检疫所则反驳称，干线调度为抢春运窗口，将未经静置复核的旧仓棉包混装入车。",
							"值得留意的是，昨夜子时站内三号货棚石膏墙脚再度出现异常返潮湿痕，仓库巡夜员按《联营货栈守则》逐班复核干燥度并登记在册，对外口径一律归因于江雾倒灌，以避免外资保险行调升保费。",
						],
						"pull_quote": "“在北江口，真正卡住列车的从来不是轨距，而是三枚必须同时落下的公章。”",
						"rule_hint_id": "A-07",
					},
					{
						"headline": "本报启事：就沪江结算电报十七秒差额答读者问",
						"deck": "编辑部保留“标准授时滞后”技术质疑，同版刊登沪江银团免责声明",
						"byline": "本报工商调查股",
						"paragraphs": [
							"连日来有商界读者函询，为何本报头版支持财政部划一授时，而商情栏却援引沪江钱庄公会数据。经查，太一基准站与沪江清算室之间因经线换算与中继继电器延时，每日午盘确实存在十七秒可复现时间窗，部分熟悉电报帧序的套利账户○○已借此完成跨市平仓。",
							"本报谨此说明：编辑部技术稿件与财团刊登之商业公告各自独立成文，读者核对交割凭证时，务须于明亮灯下对照两版落款时间戳，切勿凭暗处抄录之手抄电文单页作数。",
						],
						"pull_quote": "“同一张报纸的头版在谈帝国统一，二版广告却在提醒你按地方平水结账。”",
						"rule_hint_id": "I-03",
					},
				],
				"sidebars": [
					{
						"title": "同日四方口径速览（承宪十一年4月19日）",
						"lines": [
							"财政部公债司：要求统一8.5%回潮率，稳定春债贴水。",
							"权度铁道局：认定省线1067mm换装滞后为拥堵主因。",
							"沪江纱交银团：要求承认9.0%旧约回潮宽限并保留清算差。",
							"警保检阅处：删去查封令编号（××）与套利账户表（○○）。",
						],
					},
				],
				"classifieds": [
					{
						"category": "银行团声明",
						"title": "通商五行联合春季棉纱押汇暂行办法",
						"body": "凡于承宪十一年4月15日前签立之沪江期货合约，本行团仍按9.0%回潮率及沪江本地钟盘办理展期押汇，不因京电新规溯及既往。",
					},
					{
						"category": "仪器检定",
						"title": "恒温烘箱与黄铜砝码加急校标",
						"body": "帝国权度局驻沪检定所本周开放夜班校标，凡涉纠纷纱厂可持原样送验，三小时内出具铅封回潮报告。",
					},
				],
			},
		],
	}


static func _build_jianghai_chronicle_2891() -> Dictionary:
	return {
		"issue_id": ISSUE_JIANGHAI_CHRONICLE_2891,
		"title": "江海公论新报",
		"publish_date": "%s4月19日 · 星期三" % ERA_CANON,
		"edition_code": "NP-05 · 沪江本埠版 · 第2891号",
		"issue_number": 2891,
		"price_stamp": "每份二分 · 租界工部局与省邮双挂号",
		"press_code": "NP-05",
		"incident_id": "inc_1922_spring_parity_squeeze",
		"node_ids": [
			"node_hujiang_yarn_exchange",
			"node_wusong_maritime_airship_port",
			"node_beijiangkou_gauge_quarantine",
		],
		"stakeholder_factions": [
			"provincial_autonomists",
			"zaibatsu_syndicates",
			"maritime_foreign_consortia",
			"cabinet_finance_bureau",
			"dock_underground_networks",
		],
		"ideological_currents": [
			"provincial_federalists",
			"mobian_technocrats",
			"mianren_humanists",
		],
		"censorship_stamps": [
			"沪江商埠巡捕房·商情免检章",
			"海关税务司·航运舱单对核戳",
		],
		"fuseji_markers": [
			"△△（原涉吴淞锚塔夜间未报关卸货船号）",
		],
		"front_page": {
			"masthead": "江海公论新报 · THE JIANGHAI CHRONICLE",
			"motto": "通商口岸商情与公论枢机 · 契约先于政令",
			"headline": "沪江纱交四百单交割紧急展期　劳合社洋行拒认京版8.5%单方公差",
			"subhead": "江海纺织财团联合外资保险团致函内阁：强改湿度标准将致春季船期全线违约；工会夜班技师则在副刊公开反驳厂方“压秤克扣”",
			"byline": "本报商情首席主笔　陈伯安　发自沪江外滩",
			"lead": "【本报沪江专电】沪江纱布交易所理事会于今日凌晨一时召开紧急会议，表决通过将四月期货四百二十笔大宗交割顺延七十二小时。理事会指出，帝国权度局突然强推8.5%公定回潮率，与江海沿岸春季高湿气候及洋行旧合同9.0%宽限条款正面冲突，已引发劳合社与远东海运保险团发出“标准不一致不予承保”警告。耐人寻味的是，本报虽由江海财团控股并依赖外资航运广告维系营收，但副刊编辑室昨夜仍坚持在第二版全文刊出三行会纺机技师的联名质疑书，令报馆董事会与采编部陷入罕见公开对峙。",
			"illustration": {
				"plate_label": "铜版商情折线图 · 第2891号",
				"caption": "沪江十六支棉纱近十日现货/期货基差曲线：4月17日新规颁布后基差骤扩四两三钱。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "第二版 · 三行会技师公开信与吴淞港运价表",
				"column_count": 2,
				"articles": [
					{
						"headline": "三行会纺机技师公开信：回潮之争实为厂方转嫁减薪之借口",
						"deck": "技师团指称资方一边向官府喊冤，一边在车间暗调加湿阀压低计件工价",
						"byline": "江海花本织造技师公会　联名来稿",
						"paragraphs": [
							"诸位大班与官绅连日以“8.5%抑或9.0%”争论不休，仿佛江海纱厂之兴衰尽系于半个百分点之水汽。然我等日夜守候精纺车间与加湿铜管之技师深知：资方一面在租界大报痛陈中央新规苛刻，一面却以“防超潮罚款”为名，扣发夜班女工与修机匠一成半津贴。",
							"更须指出者，吴淞口外泊船△△号连夜卸下之廉价机制棉纱，并未经行会质量复验便混入沪江交割库。若财团与洋行继续借标准之争行垄断之实，江海三行会不排除于下周一起暂停全部精纺机主轴定检。",
						],
						"pull_quote": "“老板们在头版捍卫契约精神，在车间里却连一块黄铜湿度表都不肯公开读数。”",
						"rule_hint_id": "A-07",
					},
					{
						"headline": "吴淞海空联运锚塔滞港费上调三成　洋行与报关行抢订邮船舱位",
						"deck": "陆路北江口受阻迫使高价生丝与药材改走海空专线",
						"byline": "本报吴淞口岸记者　周维桢",
						"paragraphs": [
							"受北江口铁路换装滞留波及，吴淞锚塔与外滩十号码头今日清晨均出现货车长龙。远东航运公会宣布，即日起临时上调海空联运优先装卸费三成，并要求所有待运纸箱加贴防潮油纸与海关双语复核签。",
							"码头苦力头目向记者透露，已有两家无照私运栈借机推出“夜间无单快渡”业务，绕开检疫站直接驳运至外海锚地。港务巡捕房已加派夜间汽艇巡逻，但因租界与华界水域管辖权交错，实际查缉收效有限。",
						],
						"pull_quote": "“陆路卡死一天，吴淞码头的夜班灯火就多亮一倍。”",
						"rule_hint_id": "I-04",
					},
				],
				"sidebars": [
					{
						"title": "本报内部张力备忘（同版并存）",
						"lines": [
							"控股股东（江海财团）：力推9.0%旧约展期，施压财政部让步。",
							"核心广告主（外资洋行）：坚持劳合社保险条款与租界仲裁。",
							"编辑与副刊部：刊发三行会技师公开信，揭露车间克扣。",
							"发行与码头线：受码头帮会报贩网络牵制，部分偏远区延迟送报。",
						],
					},
				],
				"classifieds": [
					{
						"category": "洋行通告",
						"title": "远东海运保险团承保标准说明",
						"body": "自承宪十一年4月20日起，凡经吴淞口出运之棉纱须同时附具租界公证行湿度单，否则按丙类受潮险加收保费。",
					},
					{
						"category": "寻人招工",
						"title": "急聘熟悉双语提单与银两折算之熟手买办二名",
						"body": "须能夜间值守外滩电报房并即时比对沪江与帝都两地收盘行市，待遇从优。",
					},
				],
			},
		],
	}


static func _build_lingnan_guardian_4219() -> Dictionary:
	return {
		"issue_id": ISSUE_LINGNAN_GUARDIAN_4219,
		"title": "岭南卫报",
		"publish_date": "%s4月19日 · 星期三" % ERA_CANON,
		"edition_code": "NP-07 · 省宪自治版 · 第4219号",
		"issue_number": 4219,
		"price_stamp": "每份二分 · 岭南省议会立案",
		"press_code": "NP-07",
		"incident_id": "inc_1922_spring_parity_squeeze",
		"node_ids": [
			"node_beijiangkou_gauge_quarantine",
		],
		"stakeholder_factions": [
			"provincial_autonomists",
			"zaibatsu_syndicates",
			"cabinet_finance_bureau",
			"maritime_foreign_consortia",
			"dock_underground_networks",
		],
		"ideological_currents": [
			"provincial_federalists",
			"guwen_archivalists",
			"mianren_humanists",
		],
		"censorship_stamps": [
			"岭南省务院·自治新闻免京检证",
			"北江口转运商会·特约专版章",
		],
		"fuseji_markers": [
			"□□（原涉省防军护路税分成比例）",
		],
		"front_page": {
			"masthead": "岭南卫报 · THE LINGNAN GUARDIAN",
			"motto": "联省自治与地方财政公器 · 税权归省，商路自保",
			"headline": "岭南省议会否决中央统一回潮罚则　北江口改轨费由谁买单引发激辩",
			"subhead": "自治派议员斥责内阁借权度标准行收税之实；然省内出口丝商却担忧长期卡关反令海外订单流向沪江",
			"byline": "本报省会政治与财经特派员　梁仲谦",
			"lead": "【本报岭南专电】岭南省议会昨日以压倒性多数通过决议，拒绝在省辖商埠执行帝国权度局单方面颁布的8.5%棉纱回潮处罚细则，并声明北江口1067毫米省营窄轨改换1435毫米干线所需经费须由中央财政全额拨付。议会强硬派主张以检疫滞留作为筹码，迫使内阁在春季关余分成上让步；但本报同日走访广肇出口丝商与侨资航运商发现，地方商界已对持续一周的北江口积压怨声载道，省内“财政强硬派”与“通商务实派”的分歧正迅速公开化。",
			"illustration": {
				"plate_label": "石印讽刺时评图 · 第4219号",
				"caption": "北江口月台三方拉锯示意：一端系着京城公债账本，一端系着省议会税票，中间压着待运棉包。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "第二版 · 省内商会反弹与护路税争议",
				"column_count": 2,
				"articles": [
					{
						"headline": "广肇丝茶出口公会急电省府：勿以商货为京省谈判人质",
						"deck": "滞留九日已致两批春茶受潮降级，侨资银行暂停贴现北江口提单",
						"byline": "本报商埠记者　何启荣",
						"paragraphs": [
							"广肇丝茶与棉布出口公会今日清晨联名呈文省务院，指出北江口检疫复测虽名义上反制中央财政抽血，实际承受每日栈租与违约金的却是本省中小商号。公会代表直言，若省府继续放任地方护路税□□在关口层层加码，华南货主将被迫绕道海路直发吴淞，反使岭南口岸失血。",
							"据悉，省务院财政厅已私下约见公会理事，拟提出“本省商号凭商会担保先行放行、外省转口货维持复检”的折中方案，但该方案随即遭到外资洋行抗议，称其违反通商口岸最惠待遇。",
						],
						"pull_quote": "“京城要抽我们的税，省里要扣我们的货——夹在中间的永远是付运费的人。”",
						"rule_hint_id": "A-07",
					},
					{
						"headline": "省立医学院检疫官澄清：北江口滞留确有旧式鼠疫防线遗留流程",
						"deck": "学界人士反对将卫生检疫彻底政治化，呼吁公开熏蒸记录",
						"byline": "岭南卫生学社特约撰稿",
						"paragraphs": [
							"针对外界质疑北江口检疫所沦为省府财政工具，省立医学院派驻检疫官今日发表署名短文，称大疫之后沿海货栈本就保留“高湿棉包须静置复核四十八小时”的旧规，并非全属无端刁难。但其亦承认，超出四十八小时后的二次复检单多系行政加签，与卫生防疫无关。",
							"卫生学社呼吁铁道部与省检疫所立即公开全部熏蒸炉温与湿度日志，避免科学检疫公信力在京省财政缠斗中彻底破产。",
						],
						"pull_quote": "“检疫章一旦盖成了税章，下次真有疫病来时就没人信了。”",
						"rule_hint_id": "I-04",
					},
				],
				"sidebars": [
					{
						"title": "北江口每车皮隐性成本拆解",
						"lines": [
							"1435mm→1067mm 人工倒装费：十八官圆",
							"省立检疫所二次熏蒸复核费：十二官圆",
							"滞港九日敞棚栈租与防潮苫布：二十四官圆",
							"地方护路捐（原数伏字□□）：视商会担保等级浮动",
						],
					},
				],
				"classifieds": [
					{
						"category": "航运改道",
						"title": "粤沪沿海定期货轮加开夜间班次",
						"body": "本轮船局即日起加开广州—吴淞直航货班，全程免经北江口陆路换装，接受岭南商会联保提单。",
					},
					{
						"category": "法务声明",
						"title": "省宪商事仲裁庭受理春运延误索赔",
						"body": "凡因轨距换装与检疫复测导致逾期交割之本省商号，可于七日内向本庭提交原提单副本备案。",
					},
				],
			},
		],
	}


static func _build_delayed_gazette_094() -> Dictionary:
	return {
		"issue_id": ISSUE_DELAYED_GAZETTE_094,
		"title": "京畿提塘秘钞",
		"publish_date": "%s七月十九日 · 迟发三月子夜油印" % ERA_CANON,
		"edition_code": "NP-18 · 蜡纸密刊 · 第94号",
		"issue_number": 94,
		"price_stamp": "凭茶楼暗号取阅 · 不设公价",
		"press_code": "NP-18",
		"incident_id": "inc_1922_spring_parity_squeeze",
		"node_ids": [
			"node_taiyi_datum_and_pneumatic_hub",
			"node_hujiang_yarn_exchange",
			"node_yuzhou_vertical_port",
			"node_guandong_rail_quarantine",
		],
		"stakeholder_factions": [
			"dock_underground_networks",
			"interior_police_censorship",
			"cabinet_finance_bureau",
			"provincial_autonomists",
			"three_guilds_technicians",
		],
		"ideological_currents": [
			"guwen_archivalists",
			"provincial_federalists",
			"gongyang_constitutionalists",
		],
		"censorship_stamps": [
			"未送检·内务警保处通缉查禁刊号（密字第44号）",
		],
		"fuseji_markers": [
			"全刊还原《帝都时报》第4812号删去之××与○○原件",
		],
		"front_page": {
			"masthead": "京畿提塘秘钞 · THE DELAYED PEKING GAZETTE",
			"motto": "抄录官报删余，对核十七秒落差 · 阅后即焚，灯下复核",
			"headline": "还原《帝都时报》两处伏字：十七秒平仓套利名单竟同时含京官与省代表",
			"subhead": "提塘密件证实：所谓“京省对立”背后，三家匿名行号在4月17日午盘同步做空沪江春纱",
			"byline": "提塘抄录人　无名氏（由气动管废单回收整理）",
			"lead": "【秘钞急电】四月十九日《帝都时报》第4812号早版二版被内务警保处删去之“××查封令”与“○○账户名录”，本刊已自太一气动中枢废票箱与沪江电报房夜班复写纸中交叉还原。名录显示，利用太一基准站与沪江清算室十七秒时间差完成无风险平仓的三家匿名商号，其背后出资人竟横跨财政部公债司幕僚、岭南驻京采购办与江海某大纱厂买办——表面在各大报互相攻讦的各方人物，私下正共同收割北江口滞留制造的期现价差。",
			"illustration": {
				"plate_label": "蓝墨蜡纸手绘拓图 · 秘钞第94号",
				"caption": "4月17日午盘11:59:43至12:00:00十七秒电报帧序与三家匿名账户平仓回执对照。",
			},
		},
		"body_sections": [
			{
				"page_index": 1,
				"section_title": "内页 · 气动管废单摘录与低魔异常夜班注记",
				"column_count": 2,
				"articles": [
					{
						"headline": "气动中枢夜班技师匿名口述：十七秒延时并非纯粹机械磨损",
						"deck": "每逢大宗公债开盘前夕，三号铜管气压表会出现零点三秒回弹，复写纸墨迹亦偶现微移",
						"byline": "三行会除名技师　口述记录",
						"paragraphs": [
							"外间都以为沪江与帝都之间那十七秒落差，不过是经线换算加上旧继电器触点氧化。但我在太一气动中枢修了六年铜管，敢拿饭碗起誓：每次大宗公债开盘前，只要走廊石膏踢脚线开始返潮，三号主阀的铜表就会莫名慢半拍。工务官明令不许把这半拍写进公开检修簿，只让统一记作“潮湿摩擦损耗”。",
							"更怪的是，未盖公章的散页蜡纸若在暗屉里放过三宿，原本抄好的户头数字会自己串行，必须拎到稳定油灯底下对照底票才能看清。这也是为何本刊坚持要求读者“灯下复核、莫凭记忆传抄”。",
						],
						"pull_quote": "“最值钱的从来不是什么法术，而是谁有权把那半秒异常写进免责条款。”",
						"rule_hint_id": "I-03",
					},
					{
						"headline": "警保处内部亦有“放风派”：为何本期秘钞能准时流入六大茶楼",
						"deck": "内务检阅科与地方督察科为争夺报业罚款分成，彼此睁一只眼闭一只眼",
						"byline": "京畿报贩帮口线报",
						"paragraphs": [
							"读者或问：内务警保处既已对本刊下发密字第44号查禁令，何以本期仍能于黎明前准时铺满京畿六大茶楼与北江口码头？实则警保系统内部本就分成两股——检阅科专靠删改大报伏字维持权威，督察科却乐见秘钞捅出财部与财团丑闻，以便在来年的警费预算谈判中反制财政部。",
							"因此，提塘黑报从不是某一方势力的传声筒，而是所有势力都想借来暗算对手、又都随时准备查封的公共刀柄。",
						],
						"pull_quote": "“没有哪家官衙真正想消灭黑报，他们只想决定明天黑报骂的是谁。”",
						"rule_hint_id": "I-04",
					},
				],
				"sidebars": [
					{
						"title": "四报交叉核验清单（玩家推理线索）",
						"lines": [
							"对照 NP-04《帝都时报》：核对被删去的××查封令与○○账户。",
							"对照 NP-05《江海公论新报》：比对吴淞夜卸船△△与工会公开信。",
							"对照 NP-07《岭南卫报》：比对北江口护路捐□□与省内丝商抗议。",
							"灯下复核守则：凡离线单页数字与主账不符，按 I-03 规则在光源下重读。",
						],
					},
				],
				"classifieds": [
					{
						"category": "暗语启事",
						"title": "收旧蜡纸与太一废电报带",
						"body": "凡收有承宪十一年4月17日午盘前后完整穿孔电报带者，可于子时携往城南旧书肆二号茶桌，按寸折现。",
					},
					{
						"category": "避险提示",
						"title": "北江口三号货棚夜行须知",
						"body": "若见石膏墙脚暗褐湿带抬升，切勿灭灯清点货单，待湿痕回落且灯焰稳定后再启封核验。",
					},
				],
			},
		],
	}
