class_name EmpireSystemSchema
extends RefCounted
## Unified, grounded, low-magic multi-faction Eastern Empire (1922) institutional & press schema.
##
## Design invariants (v3 redesign):
## 1. No siloed 10-dimension split: key physical/institutional nodes are simultaneously contested
##    by 4-6 overlapping factions (central treasury, technocrats, provincial assemblies, zaibatsu,
##    guilds, academics, foreign consortia, and dock/underground networks).
## 2. Every faction has an explicit internal fault line (internal_schism) — no monolithic blocs
##    and no fantasy-novel binary court sects.
## 3. Newspapers (NP-01..NP-52 + SP-01, 53 canonical presses) are contested multi-faction fulcrums
##    where ownership, ad revenue, editorial desk, physical distribution, and censorship/leaks pull
##    in different directions.
## 4. Strictly low-magic realism: political/economic conflicts are grounded in budgets, railway
##    gauges, moisture tolerances, quarantine jurisdiction, and 17-second clearing gaps; anomalies
##    remain subtle, mundane-disguised, and peripheral (compatible with I-03/I-04/A-07).

const ERA_CANON := "承宪十一年（1922）"
const ANOMALY_POLICY := {
	"magic_level": "low_magic_peripheral",
	"public_explanation_rule": "任何异常读数在正式公文与主流报刊中一律按常规工业/气象/行政事故归档（继电器受潮、回潮超差、气动泄压、鼠疫谵妄），严禁出现玄幻施法或超自然朝堂斗法。",
	"allowed_subtle_anomalies": [
		"I-03: 脱离主索引目录的离线纸本/蜡筒微弱字迹偏移",
		"I-04: 雾夜廊道与旧检疫区对非登记制服轮廓的礼貌漠视",
		"A-07: 高危管网与档案翼巡检操作顺序硬约束",
	],
}
const CENTRAL_COURT_ROLE := {
	"has_monolithic_industrial_ministry": false,
	"historical_analogue": "承宪初年国会与帝都内阁博弈 + 东亚近代政党内阁（三井·政友会 vs 三菱·宪政会式财阀-党派竞合）",
	"actual_central_levers": [
		"国际法主体资格、外交条约签署与主权级外债担保权（单一省份无法独立举借主权外债）",
		"海关关余与盐余的中央池分配、以及中央银行跨省清算牌照",
		"跨省干线铁路/海空航运特许权、保护关税税率立法与财政补贴（类比大正“我田引铁”）",
		"大理院/平政院最高仲裁权与国家法定标准背书（各方工业集团争夺将自家标准写入国法）",
	],
	"why_court_matters": "联省自治格局下不存在强权单一工业指导部，实体产能与技术优势分散在互为对手的区域财阀与行会集团手中；正因如此，朝堂（国会、责任内阁、太政咨议院、最高法院）成为各方集团争夺外债担保、关余分配、干线特许权、保护关税与合法性背书的最高政治竞拍场与仲裁枢机。",
}


static func get_factions() -> Dictionary:
	return {
		"cabinet_finance_bureau": {
			"id": "cabinet_finance_bureau",
			"name": "度支部与中央银行清算系",
			"tier": "central_state",
			"industrial_advantage": "不直接经营实体工厂，但垄断主权外债担保、关余分配与全国银纱清算牌照，是各派工业集团争夺融资与补贴的咽喉",
			"fiscal_base": "关税统税、中央公债、官圆发行权与商业标纱承兑汇票清算监管",
			"hard_leverage": ["主权外债担保与官圆准备金平价调整", "海关协饷/关余拨付", "17秒双历夹缝电汇冻结令"],
			"internal_schism": {
				"axis": "稳健金银准备派 vs 扩军赤字公债派",
				"summary": "央行清算官僚坚持官圆金银硬准备与商业标纱承兑汇票分级贴现纪律以防汇兑崩盘；海陆军系与执政内阁则施压增发无担保公债并微调跨省平差税源。",
			},
			"primary_nodes": [
				"node_hujiang_yarn_exchange",
				"node_taiyi_datum_and_pneumatic_hub",
				"node_beijiangkou_gauge_quarantine",
			],
		},
		"metrology_rail_technocrats": {
			"id": "metrology_rail_technocrats",
			"name": "中央权度仲裁院与跨省干线特许局",
			"tier": "central_arbitration_agency",
			"industrial_advantage": "并非单一强权工业指导部，不直接指挥各省厂矿；仅握有跨省标准认证、干线特许状签发与公债工程招标审核权，常年被两大财阀与省际集团游说争夺",
			"fiscal_base": "跨省权度检定规费、国债担保干线特许费与跨省联运仲裁费",
			"hard_leverage": ["跨省标准认证印鉴", "《跨省联运平差协定》仲裁权", "国债担保干线铁路特许状签发"],
			"internal_schism": {
				"axis": "技术中立统一标准派 vs 依附执政党团分肥特许权派",
				"summary": "专业检定技官希望维持跨省技术接口中立；靠政党内阁任命的高阶官员则常把干线特许状、轨距补贴和标准背书当作朝堂政治筹码交易给结盟财阀与地方议员。",
			},
			"primary_nodes": [
				"node_taiyi_datum_and_pneumatic_hub",
				"node_beijiangkou_gauge_quarantine",
				"node_hankou_nitrogen_and_spinning",
				"node_guandong_rail_quarantine",
			],
		},
		"interior_police_censorship": {
			"id": "interior_police_censorship",
			"name": "内务省警保局与帝国防疫总署行政系",
			"tier": "central_state",
			"industrial_advantage": "无生产产能，但掌控口岸检疫放行章、报馆纳本牌照与工潮戒严权，是朝堂执政党团打击竞争对手报刊与压制罢工的行政杠杆",
			"fiscal_base": "警务预算、报馆纳本保证金、海港与铁路检疫规费、市政洁净附税",
			"hard_leverage": ["新闻纸发卖禁止/一部削除/差押令", "海港黄旗扣船权", "交番与方面委员户籍核查"],
			"internal_schism": {
				"axis": "严苛警保检阅派 vs 务实公共卫生派",
				"summary": "警保局图书课与保安警察习惯用戒严、抽版和连坐压制工潮与流言；帝国防疫总署检疫医官与基层方面委员则深知过度高压会逼出地下秘葬、隐瞒疫情与避疫私渡。",
			},
			"primary_nodes": [
				"node_taiyi_datum_and_pneumatic_hub",
				"node_beijiangkou_gauge_quarantine",
				"node_guandong_rail_quarantine",
				"node_wusong_maritime_airship_port",
			],
		},
		"provincial_autonomists": {
			"id": "provincial_autonomists",
			"name": "自治省议会与省宪联席系",
			"tier": "regional_state",
			"industrial_advantage": "掌控区域差异化实业底盘：内陆省（汉口/湘川/关东）握有煤铁矿冶、合成氨重化与寒带粮栈，沿海省（粤沪）握有省营港口、轻纺与侨汇金融",
			"fiscal_base": "海关留成协饷、地方润尺贴差、井盐/桐油过闸捐、省宪公债与商埠地租",
			"hard_leverage": ["异轨距换装锁（1067/1000/600mm）", "省宪冲突法与检疫互认", "省议会副署与商团武装"],
			"internal_schism": {
				"axis": "商埠精密契约派（粤/沪） vs 内陆乡治保丁派（湘/川/晋）",
				"summary": "沿海商埠议员推崇现代会计审计与资本流通，想借省宪挡住中央抽税；内陆省乡绅与地方议会则防备商埠资本携机器抽干疫后残存农耕劳力，借乡约保甲反制商埠扩张。",
			},
			"primary_nodes": [
				"node_beijiangkou_gauge_quarantine",
				"node_yuzhou_vertical_port",
				"node_hujiang_yarn_exchange",
				"node_guandong_rail_quarantine",
			],
		},
		"zaibatsu_syndicates": {
			"id": "zaibatsu_syndicates",
			"name": "十大区域财阀商社与合本实业资本",
			"tier": "capital",
			"industrial_advantage": "内部分工迥异的十大区域实体寡头：沿海轻纺与航运金融（江海鼎丰、津门瀛海、岭南安泰）、内陆重化矿冶与票汇（江汉赤燧、三晋汇通、蜀滇天府）、边疆农矿与商贸走廊（陇原润泽、瀚海坤舆、漠南大盛、关东兴安）各自盘踞区域支柱产业",
			"fiscal_base": "跨行业垂直控股（江海鼎丰、津门瀛海、江汉赤燧、岭南安泰、三晋汇通、陇原润泽、瀚海坤舆、漠南大盛、关东兴安、蜀滇天府）、民间株式会社股本、乡村产业组合信贷",
			"hard_leverage": ["银行贴现与断贷权", "大宗报业广告投放", "标纱承兑汇票/化肥/航运供应链定价权"],
			"internal_schism": {
				"axis": "十大垂直区域财阀（家族控股） vs 通济合本中小株社与产业组合",
				"summary": "江海鼎丰、津门瀛海、江汉赤燧、岭南安泰、三晋汇通、陇原润泽、瀚海坤舆、漠南大盛、关东兴安、蜀滇天府力图以垂直垄断压低工价并绕开传统行会；以苏南/浙东实业家为首的合本网络则联合乡村产业组合与技工行会，靠技股合流对抗财阀吞并。",
			},
			"primary_nodes": [
				"node_hujiang_yarn_exchange",
				"node_hankou_nitrogen_and_spinning",
				"node_wusong_maritime_airship_port",
				"node_beijiangkou_gauge_quarantine",
			],
		},
		"three_guilds_technicians": {
			"id": "three_guilds_technicians",
			"name": "营造、织造、授时三行世业与技工行会",
			"tier": "guild_labor",
			"industrial_advantage": "垄断精密纺机花本纹板、高压司氮阀门维保、大型营造结构与机械母钟检修技术，是所有财阀与官厂都绕不开的高技能制造与运维瓶颈",
			"fiscal_base": "挂籍工价抽成、花本纹板授权费、法定承建牌照与工程保险留置保障、街师傅/公断处技术鉴定权",
			"hard_leverage": ["行业法定执业牌照吊销与黑名单制裁", "工程保险拒保与尾款留置仲裁", "总钟授时与差时擒纵校准"],
			"internal_schism": {
				"axis": "老牌挂籍宗师派 vs 进厂领薪少壮技工派",
				"summary": "行会元老死守三行隔离、师徒挂籍与黑箱秘传；年轻一辈熟手技工受财阀高薪与合本技术入股吸引，要求公开工价、折算专利股并改革旧式人身依附。",
			},
			"primary_nodes": [
				"node_hankou_nitrogen_and_spinning",
				"node_hujiang_yarn_exchange",
				"node_taiyi_datum_and_pneumatic_hub",
				"node_yuzhou_vertical_port",
			],
		},
		"academic_medical_cliques": {
			"id": "academic_medical_cliques",
			"name": "帝国大学讲座派、格物院与私立广惠防疫研究所学界",
			"tier": "academia_science",
			"industrial_advantage": "掌握合成氨催化专利、精密光学仪表研发与血清/微雾防疫配方，通过专利授权向互为对手的财阀与省营厂双向变现",
			"fiscal_base": "教育部讲座预算、格物院专利4:3:3反哺基金、私立广惠防疫研究所血清专卖与高校校友会",
			"hard_leverage": ["高等文官试出题与面试席位", "血清与疫情预警权威背书", "学士院专利与标准仲裁"],
			"internal_schism": {
				"axis": "帝大纯学术讲座派（细菌镜检/决定论） vs 格物院与私立广惠防疫研究所实务派（专利反哺/气象测戾与香药微雾）",
				"summary": "京师帝大德语系讲座教授痛斥商业专利侵蚀学术自治并坚持纯镜检防疫；格物院与独立于官署的私立广惠防疫研究所则凭专利利润与战疫实绩争夺国家科研与防疫主导权。",
			},
			"primary_nodes": [
				"node_guandong_rail_quarantine",
				"node_hankou_nitrogen_and_spinning",
				"node_taiyi_datum_and_pneumatic_hub",
				"node_wusong_maritime_airship_port",
			],
		},
		"maritime_foreign_consortia": {
			"id": "maritime_foreign_consortia",
			"name": "通商口岸洋行、劳合社海险与外侨领事团",
			"tier": "foreign_maritime",
			"industrial_advantage": "掌握远洋轮船与飞艇运力、国际海险承保、海底电缆以及德日精密工作母机与光学仪器进口供应链",
			"fiscal_base": "外资银行电汇拆借、远洋海险与飞艇险费率、海底电缆资费、精密光学与化工进口",
			"hard_leverage": ["伦敦/大阪期货与汇水报价", "海险费率上调与拒保", "国际权度与检疫公约外交施压"],
			"internal_schism": {
				"axis": "英法旧条约/电缆海险保守派 vs 德日新锐仪器与技术合作派",
				"summary": "英法老牌洋行与电缆托拉斯极力维护既有海险与汇兑特权；德商精密仪器行与日商纺企则愿承认万分营造制与帝国防疫总署检疫章，以换取东方工业市场的设备订单。",
			},
			"primary_nodes": [
				"node_wusong_maritime_airship_port",
				"node_hujiang_yarn_exchange",
				"node_beijiangkou_gauge_quarantine",
				"node_taiyi_datum_and_pneumatic_hub",
			],
		},
		"dock_underground_networks": {
			"id": "dock_underground_networks",
			"name": "码头帮会、地方堂口与旧制提塘暗网",
			"tier": "informal_underground",
			"industrial_advantage": "掌控商埠码头装卸包工、矿区劳工招募与城市最后一里报刊/货品驳运，决定实体物流能否真正落地",
			"fiscal_base": "码头装卸包工、茶馆讲茶公断抽头、避疫夜渡与矿道走私、地下黑报秘售",
			"hard_leverage": ["商埠最后一里物流与报馆发行护馆", "下半城/矿区非正式秩序维持", "气动邮管泄压阀密件截流"],
			"internal_schism": {
				"axis": "公司化白手套大亨（青帮包工/商会座上宾） vs 底层堂口与裁撤提塘遗民",
				"summary": "上层帮会闻人已深度嵌入银行押运、纱厂包工与大报发行网，倾向维护体面分肥；底层码头堂口、矿区把头与被气动邮管淘汰的旧制提塘则靠灰色通道与迟三月黑报反噬权贵。",
			},
			"primary_nodes": [
				"node_hujiang_yarn_exchange",
				"node_yuzhou_vertical_port",
				"node_beijiangkou_gauge_quarantine",
				"node_guandong_rail_quarantine",
				"node_taiyi_datum_and_pneumatic_hub",
			],
		},
	}


static func get_contested_nodes() -> Dictionary:
	return {
		"node_hujiang_yarn_exchange": {
			"id": "node_hujiang_yarn_exchange",
			"name": "沪江标纱交易所与恒湿官仓",
			"region": "江南纺联金融圈（沪苏浙）",
			"core_stakes": "20支金鸡标纱商业交割仓单、20℃/72%RH回潮率8.50%公差、正午17秒双历夹缝电汇清算",
			"contesting_factions": [
				"cabinet_finance_bureau",
				"zaibatsu_syndicates",
				"maritime_foreign_consortia",
				"provincial_autonomists",
				"dock_underground_networks",
				"three_guilds_technicians",
			],
			"active_friction": "梅雨季纱厂盐水增湿套利与17秒电报抢跑同时冲击商业仓单押汇与交易所结算；青帮把持码头最后一里驳运与报馆发行，财阀与外资洋行借盘面消息互割头寸。",
			"press_fulcrums": ["NP-05", "NP-09", "NP-04", "NP-18"],
		},
		"node_beijiangkou_gauge_quarantine": {
			"id": "node_beijiangkou_gauge_quarantine",
			"name": "南岭北江口轨距换装站与海港检疫闸",
			"region": "南岭江海商埠（岭南/港穗）",
			"core_stakes": "1435mm准轨转1067mm窄轨换装费、春季润尺贴差系数、海港黄旗扣船留观权",
			"contesting_factions": [
				"provincial_autonomists",
				"metrology_rail_technocrats",
				"interior_police_censorship",
				"maritime_foreign_consortia",
				"zaibatsu_syndicates",
				"dock_underground_networks",
			],
			"active_friction": "中央技官欲借平差微调压缩南岭润尺贴差并推进准轨入城；省议会与商会借换装站停工与海港检疫扣船反制，洪门字头则在检疫浮标外经营避疫夜渡。",
			"press_fulcrums": ["NP-07", "NP-01", "NP-10", "NP-05"],
		},
		"node_taiyi_datum_and_pneumatic_hub": {
			"id": "node_taiyi_datum_and_pneumatic_hub",
			"name": "帝都观象台平差局与地下气动邮管总枢",
			"region": "京畿核心区",
			"core_stakes": "军用测绘保密与《跨省平差换算册》定价权、20分钟高压气动邮管机要流转、纳本审查红线",
			"contesting_factions": [
				"cabinet_finance_bureau",
				"metrology_rail_technocrats",
				"interior_police_censorship",
				"academic_medical_cliques",
				"three_guilds_technicians",
				"dock_underground_networks",
			],
			"active_friction": "平差册小数点后第三位决定数百万官圆税源归属；警保局严控气动急件与报馆纳本，而被裁撤的旧制提塘在泄压阀节点截流密稿；极少数未入总账的旧版档案偶发微弱偏移（I-03）。",
			"press_fulcrums": ["NP-01", "NP-02", "NP-03", "NP-04", "NP-11", "NP-18"],
		},
		"node_hankou_nitrogen_and_spinning": {
			"id": "node_hankou_nitrogen_and_spinning",
			"name": "汉口司氮化肥厂与百锭水汽精纺塔",
			"region": "江汉重工枢纽",
			"core_stakes": "中压合成氨火药/硫铵化肥军民配额、花本司精密纺机纹板接口、营造总堂法定牌照与工程保险留置条款",
			"contesting_factions": [
				"zaibatsu_syndicates",
				"three_guilds_technicians",
				"metrology_rail_technocrats",
				"academic_medical_cliques",
			],
			"active_friction": "赤燧财阀与鼎丰精纺厂试图用现代专利法打破三行技术黑箱，却在高压阀卡滞与尾款纠纷中频繁遭遇营造总堂法定牌照黑名单、工程保险拒保与花本司停保维保制裁，格物院与合本公会趁机以技股合流切入。",
			"press_fulcrums": ["NP-09", "NP-11", "NP-12", "NP-04"],
		},
		"node_yuzhou_vertical_port": {
			"id": "node_yuzhou_vertical_port",
			"name": "巴蜀渝州上下半城与储奇门寸轨水口",
			"region": "巴蜀立体雾都",
			"core_stakes": "600mm开山寸轨路权、井盐与桐油过闸捐、上半城交番市政税与下半城袍哥讲茶公堂分权",
			"contesting_factions": [
				"provincial_autonomists",
				"dock_underground_networks",
				"three_guilds_technicians",
				"interior_police_censorship",
			],
			"active_friction": "上半城省署推行开山债券与防风灯捐，撞上下半城挑水夫罢挑与袍哥五堂水口利益；双方在望江楼茶馆借讲茶与公断茶钱达成脆弱分肥。",
			"press_fulcrums": ["NP-08", "NP-17", "NP-18"],
		},
		"node_guandong_rail_quarantine": {
			"id": "node_guandong_rail_quarantine",
			"name": "关东重轨附属地与军事防疫走廊",
			"region": "北方/关东检疫带",
			"core_stakes": "1435mm高轴重矿煤运价、私立广惠防疫研究所气象测戾预警（MAI）与帝大细菌镜检之防疫主导权、检疫通行证黑市",
			"contesting_factions": [
				"interior_police_censorship",
				"metrology_rail_technocrats",
				"academic_medical_cliques",
				"provincial_autonomists",
				"dock_underground_networks",
			],
			"active_friction": "关东军管防疫与重轨附属地反锁南方资本渗透，帝大医学部与私立广惠防疫研究所争夺法定疫警发布权，矿区把头与护路红胡子则借暴雪换班间隙走私无证劳工与血清。",
			"press_fulcrums": ["NP-06", "NP-02", "NP-13", "NP-18"],
		},
		"node_wusong_maritime_airship_port": {
			"id": "node_wusong_maritime_airship_port",
			"name": "吴淞口深水海港与虹桥硬式飞艇锚塔",
			"region": "远东海空门户",
			"core_stakes": "《万国海港与飞艇检疫公约》互认权、四位中文电码短波平权、劳合社海险费率与海外商埠公所预检",
			"contesting_factions": [
				"maritime_foreign_consortia",
				"interior_police_censorship",
				"zaibatsu_syndicates",
				"academic_medical_cliques",
				"cabinet_finance_bureau",
			],
			"active_friction": "帝国以帝国防疫总署熏蒸红章与短波授时争夺航运与保险定价权，外资海险公会借飞艇冷链与锚地检疫滞期费讨价还价，跨国商行与本土财阀在船期与票据交割中寸步不让。",
			"press_fulcrums": ["NP-10", "NP-03", "NP-05", "NP-15"],
		},
	}


static func get_press_ecosystem() -> Dictionary:
	return {
		"NP-01": {
			"code": "NP-01",
			"circulation_scope": "national",
			"genre": "official_gazette",
			"title": "帝国官报",
			"foreign_title": "Imperial Gazette / Journal officiel de l'Empire",
			"layer": 1,
			"cadence": "日刊（气动特急直达）",
			"paper_hex": "#F2ECE0",
			"ink_hex": "#141414",
			"accent_hex": "#9B2226",
			"ownership_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"revenue_factions": ["cabinet_finance_bureau"],
			"editorial_factions": ["cabinet_finance_bureau", "metrology_rail_technocrats"],
			"distribution_factions": ["metrology_rail_technocrats", "interior_police_censorship"],
			"pressure_factions": ["provincial_autonomists", "maritime_foreign_consortia"],
			"internal_fault_line": "度支部与铁道/权度技官常在法令附表措辞中暗藏对地方税源的收紧条款，而内阁法制局则须顾及省宪底线与外交照会留白。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-02": {
			"code": "NP-02",
			"circulation_scope": "national",
			"genre": "official_gazette",
			"title": "内务警保公报",
			"foreign_title": "Metropolitan Police Gazette / Bulletin de la Sûreté Impériale",
			"layer": 1,
			"cadence": "三日刊（厅局限阅）",
			"paper_hex": "#EAE4D7",
			"ink_hex": "#1B263B",
			"accent_hex": "#B82924",
			"ownership_factions": ["interior_police_censorship"],
			"revenue_factions": ["cabinet_finance_bureau"],
			"editorial_factions": ["interior_police_censorship"],
			"distribution_factions": ["interior_police_censorship", "metrology_rail_technocrats"],
			"pressure_factions": ["provincial_autonomists", "dock_underground_networks"],
			"internal_fault_line": "警保保安派主张全面查禁工潮与小报，地方驻在所与方面委员体系却苦于一刀切执法引发罢挑与隐瞒疫情，常在执行口径上阳奉阴违。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_guandong_rail_quarantine"],
		},
		"NP-03": {
			"code": "NP-03",
			"circulation_scope": "national",
			"genre": "official_gazette",
			"title": "帝国邮电航运监理录",
			"foreign_title": "Imperial Posts & Air-Mail Monitor / Moniteur des Postes et Aéronefs",
			"layer": 1,
			"cadence": "双日刊",
			"paper_hex": "#EDE8DC",
			"ink_hex": "#1D3557",
			"accent_hex": "#C97B2B",
			"ownership_factions": ["metrology_rail_technocrats"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["metrology_rail_technocrats", "cabinet_finance_bureau"],
			"distribution_factions": ["metrology_rail_technocrats"],
			"pressure_factions": ["interior_police_censorship", "dock_underground_networks"],
			"internal_fault_line": "邮电技官重视短波四码平权与飞艇准点商业信誉，警保局却频频以机要安检名义要求延迟投递或封锁气动干线故障真相。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_wusong_maritime_airship_port"],
		},
		"NP-04": {
			"code": "NP-04",
			"circulation_scope": "national",
			"genre": "national_general",
			"title": "帝都时报",
			"foreign_title": "The Imperial Times / Le Temps Impérial",
			"layer": 2,
			"cadence": "日刊（朝夕刊）",
			"paper_hex": "#E6DEC8",
			"ink_hex": "#1C1C1C",
			"accent_hex": "#3D405B",
			"ownership_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "metrology_rail_technocrats"],
			"internal_fault_line": "典型多势力支点大报：董事会与头版广告命脉握在银行财阀与外商洋行手中，政论主笔却多出身学界与开明宪政派，常在社论被警保局抽版时借经济电码与副刊暗度陈仓。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hujiang_yarn_exchange", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-05": {
			"code": "NP-05",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "江海公论新报",
			"foreign_title": "The Jianghai Chronicle / La Chronique de Jianghai",
			"layer": 2,
			"cadence": "日刊（朝夕刊）",
			"paper_hex": "#E8E0CC",
			"ink_hex": "#1F2421",
			"accent_hex": "#2B5876",
			"ownership_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"distribution_factions": ["dock_underground_networks", "metrology_rail_technocrats"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "江南标纱资本、华洋买办与青帮发行网共同托起的商埠重镇：一条航运或检疫快讯半小时内就能撬动标纱期货，故常出现头版帮省宪喊话、经济版替洋行护盘、分类广告替帮会传讯的同版博弈。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_wusong_maritime_airship_port", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-06": {
			"code": "NP-06",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "北疆电报",
			"foreign_title": "The Northern Telegraph / Le Télégraphe du Nord",
			"layer": 2,
			"cadence": "日刊",
			"paper_hex": "#E2DAC5",
			"ink_hex": "#222222",
			"accent_hex": "#5C3A21",
			"ownership_factions": ["provincial_autonomists", "metrology_rail_technocrats"],
			"revenue_factions": ["zaibatsu_syndicates", "metrology_rail_technocrats"],
			"editorial_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats"],
			"pressure_factions": ["interior_police_censorship", "dock_underground_networks"],
			"internal_fault_line": "名义上依托重轨铁路与矿业资本，但在煤价飙升与矿工罢工时，地方督办、铁道警务与合本矿主互相甩锅，社论栏屡现临时“埋草”替换。",
			"linked_nodes": ["node_guandong_rail_quarantine"],
		},
		"NP-07": {
			"code": "NP-07",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "岭南卫报",
			"foreign_title": "The Lingnan Guardian / Le Gardien du Sud",
			"layer": 2,
			"cadence": "日刊（附省宪联席增刊）",
			"paper_hex": "#E9E2D0",
			"ink_hex": "#1A2B2A",
			"accent_hex": "#2D6A4F",
			"ownership_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"revenue_factions": ["maritime_foreign_consortia", "zaibatsu_syndicates"],
			"editorial_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"distribution_factions": ["provincial_autonomists", "dock_underground_networks"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "粤省商埠契约派与湘省内陆乡治派在同一张报纸上既联手抵制中央润尺平差，又在公开信栏围绕机械采矿与乡丁外流激烈互怼；第四版还夹杂洪门夜渡隐晦招揽。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine"],
		},
		"NP-08": {
			"code": "NP-08",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "西京每日新闻",
			"foreign_title": "The Xijing Mainichi / Le Quotidien de Xijing",
			"layer": 2,
			"cadence": "日刊（巴蜀地方版为晚刊）",
			"paper_hex": "#E5DCC7",
			"ink_hex": "#1E1E1E",
			"accent_hex": "#8C2F39",
			"ownership_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "dock_underground_networks"],
			"editorial_factions": ["provincial_autonomists", "dock_underground_networks"],
			"distribution_factions": ["dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "上半城省议会与市政公署借其发布开山债券与市政公告，下半城茶馆发行网却由袍哥堂口托底，报馆只能在嘲讽洋规矩与维护开山债信之间走钢丝。",
			"linked_nodes": ["node_yuzhou_vertical_port"],
		},
		"NP-09": {
			"code": "NP-09",
			"circulation_scope": "national",
			"genre": "financial_journal",
			"title": "东洋经济新报",
			"foreign_title": "The Oriental Economist / L'Économiste d'Orient",
			"layer": 3,
			"cadence": "周刊（附午盘电报号外）",
			"paper_hex": "#EFE9DA",
			"ink_hex": "#2B2D42",
			"accent_hex": "#B5651D",
			"ownership_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["metrology_rail_technocrats", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["cabinet_finance_bureau", "provincial_autonomists"],
			"internal_fault_line": "淡赭粉专纸的金融硬核工具报：央行靠它发布官圆准备率、标纱承兑汇票贴现率与润尺贴差平价，十大区域财阀、合本株社与花本司技师却在行情与公断判例栏里互揭掺水与拖欠尾款。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-10": {
			"code": "NP-10",
			"circulation_scope": "port_international",
			"genre": "maritime_trade",
			"title": "帝国海事与检疫录",
			"foreign_title": "Imperial Lloyd's List / Liste Maritime et Sanitaire",
			"layer": 3,
			"cadence": "日刊（表格式公报）",
			"paper_hex": "#E8EAE6",
			"ink_hex": "#0F2C4C",
			"accent_hex": "#A4161A",
			"ownership_factions": ["interior_police_censorship", "maritime_foreign_consortia"],
			"revenue_factions": ["maritime_foreign_consortia", "zaibatsu_syndicates"],
			"editorial_factions": ["interior_police_censorship", "metrology_rail_technocrats"],
			"distribution_factions": ["metrology_rail_technocrats", "maritime_foreign_consortia"],
			"pressure_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"internal_fault_line": "帝国防疫总署与伦敦劳合社远东代理联合编印：船东和买办每天盯着黄旗/红章列表做套利，谁能左右一张熏蒸放行单就能让对手的标纱船滞期十四天。",
			"linked_nodes": ["node_wusong_maritime_airship_port", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-11": {
			"code": "NP-11",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "帝国理化学士院纪要",
			"foreign_title": "Proceedings of the Imperial Academy / Comptes rendus de l'Académie",
			"layer": 3,
			"cadence": "月刊（技术豁免区）",
			"paper_hex": "#EFECE4",
			"ink_hex": "#181A1B",
			"accent_hex": "#2A4D69",
			"ownership_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"revenue_factions": ["cabinet_finance_bureau", "zaibatsu_syndicates"],
			"editorial_factions": ["academic_medical_cliques"],
			"distribution_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"pressure_factions": ["interior_police_censorship", "three_guilds_technicians"],
			"internal_fault_line": "帝国大学纯学术讲座派与格物院专利实业派在“学界争鸣来函”里公开互撕；警保局因看不懂微分方程，常漏掉附录里夹带的异常温降或气动事故残差。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-12": {
			"code": "NP-12",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "帝国工部建筑杂志",
			"foreign_title": "Journal of Imperial Architecture / Revue d'Architecture Impériale",
			"layer": 3,
			"cadence": "旬刊（附甲种挂籍密页与蓝图插页）",
			"paper_hex": "#ECE9E2",
			"ink_hex": "#262626",
			"accent_hex": "#386641",
			"ownership_factions": ["three_guilds_technicians", "metrology_rail_technocrats"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians"],
			"pressure_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"internal_fault_line": "公开版刊登工部规范与洋行五金广告，甲种密页却发布营造总堂“欠薪吊照黑名单”与工程保险拒保桩号，直接点名制裁岭南安泰等地产财阀。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange"],
		},
		"NP-13": {
			"code": "NP-13",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "杏林柳叶医报",
			"foreign_title": "The Imperial Lancet / La Lancette Impériale",
			"layer": 3,
			"cadence": "半月刊（附市民卫生食历周报）",
			"paper_hex": "#F3F1EB",
			"ink_hex": "#1E2A2F",
			"accent_hex": "#780000",
			"ownership_factions": ["academic_medical_cliques", "interior_police_censorship"],
			"revenue_factions": ["academic_medical_cliques", "zaibatsu_syndicates"],
			"editorial_factions": ["academic_medical_cliques"],
			"distribution_factions": ["interior_police_censorship", "provincial_autonomists"],
			"pressure_factions": ["maritime_foreign_consortia", "dock_underground_networks"],
			"internal_fault_line": "京师帝大医学部细菌镜检派与私立广惠防疫研究所香药测戾派在通信栏针锋相对，帝国防疫总署及内务卫生官僚则左右逢源，在血清采购与铁路检疫令之间平衡两派预算。",
			"linked_nodes": ["node_guandong_rail_quarantine", "node_wusong_maritime_airship_port"],
		},
		"NP-14": {
			"code": "NP-14",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "帝国心灵研究会汇报",
			"foreign_title": "Proceedings of the Imperial SPR / Annales des Sciences Psychiques",
			"layer": 3,
			"cadence": "旬刊/季刊（边缘实证与民俗采集）",
			"paper_hex": "#E7E1D3",
			"ink_hex": "#2C243B",
			"accent_hex": "#6B4E71",
			"ownership_factions": ["academic_medical_cliques", "zaibatsu_syndicates"],
			"revenue_factions": ["maritime_foreign_consortia", "zaibatsu_syndicates"],
			"editorial_factions": ["academic_medical_cliques"],
			"distribution_factions": ["dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "并非高魔法术杂志，而是融合伦敦SPR实证调查与民间疫后心理创伤记录的边缘刊物：一边被帝大驱魅派痛骂装神弄鬼，一边被警保局严审防其泄露旧检疫仓与气动管网事故。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_wusong_maritime_airship_port"],
		},
		"NP-15": {
			"code": "NP-15",
			"circulation_scope": "national",
			"genre": "illustrated_lifestyle",
			"title": "大东画报",
			"foreign_title": "The Great Eastern Illustrated News / Le Monde Illustré d'Orient",
			"layer": 4,
			"cadence": "周刊（定价三角）",
			"price_note": "3角",
			"paper_hex": "#F5F0E6",
			"ink_hex": "#2A2522",
			"accent_hex": "#C85A32",
			"ownership_factions": ["zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "靠百货会社与洋行彩印广告盈利，却雇佣高校书生与在野画师撰稿，一面贩卖文明新装与洁净面巾盒，一面在市井专栏冷嘲热讽检疫洁癖与官僚作派。",
			"linked_nodes": ["node_wusong_maritime_airship_port", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-16": {
			"code": "NP-16",
			"circulation_scope": "national",
			"genre": "literary_criticism",
			"title": "新潮文艺评论",
			"foreign_title": "The New Tide Review / Revue de la Nouvelle Vague",
			"layer": 4,
			"cadence": "月刊",
			"paper_hex": "#F0E9DC",
			"ink_hex": "#2F2925",
			"accent_hex": "#52796F",
			"ownership_factions": ["academic_medical_cliques"],
			"revenue_factions": ["zaibatsu_syndicates", "academic_medical_cliques"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats"],
			"pressure_factions": ["interior_police_censorship", "zaibatsu_syndicates"],
			"internal_fault_line": "在野同人与幕表戏剧人借文艺批评抨击“恶性精密化”与纱厂工时压榨，但书局发行与纸张配给仍受出版托拉斯与图书检阅课双重钳制。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_guandong_rail_quarantine"],
		},
		"NP-17": {
			"code": "NP-17",
			"circulation_scope": "regional_local",
			"genre": "city_evening_tabloid",
			"title": "帝都读卖晚报",
			"foreign_title": "The Capital Yomiuri Evening / Le Figaro du Soir",
			"layer": 4,
			"cadence": "晚刊（带旁注读音）",
			"paper_hex": "#E3D9C0",
			"ink_hex": "#201E1D",
			"accent_hex": "#BC4749",
			"ownership_factions": ["zaibatsu_syndicates", "dock_underground_networks"],
			"revenue_factions": ["zaibatsu_syndicates", "dock_underground_networks"],
			"editorial_factions": ["dock_underground_networks", "three_guilds_technicians"],
			"distribution_factions": ["dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "面向职员、苦力与茶客的小新闻：风俗审查严、政治包袱轻，常被各派系当作放风试探民意或借分类寻人启事传递暗号的白手套渠道。",
			"linked_nodes": ["node_yuzhou_vertical_port", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-18": {
			"code": "NP-18",
			"circulation_scope": "underground_network",
			"genre": "underground_gazette",
			"title": "京畿提塘秘钞",
			"foreign_title": "The Delayed Peking Gazette / La Gazette Noire",
			"layer": 5,
			"cadence": "不定期密售（刻意迟到三个月）",
			"paper_hex": "#DDD0B5",
			"ink_hex": "#2A2622",
			"accent_hex": "#7F1D1D",
			"ownership_factions": ["dock_underground_networks"],
			"revenue_factions": ["provincial_autonomists", "zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["dock_underground_networks", "three_guilds_technicians"],
			"distribution_factions": ["dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "由裁撤的旧制提塘在气动邮管泄压阀截流翻印，无伏字、迟三月；买家反而是各省情报幕僚、外资银行家与失意官僚，彼此既买它的密抄又怕自家丑闻上它的下一期。",
			"linked_nodes": [
				"node_taiyi_datum_and_pneumatic_hub",
				"node_hujiang_yarn_exchange",
				"node_yuzhou_vertical_port",
				"node_guandong_rail_quarantine",
			],
		},
		"NP-19": {
			"code": "NP-19",
			"circulation_scope": "national",
			"genre": "travel_tourism",
			"title": "铁道与山水游览报",
			"foreign_title": "The Railway & Scenic Traveller / Revue des Voyages et Chemins de Fer",
			"layer": 4,
			"cadence": "半月刊（普通版五分 / 附全路时刻表与旅馆名录特刊八分）",
			"price_ordinary": "5分",
			"price_special": "8分",
			"paper_hex": "#F4EFE2",
			"ink_hex": "#1F2A30",
			"accent_hex": "#2A6F68",
			"ownership_factions": ["metrology_rail_technocrats", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia", "provincial_autonomists"],
			"editorial_factions": ["metrology_rail_technocrats", "academic_medical_cliques"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "名义上是铁道特许局、大旅馆与邮船公司合办的观光与时刻表期刊；各省观光局争相隐瞒换轨延误与检疫封锁，行家与记者却专靠它的“临时改道推荐”和“旅馆停业附注”反推疫区与战备调度。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine", "node_yuzhou_vertical_port", "node_wusong_maritime_airship_port"],
		},
		"NP-20": {
			"code": "NP-20",
			"circulation_scope": "national",
			"genre": "financial_journal",
			"title": "银汇与公债周刊",
			"foreign_title": "Eastern Banking & Bond Weekly / Revue Financière et des Emprunts",
			"layer": 3,
			"cadence": "周刊（沪京双城同步印行）",
			"paper_hex": "#F1E9D6",
			"ink_hex": "#1A1D20",
			"accent_hex": "#8C5A2B",
			"ownership_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia", "cabinet_finance_bureau"],
			"editorial_factions": ["cabinet_finance_bureau", "zaibatsu_syndicates"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["provincial_autonomists", "interior_police_censorship"],
			"internal_fault_line": "专注春债贴水、官圆准备金、省债违约率与伦敦/大阪汇水的硬核金融期刊；央行派借它稳定主权公债信用，江海银团与外资汇划行却在附表脚注里暗中披露十七秒平仓差与地方税契风险。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_taiyi_datum_and_pneumatic_hub", "node_wusong_maritime_airship_port"],
		},
		"NP-21": {
			"code": "NP-21",
			"circulation_scope": "national",
			"genre": "national_general",
			"title": "大东申报",
			"foreign_title": "The Ta-Tung Shun Pao",
			"layer": 2,
			"cadence": "日刊（沪埠发刊，全国通行）",
			"paper_hex": "#EAE2CE",
			"ink_hex": "#1B1B1B",
			"accent_hex": "#334E68",
			"ownership_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "沪埠老牌全国大报，商业广告命脉系于江海鼎丰与通商洋行，时评主笔却以自由宪政与省宪公论自居，常在度支部增税或警保删检时以商界来函暗渡批判。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_wusong_maritime_airship_port", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-22": {
			"code": "NP-22",
			"circulation_scope": "national",
			"genre": "illustrated_lifestyle",
			"title": "东方画报",
			"foreign_title": "L'Illustration d'Orient",
			"layer": 4,
			"cadence": "半月刊（铜版画报，定价五角）",
			"price_note": "5角",
			"paper_hex": "#F7F3EA",
			"ink_hex": "#231F20",
			"accent_hex": "#9E472A",
			"ownership_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats", "maritime_foreign_consortia"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "高定价铜版精印画报，靠百货财团与欧陆洋行奢侈品广告支撑，摄影师与版画师却频频把镜头对准工棚、检疫浮标与拆迁街区，令广告部与编委屡起龃龉。",
			"linked_nodes": ["node_wusong_maritime_airship_port", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-23": {
			"code": "NP-23",
			"circulation_scope": "port_international",
			"genre": "maritime_trade",
			"title": "南洋侨商早报",
			"foreign_title": "Nanyang Overseas Merchants Morning Post",
			"layer": 2,
			"cadence": "日刊（港穗与南洋航线同步发行）",
			"paper_hex": "#EDE6D4",
			"ink_hex": "#1B2A2E",
			"accent_hex": "#1E6F5C",
			"ownership_factions": ["provincial_autonomists", "maritime_foreign_consortia"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"distribution_factions": ["maritime_foreign_consortia", "dock_underground_networks"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "岭南安泰侨汇网络与南洋中华总商会共同扶植，一方面呼吁中央给予侨资航运保护关税，另一方面抵制度支部对侨汇批信加征统税。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine", "node_wusong_maritime_airship_port"],
		},
		"NP-24": {
			"code": "NP-24",
			"circulation_scope": "port_international",
			"genre": "maritime_trade",
			"title": "渤海航运与关东商报",
			"foreign_title": "Bohai Shipping & Guandong Commercial Herald",
			"layer": 3,
			"cadence": "日刊（津门—营口—旅大联发）",
			"paper_hex": "#E6E9E8",
			"ink_hex": "#162A3A",
			"accent_hex": "#3B6978",
			"ownership_factions": ["zaibatsu_syndicates", "metrology_rail_technocrats"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["metrology_rail_technocrats", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "津门瀛海与关东兴安在渤海煤豆航运舱位与重轨运价上既合资又互轧，报馆版面常出现津门船东炮轰关东检疫扣船、次日关东矿务反击津门压价的拉锯。",
			"linked_nodes": ["node_guandong_rail_quarantine", "node_wusong_maritime_airship_port"],
		},
		"NP-25": {
			"code": "NP-25",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "塞北关东农矿日报",
			"foreign_title": "Northern Frontier Agriculture & Mining Daily",
			"layer": 2,
			"cadence": "日刊",
			"paper_hex": "#E4DCC8",
			"ink_hex": "#23201E",
			"accent_hex": "#6E473B",
			"ownership_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "metrology_rail_technocrats"],
			"editorial_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "漠南大盛畜牧粮栈与关东兴安矿业资本共同注资，但在垦荒地权与冬季矿工留用问题上，地方议会乡绅与大矿业公司常在社论版公开交锋。",
			"linked_nodes": ["node_guandong_rail_quarantine", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-26": {
			"code": "NP-26",
			"circulation_scope": "regional_local",
			"genre": "financial_journal",
			"title": "长江上游盐冶周报",
			"foreign_title": "Upper Yangtze Salt & Metallurgy Weekly",
			"layer": 3,
			"cadence": "周刊（渝州—自贡—汉口联发）",
			"paper_hex": "#EEE7D6",
			"ink_hex": "#262322",
			"accent_hex": "#8D5B4C",
			"ownership_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"editorial_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"distribution_factions": ["dock_underground_networks", "metrology_rail_technocrats"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "蜀滇天府井盐团与江汉赤燧冶铁系借本报角力盐余留成与矿冶运费，而巴蜀袍哥水口舵把子则通过航运过闸行情表暗中释放封江与加费信号。",
			"linked_nodes": ["node_yuzhou_vertical_port", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-27": {
			"code": "NP-27",
			"circulation_scope": "regional_local",
			"genre": "financial_journal",
			"title": "三晋票汇与煤铁纪事",
			"foreign_title": "Shanxi Remittance & Coal-Iron Chronicle",
			"layer": 3,
			"cadence": "周刊",
			"paper_hex": "#EDE4D0",
			"ink_hex": "#211E1C",
			"accent_hex": "#7A4419",
			"ownership_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"editorial_factions": ["cabinet_finance_bureau", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "三晋汇通票号转型银行后的喉舌，既要替本地煤铁矿主对抗中央统税与窄轨运价，又依赖度支部跨省官圆清算牌照维系全国汇兑网络。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-28": {
			"code": "NP-28",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "西域丝棉与河西商讯",
			"foreign_title": "Western Regions Silk-Cotton & Hexi Commercial Gazette",
			"layer": 2,
			"cadence": "三日刊",
			"paper_hex": "#EAE0C9",
			"ink_hex": "#25201A",
			"accent_hex": "#A66A2C",
			"ownership_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["provincial_autonomists", "metrology_rail_technocrats"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "陇原润泽与瀚海坤舆两大西北财阀共管河西—西域商路行情，但在丝棉原产地定价与跨省关税豁免上分歧尖锐，常借各地商会来电互相拆台。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hujiang_yarn_exchange"],
		},
		"NP-29": {
			"code": "NP-29",
			"circulation_scope": "regional_local",
			"genre": "city_evening_tabloid",
			"title": "沪江纱布与市井晚报",
			"foreign_title": "Hujiang Yarn & City Evening Post",
			"layer": 4,
			"cadence": "晚刊（附午后收市标纱速报）",
			"paper_hex": "#E5DBC4",
			"ink_hex": "#1F1D1B",
			"accent_hex": "#B23A48",
			"ownership_factions": ["zaibatsu_syndicates", "dock_underground_networks"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["dock_underground_networks", "three_guilds_technicians"],
			"distribution_factions": ["dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "专攻沪江收市后三小时的纱布行情与市井花边，青帮发行线与钱庄经纪人借其放风造市，而纱厂女工与技工投稿栏则不断揭露加班扣薪内幕。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_wusong_maritime_airship_port"],
		},
		"NP-30": {
			"code": "NP-30",
			"circulation_scope": "regional_local",
			"genre": "academic_journal",
			"title": "珠江科技与船政月刊",
			"foreign_title": "Pearl River Technology & Naval Engineering Monthly",
			"layer": 3,
			"cadence": "月刊",
			"paper_hex": "#ECECE6",
			"ink_hex": "#172A3A",
			"accent_hex": "#2B6CB0",
			"ownership_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["metrology_rail_technocrats", "provincial_autonomists"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "岭南船政学堂与格物院华南分所合办，力推国产内燃轮机与硬式飞艇坞站国产化，却在进口母机专利费与省营船厂技改预算上遭岭南安泰与洋行夹击。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine", "node_wusong_maritime_airship_port"],
		},
		"NP-31": {
			"code": "NP-31",
			"circulation_scope": "national",
			"genre": "travel_tourism",
			"title": "欧亚陆桥与边疆纪行",
			"foreign_title": "Eurasian Landbridge & Frontier Travelogue",
			"layer": 4,
			"cadence": "月刊（附国际联运时刻与检疫须知）",
			"paper_hex": "#F2ECE0",
			"ink_hex": "#22292F",
			"accent_hex": "#3B7A57",
			"ownership_factions": ["metrology_rail_technocrats", "maritime_foreign_consortia"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"distribution_factions": ["metrology_rail_technocrats", "provincial_autonomists"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "跨省干线特许局与欧陆国际卧车公司联合推广陆桥观光，边疆考察专栏却屡因无意披露关东与河西军管路段测绘细节而遭警保局整页抽撤。",
			"linked_nodes": ["node_guandong_rail_quarantine", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-32": {
			"code": "NP-32",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "劳工之声与厂矿互助报",
			"foreign_title": "Voice of Labor & Industrial Mutual Aid",
			"layer": 4,
			"cadence": "周刊（工坊与矿区合作社发行）",
			"paper_hex": "#E2D7BE",
			"ink_hex": "#1E1A18",
			"accent_hex": "#9B2226",
			"ownership_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"revenue_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["dock_underground_networks", "three_guilds_technicians"],
			"pressure_factions": ["interior_police_censorship", "zaibatsu_syndicates"],
			"internal_fault_line": "由进厂少壮技工、高校社会调查社与厂矿互助会合办，聚焦工伤保险与计件工价；既被财阀列入厂区禁带名单，也因批评旧式行会师徒压榨而与元老派摩擦不断。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange", "node_guandong_rail_quarantine"],
		},
		"NP-33": {
			"code": "NP-33",
			"circulation_scope": "national",
			"genre": "national_general",
			"title": "京津军政与国防评论",
			"foreign_title": "Beijing-Tianjin Military & Defense Review",
			"layer": 2,
			"cadence": "半周刊",
			"paper_hex": "#E8E2D2",
			"ink_hex": "#1B2430",
			"accent_hex": "#7C2D12",
			"ownership_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"revenue_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"editorial_factions": ["metrology_rail_technocrats", "cabinet_finance_bureau"],
			"distribution_factions": ["metrology_rail_technocrats", "interior_police_censorship"],
			"pressure_factions": ["provincial_autonomists", "maritime_foreign_consortia"],
			"internal_fault_line": "帝都与津门军政学界讨论国防预算、重轨动员与硝铵配额的舆论阵地；扩军赤字派与稳健财政派在每一期军债辩论栏里寸土必争。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_guandong_rail_quarantine", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-34": {
			"code": "NP-34",
			"circulation_scope": "national",
			"genre": "illustrated_lifestyle",
			"title": "南国女学与家庭画报",
			"foreign_title": "Southern Women's Education & Home Pictorial",
			"layer": 4,
			"cadence": "半月刊",
			"paper_hex": "#F6EFE6",
			"ink_hex": "#2B2428",
			"accent_hex": "#B55D6D",
			"ownership_factions": ["academic_medical_cliques", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "provincial_autonomists"],
			"pressure_factions": ["interior_police_censorship"],
			"internal_fault_line": "以沪粤女校校友与居家卫生消费广告为根基，表面刊登缝纫、育儿与卫生食历，实则频繁借“女工托儿所”与“婚姻财产权”通信栏推动社会立法改良。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine", "node_hujiang_yarn_exchange"],
		},
		"NP-35": {
			"code": "NP-35",
			"circulation_scope": "national",
			"genre": "national_general",
			"title": "北洋大公报",
			"foreign_title": "L'Impartial du Nord",
			"layer": 2,
			"cadence": "日刊（津门发刊，华北与全国政商必读）",
			"paper_hex": "#EBE4D1",
			"ink_hex": "#191B1E",
			"accent_hex": "#2F4858",
			"ownership_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "津门标榜“不党不私”的全国独立政论大报，虽与津门瀛海及北方银行团有广告与贴现往来，却屡以硬核社论批评内阁赤字公债与警保删检，在京津政界威望极高。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_guandong_rail_quarantine", "node_hujiang_yarn_exchange"],
		},
		"NP-36": {
			"code": "NP-36",
			"circulation_scope": "regional_local",
			"genre": "local_general",
			"title": "江汉实业新报",
			"foreign_title": "Jianghan Industrial News",
			"layer": 2,
			"cadence": "日刊（汉口—武昌—汉阳三镇发行）",
			"paper_hex": "#E7DFCA",
			"ink_hex": "#202020",
			"accent_hex": "#6B3E26",
			"ownership_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "metrology_rail_technocrats"],
			"editorial_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"distribution_factions": ["metrology_rail_technocrats", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "扎根武汉三镇重化与纺纱工业区，江汉赤燧借其游说司氮化肥与钢铁保护关税，而地方技工公会与商帮则借其副刊监督厂矿劳保与长江航道捐税。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange"],
		},
		"NP-37": {
			"code": "NP-37",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "本草医政与公卫旬刊",
			"foreign_title": "Materia Medica, Medical Administration & Public Health Decadaily",
			"layer": 3,
			"cadence": "旬刊",
			"paper_hex": "#F1EFE6",
			"ink_hex": "#1E2B24",
			"accent_hex": "#4F772D",
			"ownership_factions": ["academic_medical_cliques", "interior_police_censorship"],
			"revenue_factions": ["academic_medical_cliques", "zaibatsu_syndicates"],
			"editorial_factions": ["academic_medical_cliques"],
			"distribution_factions": ["interior_police_censorship", "provincial_autonomists"],
			"pressure_factions": ["maritime_foreign_consortia"],
			"internal_fault_line": "聚焦中药标准化提取、公卫防疫行政与香药微雾临床统计；帝国防疫总署官僚、私立广惠防疫研究所与帝大药学部在此就药典准入标准长期论战。",
			"linked_nodes": ["node_guandong_rail_quarantine", "node_beijiangkou_gauge_quarantine", "node_taiyi_datum_and_pneumatic_hub"],
		},
		"NP-38": {
			"code": "NP-38",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "鲁班经纬与堪舆秘录",
			"foreign_title": "The Lu Ban Compendium & Geomantic Miscellany / Recueil Lu Ban d'Arpentage et de Géomancie",
			"layer": 3,
			"cadence": "月刊（附营造尺寸折页与古建堪舆图版）",
			"paper_hex": "#EFE7D6",
			"ink_hex": "#231F1A",
			"accent_hex": "#9E3B2E",
			"ownership_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"revenue_factions": ["zaibatsu_syndicates", "provincial_autonomists", "three_guilds_technicians"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"pressure_factions": ["metrology_rail_technocrats", "interior_police_censorship"],
			"internal_fault_line": "营造世业宗师、古建藏书家与传统堪舆门派依托本刊保存鲁班行规、门光尺法、大宅暗门夹墙构筑、江湖帮会切口掌故与阳宅风水禁忌；但地产财阀借其勘察桩基选址，权度技官斥其杂糅旧俗，而警保局图书课严防刊中实测地脉水文与旧城暗道图说触犯测绘红线。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hujiang_yarn_exchange", "node_hankou_nitrogen_and_spinning", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-39": {
			"code": "NP-39",
			"circulation_scope": "port_international",
			"genre": "philosophy",
			"title": "东西问学",
			"foreign_title": "Studies East and West",
			"layer": 3,
			"founded_on": "1903-03-01",
			"editorial_city": "申江",
			"editors": "四海译书社、留学归国教习与海外通讯员",
			"cadence": "月刊，每月一日",
			"price_fen": 20,
			"paper_hex": "#F7F1E4",
			"ink_hex": "#231F1A",
			"accent_hex": "#744235",
			"ownership_factions": ["academic_medical_cliques", "maritime_foreign_consortia"],
			"revenue_factions": ["zaibatsu_syndicates", "maritime_foreign_consortia"],
			"editorial_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"distribution_factions": ["maritime_foreign_consortia", "three_guilds_technicians"],
			"pressure_factions": ["provincial_autonomists", "interior_police_censorship"],
			"internal_fault_line": "译者主张把译错的地方公开，办学的商董担心外国教席跟着撤资。两派都赞成延聘外师，争的是谁有权重出考题。",
			"linked_nodes": ["node_wusong_maritime_airship_port", "node_taiyi_datum_and_pneumatic_hub", "node_guandong_rail_quarantine"],
		},
		"NP-40": {
			"code": "NP-40",
			"circulation_scope": "national",
			"genre": "philosophy",
			"title": "勉仁学刊",
			"foreign_title": "The Mien Jen Quarterly",
			"layer": 3,
			"founded_on": "1909-03-15",
			"editorial_city": "梁溪",
			"editors": "勉仁教养书院师生、校友助学会",
			"cadence": "季刊，三、六、九、十二月十五日",
			"price_fen": 30,
			"paper_hex": "#F7F1E4",
			"ink_hex": "#231F1A",
			"accent_hex": "#815536",
			"ownership_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"revenue_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"pressure_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"internal_fault_line": "山长许学生平席论学，助学会却要山长一人签署来年保送状。受助学生也有人舍不得取消师保，怕寒门从此无人作保。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-41": {
			"code": "NP-41",
			"circulation_scope": "national",
			"genre": "public_debate",
			"title": "宪政公议",
			"foreign_title": "Constitutional Forum",
			"layer": 3,
			"founded_on": "1908-11-10",
			"editorial_city": "直沽",
			"editors": "直沽公法研究社、省议席旁听人及讼师公会",
			"cadence": "月刊，每月十日",
			"price_fen": 15,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#3D5268",
			"ownership_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"revenue_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"pressure_factions": ["cabinet_finance_bureau", "interior_police_censorship"],
			"internal_fault_line": "主笔赞成内阁遇急先行，代书人要他逐项说明逾期谁能告。也有省议员反对京令，却不准本省短工到场陈词。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-42": {
			"code": "NP-42",
			"circulation_scope": "national",
			"genre": "philosophy",
			"title": "格致与社会",
			"foreign_title": "Science and Society",
			"layer": 3,
			"founded_on": "1914-02-15",
			"editorial_city": "夏口",
			"editors": "格致统计研究班、铁路技师与互济会算员",
			"cadence": "月刊，每月十五日",
			"price_fen": 18,
			"paper_hex": "#F7F1E4",
			"ink_hex": "#231F1A",
			"accent_hex": "#446568",
			"ownership_factions": ["metrology_rail_technocrats", "academic_medical_cliques"],
			"revenue_factions": ["zaibatsu_syndicates", "three_guilds_technicians"],
			"editorial_factions": ["metrology_rail_technocrats", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "metrology_rail_technocrats"],
			"pressure_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"internal_fault_line": "精算师要工厂逐户报伤，工人也要看原账，却拒绝让工头拿到病者姓名。两派相持时，统计课学生尝试只公布班次。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange"],
		},
		"NP-43": {
			"code": "NP-43",
			"circulation_scope": "national",
			"genre": "social_review",
			"title": "劳动界周刊",
			"foreign_title": "The World of Labour",
			"layer": 3,
			"founded_on": "1919-05-03",
			"editorial_city": "申江",
			"editors": "工人读书社、工厂调查会与排字工合股社",
			"cadence": "周刊，星期六",
			"price_fen": 3,
			"paper_hex": "#EDE7D9",
			"ink_hex": "#231F1A",
			"accent_hex": "#8F302C",
			"ownership_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"revenue_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "zaibatsu_syndicates"],
			"internal_fault_line": "社会党读书人主张先立全国工时法，厂里选出的代表怕长约工先得保障，临工从此连表决的资格也没有。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_hankou_nitrogen_and_spinning", "node_guandong_rail_quarantine"],
		},
		"NP-44": {
			"code": "NP-44",
			"circulation_scope": "national",
			"genre": "social_review",
			"title": "互助旬刊",
			"foreign_title": "Mutual Aid",
			"layer": 3,
			"founded_on": "1917-09-05",
			"editorial_city": "夏口",
			"editors": "工读互助团、码头共灶与印刷合作社",
			"cadence": "旬刊，五、十五、二十五日",
			"price_fen": 2,
			"paper_hex": "#EDE7D9",
			"ink_hex": "#231F1A",
			"accent_hex": "#4F6044",
			"ownership_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"revenue_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "zaibatsu_syndicates"],
			"internal_fault_line": "工团派不肯把食堂交给官署，也有人不肯把它交给总工会。出钱者、掌勺者和没有工籍的食客争夺停办权。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_yuzhou_vertical_port"],
		},
		"NP-45": {
			"code": "NP-45",
			"circulation_scope": "regional_local",
			"genre": "social_review",
			"title": "乡建月报",
			"foreign_title": "Village Reconstruction",
			"layer": 3,
			"founded_on": "1915-10-01",
			"editorial_city": "定县",
			"editors": "平民讲习所、村校教员与乡村信用社",
			"cadence": "月刊，每月一日",
			"price_fen": 8,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#816535",
			"ownership_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"revenue_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"pressure_factions": ["zaibatsu_syndicates", "cabinet_finance_bureau"],
			"internal_fault_line": "乡绅愿出本办信用社，佃户要求先查地租。返乡学生赞成清丈，又怕用新簿抹掉寡户只凭邻证保下的水份。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_yuzhou_vertical_port"],
		},
		"NP-46": {
			"code": "NP-46",
			"circulation_scope": "national",
			"genre": "social_review",
			"title": "独立女声",
			"foreign_title": "Women's Independent Review",
			"layer": 3,
			"founded_on": "1918-03-01",
			"editorial_city": "番禺",
			"editors": "女教员同人社、自梳女互济会与女工夜班通讯组",
			"cadence": "半月刊，每月一日、十五日",
			"price_fen": 5,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#873D53",
			"ownership_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"revenue_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"pressure_factions": ["zaibatsu_syndicates", "interior_police_censorship"],
			"internal_fault_line": "校友会要先争参政，缫丝工问没有住址如何入册。编辑为保护来信人用了化名，反被当事人要求恢复真名。",
			"linked_nodes": ["node_beijiangkou_gauge_quarantine", "node_hujiang_yarn_exchange"],
		},
		"NP-47": {
			"code": "NP-47",
			"circulation_scope": "regional_local",
			"genre": "religion_society",
			"title": "善堂纪事",
			"foreign_title": "Records of the Benevolent Halls",
			"layer": 3,
			"founded_on": "1893-01-01",
			"editorial_city": "金陵",
			"editors": "道院善堂、义冢董事与施粥街坊合办",
			"cadence": "月刊，每月一日",
			"price_fen": 6,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#785937",
			"ownership_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"revenue_factions": ["zaibatsu_syndicates", "provincial_autonomists"],
			"editorial_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"pressure_factions": ["cabinet_finance_bureau", "zaibatsu_syndicates"],
			"internal_fault_line": "董事要刻捐户全衔以便续募，经手人怕遗属不肯再来。有人为信仰施舍，也有人为了死后能和家人葬在一处。",
			"linked_nodes": ["node_yuzhou_vertical_port", "node_hankou_nitrogen_and_spinning"],
		},
		"NP-48": {
			"code": "NP-48",
			"circulation_scope": "national",
			"genre": "religion_society",
			"title": "行愿",
			"foreign_title": "Practice and Vow",
			"layer": 3,
			"founded_on": "1913-02-15",
			"editorial_city": "钱塘",
			"editors": "钱塘居士刻经会、律学僧与书画习艺所",
			"cadence": "月刊，每月十五日",
			"price_fen": 12,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#90512B",
			"ownership_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"revenue_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"pressure_factions": ["provincial_autonomists", "zaibatsu_syndicates"],
			"internal_fault_line": "在家弟子要老师继续教图画音乐，出家人却不愿以往日声名劝募。另一位僧人追问，印善书所欠的刻工钱能否也算布施。",
			"linked_nodes": ["node_hujiang_yarn_exchange", "node_wusong_maritime_airship_port"],
		},
		"NP-49": {
			"code": "NP-49",
			"circulation_scope": "national",
			"genre": "religion_society",
			"title": "邻人",
			"foreign_title": "Our Neighbour",
			"layer": 3,
			"founded_on": "1910-01-09",
			"editorial_city": "夏口",
			"editors": "青年会工人部、华人教会读书班与义校毕业生",
			"cadence": "双周刊，隔周星期日",
			"price_fen": 4,
			"paper_hex": "#EDE7D9",
			"ink_hex": "#231F1A",
			"accent_hex": "#3B5875",
			"ownership_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"revenue_factions": ["maritime_foreign_consortia", "provincial_autonomists"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "maritime_foreign_consortia"],
			"pressure_factions": ["cabinet_finance_bureau", "zaibatsu_syndicates"],
			"internal_fault_line": "教员坚持礼拜出于自愿，董事拿出席数向海外募款。信徒工人要求工场给星期日休息，也为不愿进礼堂的同伴争薪。",
			"linked_nodes": ["node_hankou_nitrogen_and_spinning", "node_wusong_maritime_airship_port"],
		},
		"NP-50": {
			"code": "NP-50",
			"circulation_scope": "regional_local",
			"genre": "religion_society",
			"title": "天方学讯",
			"foreign_title": "Letters from the Western Schools",
			"layer": 3,
			"founded_on": "1912-09-01",
			"editorial_city": "兰台",
			"editors": "河湟经堂教员、商路译员与新学塾董事",
			"cadence": "月刊，每月一日",
			"price_fen": 8,
			"paper_hex": "#F2EDDF",
			"ink_hex": "#231F1A",
			"accent_hex": "#276557",
			"ownership_factions": ["provincial_autonomists", "academic_medical_cliques"],
			"revenue_factions": ["zaibatsu_syndicates", "three_guilds_technicians"],
			"editorial_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"distribution_factions": ["provincial_autonomists", "three_guilds_technicians"],
			"pressure_factions": ["cabinet_finance_bureau", "provincial_autonomists"],
			"internal_fault_line": "经师主张守住原典，通商译员嫌旧译名出了城便无人能懂。女塾教员反过来要求两边解释，为什么她只能旁听译课。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_beijiangkou_gauge_quarantine"],
		},
		"NP-51": {
			"code": "NP-51",
			"circulation_scope": "national",
			"genre": "philosophy",
			"title": "问俗",
			"foreign_title": "Customs and Inquiry",
			"layer": 3,
			"founded_on": "1916-03-20",
			"editorial_city": "长安",
			"editors": "民俗访录社、乡塾教员和反迷信讲演团",
			"cadence": "季刊，三、六、九、十二月二十日",
			"price_fen": 16,
			"paper_hex": "#F7F1E4",
			"ink_hex": "#231F1A",
			"accent_hex": "#73416A",
			"ownership_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"revenue_factions": ["academic_medical_cliques", "three_guilds_technicians"],
			"editorial_factions": ["academic_medical_cliques", "provincial_autonomists"],
			"distribution_factions": ["three_guilds_technicians", "provincial_autonomists"],
			"pressure_factions": ["interior_police_censorship", "cabinet_finance_bureau"],
			"internal_fault_line": "破迷信讲员要揭穿收钱的假托，采风人要先问当事人究竟信什么。两人都不愿意让县署拿采访簿直接开罚。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_yuzhou_vertical_port"],
		},
		"NP-52": {
			"code": "NP-52",
			"circulation_scope": "national",
			"genre": "public_debate",
			"title": "讲坛公录",
			"foreign_title": "The Public Rostrum",
			"layer": 3,
			"founded_on": "1919-04-20",
			"editorial_city": "直沽",
			"editors": "巡讲速记员公社、车站书摊和各埠夜校",
			"cadence": "周刊，星期日",
			"price_fen": 2,
			"paper_hex": "#EDE7D9",
			"ink_hex": "#231F1A",
			"accent_hex": "#874435",
			"ownership_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"revenue_factions": ["three_guilds_technicians", "zaibatsu_syndicates"],
			"editorial_factions": ["three_guilds_technicians", "academic_medical_cliques"],
			"distribution_factions": ["three_guilds_technicians", "dock_underground_networks"],
			"pressure_factions": ["interior_police_censorship", "provincial_autonomists"],
			"internal_fault_line": "讲师要求先校发言，速记员主张保留说错话的那一刻。没有买票的人把追问写在车票背面，也能排到头栏。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hujiang_yarn_exchange"],
		},
		"SP-01": {
			"code": "SP-01",
			"circulation_scope": "national",
			"genre": "academic_journal",
			"title": "地学与水文专刊",
			"foreign_title": "Monographs on Geography & Hydrology / Cahiers de Géographie et d'Hydrologie",
			"layer": 3,
			"cadence": "季刊（附流域水文与地形测绘折页）",
			"paper_hex": "#EFECE2",
			"ink_hex": "#1B262C",
			"accent_hex": "#2E6F95",
			"ownership_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"revenue_factions": ["cabinet_finance_bureau", "provincial_autonomists"],
			"editorial_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"distribution_factions": ["academic_medical_cliques", "metrology_rail_technocrats"],
			"pressure_factions": ["interior_police_censorship", "zaibatsu_syndicates"],
			"internal_fault_line": "由理化学士院地学部与中央权度仲裁院水文科合编，详载长江/珠江水文、矿脉勘测与跨省平差基准；因折页附图常触及军用测绘保密与盐冶/水电财团选址，每逢付印必遭多方游说与抽图。",
			"linked_nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_yuzhou_vertical_port", "node_beijiangkou_gauge_quarantine"],
		},
	}


static func get_contested_incidents() -> Dictionary:
	return {
		"inc_1922_spring_parity_squeeze": {
			"id": "inc_1922_spring_parity_squeeze",
			"title": "承宪十一年春·北江口润尺平差与沪江标纱十七秒夹缝连环风波",
			"date_window": "1922年4月（地下秘钞于1922年7月补录）",
			"nodes": [
				"node_taiyi_datum_and_pneumatic_hub",
				"node_beijiangkou_gauge_quarantine",
				"node_hujiang_yarn_exchange",
			],
			"factions_involved": [
				"cabinet_finance_bureau",
				"metrology_rail_technocrats",
				"provincial_autonomists",
				"zaibatsu_syndicates",
				"maritime_foreign_consortia",
				"interior_police_censorship",
				"dock_underground_networks",
			],
			"ground_truth": "度支部扩军公债吃紧，联合权度技官在春季《跨省平差换算册》里将南岭润尺贴差由2.6%压至1.8%；南岭省议会立即叫停北江口换装站扩建，并默许海港检疫系扣留江南鼎丰商社‘协丰轮’八千件标纱施压；沪江市场趁势异动，外资洋行与本地钱庄利用正午17秒双历夹缝电报抢跑对冲，警保局连夜抽版删稿，而气动三号管同时发生廿分迟滞与孤本平差附表字迹漂移（I-03）。",
			"press_coverage": ["NP-04", "NP-05", "NP-07", "NP-09", "NP-18"],
		},
		"inc_1922_hankou_valve_lockout": {
			"id": "inc_1922_hankou_valve_lockout",
			"title": "汉口司氮三号厂与精纺塔联控阀停机仲裁案",
			"date_window": "1922年5月",
			"nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange"],
			"factions_involved": [
				"zaibatsu_syndicates",
				"three_guilds_technicians",
				"metrology_rail_technocrats",
				"academic_medical_cliques",
			],
			"ground_truth": "赤燧财阀私用廉价甘蔗浆纸板冒充桐油纹板供应鼎丰精纺塔，同时鼎丰拖欠钦天监世业户季度校时费致相位漂移0.04秒，引发四座精纺塔骤停；公断处启封工商部密库图纸裁定七三定责，格物院与通济合本公会趁机推广防错黄铜纹板与技股合流合同。",
			"press_coverage": ["NP-09", "NP-12", "NP-11", "NP-04"],
		},
		"inc_1922_guandong_mai_dispute": {
			"id": "inc_1922_guandong_mai_dispute",
			"title": "关东重轨夏季检疫令与“测戾指数 vs 镜检确证”行政权之争",
			"date_window": "1922年6月—7月",
			"nodes": ["node_guandong_rail_quarantine", "node_wusong_maritime_airship_port"],
			"factions_involved": [
				"academic_medical_cliques",
				"interior_police_censorship",
				"provincial_autonomists",
				"dock_underground_networks",
				"maritime_foreign_consortia",
			],
			"ground_truth": "内务部帝国防疫总署采纳私立广惠防疫研究所的戾气气象指数（MAI>7.5即启动铁路微雾检疫），遭京师帝大医学部抗议越权；与此同时，关东检疫带通行证被矿区把头高价仿制，走私劳工专列事故被警保局按暴雪脱轨压下。",
			"press_coverage": ["NP-13", "NP-02", "NP-06", "NP-10", "NP-18"],
		},
	}


static func get_ideological_currents() -> Dictionary:
	return {
		"mobian_technocrats": {
			"id": "mobian_technocrats",
			"name": "墨辩格致派（技术官僚与产业合理化思潮）",
			"historical_parallels": [
				"1923年（承宪十二年）东亚科玄论战“科学派”（丁文江/实证科学救国）",
				"1920年代日本革新官僚与理化学研究所（RIKEN）产学研体制",
				"魏玛德国“产业合理化”（Rationalisierung）与泰勒制科学管理",
			],
			"core_doctrine": "主张在大疫造成青壮年丁口缺口后，必须以统一权度、统计核算、标准轨距与工业合理化消除制度摩擦，反对将国家预算与司法标准建立在模糊惯例之上。",
			"institutional_arenas": ["农商部权度局与统计局", "铁道总局与司氮化工系统", "高等文官乙科（技术官僚）考试委员会"],
			"aligned_factions": ["metrology_rail_technocrats", "zaibatsu_syndicates", "academic_medical_cliques"],
			"press_arenas": ["NP-01", "NP-04", "NP-09", "NP-11", "NP-12", "NP-39", "NP-42", "NP-43", "NP-51", "NP-52"],
			"internal_debate": {
				"axis": "国家统制计划派 vs 财团/理研市场合理化派",
				"summary": "中央工部与铁道官僚主张由国家强制划一轨距、回潮率与劳工工时标准；格物院与商埠实业技官则主张以专利授权、行业标准委员会和股份激励实现渐进合理化，反对行政一刀切。",
			},
		},
		"gongyang_constitutionalists": {
			"id": "gongyang_constitutionalists",
			"name": "公羊释宪派（国家法人与宪政紧急权法学派）",
			"historical_parallels": [
				"明治—大正日本美浓部达吉“国家法人说/机关说”与公法学派",
				"旧制末叶至承宪初年今文经学“托古改制”与梁启超立宪国家主义",
				"1920年代欧陆公法（魏玛宪法第48条紧急敕令权与责任内阁边界）",
			],
			"core_doctrine": "将现代国家法人理论与传统经世公法结合，主张以宪法活解释、责任内阁与紧急敕令权维系统一关税、国债信用与跨省铁道调度，反对各省借自治将中央架空为松散邦联。",
			"institutional_arenas": ["太政咨议院法制局", "内阁法制院与财政公债司", "帝国大学法学部（公法门）与大理院宪政庭"],
			"aligned_factions": ["cabinet_finance_bureau", "interior_police_censorship", "academic_medical_cliques"],
			"press_arenas": ["NP-01", "NP-02", "NP-04", "NP-06", "NP-10", "NP-41", "NP-52"],
			"internal_debate": {
				"axis": "责任内阁宪政开明派 vs 枢密紧急敕令强权派",
				"summary": "帝大公法教授与内阁开明派强调紧急敕令须受议会事后追认与新闻舆论监督；枢密院与警保系统中的强硬派则频繁援引“非常时期”扩大行政裁量与新闻删检权。",
			},
		},
		"guwen_archivalists": {
			"id": "guwen_archivalists",
			"name": "古文通志派（实证考据与历史法学程序派）",
			"historical_parallels": [
				"旧制末叶至承宪初年古文经学与“六经皆史”实证史学（章太炎/实证考据传统）",
				"德国萨维尼（Savigny）历史法学派与习惯法实证主义",
				"近代行政法院（平政院）与审计院的程序法定主义与档案核销制",
			],
			"core_doctrine": "坚持“无征不信、程序法定”，反对以抽象数学模型或宏大释宪话术凌驾既有地契、驿程旧档、行业成约与审计程序，在行政诉讼与预算核销中充当制约行政扩权的制度刹车片。",
			"institutional_arenas": ["平政院（行政诉讼庭）", "审计院档案核销科", "国史馆与修律馆"],
			"aligned_factions": ["provincial_autonomists", "academic_medical_cliques", "three_guilds_technicians"],
			"press_arenas": ["NP-04", "NP-05", "NP-07", "NP-11", "NP-12", "NP-39", "NP-40", "NP-41", "NP-45", "NP-46", "NP-47", "NP-48", "NP-50", "NP-51"],
			"internal_debate": {
				"axis": "现代行政法程序宪政派 vs 保守旧档乡例派",
				"summary": "受过欧陆行政法训练的平政院与审计院学者主张用公开判例和档案核查约束官僚越权；部分旧派馆阁编修与地方遗老则偏向以旧例抵制一切现代商法与劳工改革。",
			},
		},
		"mianren_humanists": {
			"id": "mianren_humanists",
			"name": "勉仁教养派（人文教养主义与司法情理裁量派）",
			"historical_parallels": [
				"1923年（承宪十二年）东亚科玄论战“玄学/人生观派”（张君劢/梁漱溟现代新儒家）",
				"大正日本“教养主义”（Kyōyōshugi）与高校人文公共舆论圈",
				"近代大陆法系司法“情理酌减权”与反纯粹功利主义社会立法思潮",
			],
			"core_doctrine": "承认科学与工业的必要，但反对将活人、劳工尊严与刑事量刑彻底简化为工时、热值与效率指标；主张通过文官教养面试、司法情理裁量与报刊副刊公共讨论守住社会伦理底线。",
			"institutional_arenas": ["帝国大学教养部与新式书院", "大理院民刑合议庭", "各大报自由论坛与文艺副刊"],
			"aligned_factions": ["academic_medical_cliques", "three_guilds_technicians", "provincial_autonomists"],
			"press_arenas": ["NP-04", "NP-05", "NP-13", "NP-15", "NP-16", "NP-40", "NP-42", "NP-43", "NP-44", "NP-45", "NP-46", "NP-47", "NP-48", "NP-49", "NP-50", "NP-52"],
			"internal_debate": {
				"axis": "学院清流教养派 vs 介入工潮与社会立法改良派",
				"summary": "书院名宿与象牙塔教授偏重士君子修养与司法个案救济，警惕卷入街头工潮；年轻一代副刊主笔与法曹则主张将人文关怀落实为工厂法、工伤赔付与最低工价立法。",
			},
		},
		"provincial_federalists": {
			"id": "provincial_federalists",
			"name": "省宪联治派（联省自治与地方分权宪政思潮）",
			"historical_parallels": [
				"1920–1923年东亚联省自治运动（《湖南省宪法》、粤宪、浙宪实践）",
				"德意志帝国/魏玛联邦制下的邦国财政权与地方议会博弈",
				"近代通商口岸商会自治（上海总商会/广州商团）与内陆乡治运动",
			],
			"core_doctrine": "主张以成文省宪与省际协定明确中央与地方事权边界，保卫地方关余留成、省营铁路、港口检疫自主与商事仲裁权，反对中央借统一标准名义向地方转嫁军费与公债赤字。",
			"institutional_arenas": ["湘粤沪川各省议会与省宪法院", "省际关税与路政协定委员会", "通商口岸总商会与地方商团"],
			"aligned_factions": ["provincial_autonomists", "zaibatsu_syndicates", "maritime_foreign_consortia", "dock_underground_networks"],
			"press_arenas": ["NP-05", "NP-06", "NP-07", "NP-08", "NP-17", "NP-18", "NP-39", "NP-41", "NP-44", "NP-45", "NP-46", "NP-49", "NP-50"],
			"internal_debate": {
				"axis": "商埠契约自由贸易派（沪/粤/津） vs 内陆乡治保丁保护派（湘/川/晋）",
				"summary": "沿海商埠自治派推崇现代会计审计、跨省商法与外贸流通，只反中央抽血；内陆乡治派则担忧商埠资本抽干疫后农耕青壮劳力，主张以地方乡约、保甲与过境厘金构筑双层防线。",
			},
		},
	}


static func get_ideological_clashes() -> Dictionary:
	return {
		"clash_1922_science_vs_humanism_civil_service": {
			"id": "clash_1922_science_vs_humanism_civil_service",
			"title": "壬戌科玄论战与高等文官铨叙改制之争",
			"historical_basis": "对标1923年东亚科玄论战与大正日本高等文官考试制度改革——争论不在抽象玄学殿堂，而直接落在文官录用标准、工厂工时定额与大理院量刑准则上。",
			"currents_involved": ["mobian_technocrats", "mianren_humanists", "guwen_archivalists", "gongyang_constitutionalists"],
			"nodes": ["node_taiyi_datum_and_pneumatic_hub", "node_hankou_nitrogen_and_spinning"],
			"press_arenas": ["NP-04", "NP-05", "NP-11", "NP-16", "NP-40", "NP-42", "NP-52"],
			"institutional_outcome": "内阁在公羊释宪派斡旋下达成典型议会式妥协：乙科技术官僚增考工业统计与流行病核算，甲科行政/司法官保留30%教养策问面试，大理院采纳损失算表但保留法官情理酌减权。",
		},
		"clash_1922_emergency_decree_vs_provincial_charter": {
			"id": "clash_1922_emergency_decree_vs_provincial_charter",
			"title": "中央紧急敕令、国家法人说与省宪财税边界之争",
			"historical_basis": "对标明治—大正“机关说”公法辩论、魏玛紧急权争议与1920–1923年湘粤联省自治——各方围绕8.5%棉纱回潮罚则、北江口换轨费与春债担保展开行政诉讼与财政博弈。",
			"currents_involved": ["gongyang_constitutionalists", "provincial_federalists", "guwen_archivalists", "mobian_technocrats"],
			"nodes": ["node_hujiang_yarn_exchange", "node_beijiangkou_gauge_quarantine", "node_taiyi_datum_and_pneumatic_hub"],
			"press_arenas": ["NP-01", "NP-04", "NP-05", "NP-07", "NP-18", "NP-41"],
			"institutional_outcome": "联省自治派联合古文通志派在平政院提起程序诉讼，援引旧路契与口岸商约冻结部分罚则；中央则借春债展期与干线调度迫使沿海商埠在清算接口上让步，形成动态分肥僵局。",
		},
		"clash_1922_rationalization_vs_guild_and_labor": {
			"id": "clash_1922_rationalization_vs_guild_and_labor",
			"title": "产业合理化、财阀统制与三行会劳工立法之争",
			"historical_basis": "对标1920年代东亚与欧洲工业化进程中的泰勒制推行、行会转型与早期工厂法/劳资仲裁博弈——技术标准之争直接转化为车间计件工资、定检停工与报刊舆论撕裂。",
			"currents_involved": ["mobian_technocrats", "mianren_humanists", "provincial_federalists", "guwen_archivalists"],
			"nodes": ["node_hankou_nitrogen_and_spinning", "node_hujiang_yarn_exchange", "node_wusong_maritime_airship_port"],
			"press_arenas": ["NP-05", "NP-09", "NP-12", "NP-17", "NP-18", "NP-43", "NP-44", "NP-46"],
			"institutional_outcome": "财团与部分技术官僚推进机械定额与无行会雇佣，却触发三行会技师联合停保、行业牌照黑名单制裁与副刊舆论反弹；省议会与商会不得不介入调停，推动《商埠工厂定检与计件公示暂行条例》草案。",
		},
	}


static func get_court_coalitions() -> Dictionary:
	return {
		"coalition_coastal_mercantile": {
			"id": "coalition_coastal_mercantile",
			"name": "商埠轻纺与外贸金融朝堂同盟",
			"historical_analogue": "类比大正日本宪政会/三菱海运金融系与承宪初年江浙财团国会游说派",
			"industrial_advantage": "江海轻纺（棉纱/丝织）、商业银行押汇、远洋航运与通商口岸期货清算",
			"member_factions": ["zaibatsu_syndicates", "provincial_autonomists", "maritime_foreign_consortia"],
			"ideological_currents": ["provincial_federalists", "gongyang_constitutionalists"],
			"court_objectives": [
				"压低原棉与精密纺机进口关税，争取航运与海险补贴法案",
				"在权度仲裁院保住9.0%旧约回潮宽限与沪江清算独立窗口",
				"通过议会预算审核牵制扩军赤字公债，维持银纱硬通货汇率稳定",
			],
			"press_levers": ["NP-05", "NP-07", "NP-09", "NP-10"],
		},
		"coalition_inland_heavy_industry": {
			"id": "coalition_inland_heavy_industry",
			"name": "内陆重化、矿冶与干线铁路朝堂同盟",
			"historical_analogue": "类比大正日本政友会/三井矿冶与“我田引铁”扩路派、承宪初年汉冶萍/关东重工系",
			"industrial_advantage": "汉口司氮合成氨、内陆煤铁矿冶、重型机械制造与寒带粮栈重轨运能",
			"member_factions": ["zaibatsu_syndicates", "provincial_autonomists", "cabinet_finance_bureau", "metrology_rail_technocrats"],
			"ideological_currents": ["mobian_technocrats", "gongyang_constitutionalists"],
			"court_objectives": [
				"利用中央主权外债担保发行干线铁路与重化扩产公债",
				"推动高保护关税与8.5%全国统一工业标准，挤压沿海买办与洋货份额",
				"争夺干线铁路特许状、硝铵军民配额与关余基础设施拨款",
			],
			"press_levers": ["NP-01", "NP-04", "NP-06", "NP-11"],
		},
		"coalition_guild_civic_reform": {
			"id": "coalition_guild_civic_reform",
			"name": "三行会、学界清流与平政宪政制衡同盟",
			"historical_analogue": "类比大正普选/劳工立法改良派、承宪初年平政院/审计院法政清流与实业行会联盟",
			"industrial_advantage": "精密纺机纹板、高压司氮阀门维保、机械母钟检修、科研专利授权与中小合本株社",
			"member_factions": ["three_guilds_technicians", "academic_medical_cliques", "provincial_autonomists"],
			"ideological_currents": ["mianren_humanists", "guwen_archivalists", "provincial_federalists"],
			"court_objectives": [
				"借平政院行政诉讼与审计院档案核销，否决未经议会追认的越权特许状与密税",
				"推动《商埠工厂定检与计件公示条例》，保护三行会技工维保权与中小合本资本",
				"守住高等文官教养面试与大理院情理裁量底线，反对两大寡头垄断朝堂立法",
			],
			"press_levers": ["NP-04", "NP-05", "NP-12", "NP-13", "NP-16", "NP-18"],
		},
	}


static func get_court_coalition(coalition_id: String) -> Dictionary:
	return get_court_coalitions().get(coalition_id, {})


static func get_ideological_current(current_id: String) -> Dictionary:
	return get_ideological_currents().get(current_id, {})


static func get_ideological_clash(clash_id: String) -> Dictionary:
	return get_ideological_clashes().get(clash_id, {})


static func get_currents_for_faction(faction_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var currents := get_ideological_currents()
	for cid in currents.keys():
		var aligned: Array = currents[cid].get("aligned_factions", [])
		if faction_id in aligned:
			out.append(str(cid))
	return out


static func get_currents_for_press(press_code: String) -> PackedStringArray:
	var out := PackedStringArray()
	var currents := get_ideological_currents()
	for cid in currents.keys():
		var arenas: Array = currents[cid].get("press_arenas", [])
		if press_code in arenas:
			out.append(str(cid))
	return out


static func get_clashes_for_current(current_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var clashes := get_ideological_clashes()
	for clid in clashes.keys():
		var involved: Array = clashes[clid].get("currents_involved", [])
		if current_id in involved:
			out.append(str(clid))
	return out


static func get_faction(faction_id: String) -> Dictionary:
	return get_factions().get(faction_id, {})


static func get_node(node_id: String) -> Dictionary:
	return get_contested_nodes().get(node_id, {})


static func get_press_taxonomy() -> Dictionary:
	return {
		"circulation_scopes": ["national", "regional_local", "port_international", "underground_network"],
		"genres": [
			"official_gazette",
			"national_general",
			"local_general",
			"financial_journal",
			"maritime_trade",
			"academic_journal",
			"travel_tourism",
			"illustrated_lifestyle",
			"literary_criticism",
			"philosophy",
			"social_review",
			"religion_society",
			"public_debate",
			"city_evening_tabloid",
			"underground_gazette",
		],
	}


static func get_press_by_genre(genre: String) -> PackedStringArray:
	var out := PackedStringArray()
	var presses := get_press_ecosystem()
	for code in presses.keys():
		if str(presses[code].get("genre", "")) == genre:
			out.append(str(code))
	return out


static func get_press_by_scope(scope: String) -> PackedStringArray:
	var out := PackedStringArray()
	var presses := get_press_ecosystem()
	for code in presses.keys():
		if str(presses[code].get("circulation_scope", "")) == scope:
			out.append(str(code))
	return out


static func get_press(press_code: String) -> Dictionary:
	return get_press_ecosystem().get(press_code, {})


static func get_incident(incident_id: String) -> Dictionary:
	return get_contested_incidents().get(incident_id, {})


static func get_factions_at_node(node_id: String) -> PackedStringArray:
	var node := get_node(node_id)
	var out := PackedStringArray()
	if node.is_empty():
		return out
	for fid in node.get("contesting_factions", []):
		out.append(str(fid))
	return out


static func get_press_stakeholders(press_code: String) -> PackedStringArray:
	var press := get_press(press_code)
	var seen: Dictionary = {}
	var out := PackedStringArray()
	if press.is_empty():
		return out
	for key in [
		"ownership_factions",
		"revenue_factions",
		"editorial_factions",
		"distribution_factions",
		"pressure_factions",
	]:
		for fid in press.get(key, []):
			var s := str(fid)
			if not s.is_empty() and not seen.has(s):
				seen[s] = true
				out.append(s)
	return out


static func get_nodes_for_faction(faction_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var nodes := get_contested_nodes()
	for nid in nodes.keys():
		var arr: Array = nodes[nid].get("contesting_factions", [])
		if faction_id in arr:
			out.append(str(nid))
	return out


static func get_press_for_node(node_id: String) -> PackedStringArray:
	var out := PackedStringArray()
	var presses := get_press_ecosystem()
	for code in presses.keys():
		var arr: Array = presses[code].get("linked_nodes", [])
		if node_id in arr:
			out.append(str(code))
	return out


static func validate_all() -> Dictionary:
	var errors: PackedStringArray = []
	var factions := get_factions()
	var nodes := get_contested_nodes()
	var presses := get_press_ecosystem()
	var incidents := get_contested_incidents()

	# 1. Every faction must have an internal schism, distinct industrial_advantage, and reference valid nodes.
	if bool(CENTRAL_COURT_ROLE.get("has_monolithic_industrial_ministry", true)):
		errors.append("CENTRAL_COURT_ROLE must enforce has_monolithic_industrial_ministry == false")
	for fid in factions.keys():
		var f: Dictionary = factions[fid]
		if str(f.get("industrial_advantage", "")).strip_edges().is_empty():
			errors.append("Faction missing industrial_advantage: %s" % fid)
		var schism: Dictionary = f.get("internal_schism", {})
		if str(schism.get("axis", "")).strip_edges().is_empty():
			errors.append("Faction missing internal_schism.axis: %s" % fid)
		if str(schism.get("summary", "")).strip_edges().is_empty():
			errors.append("Faction missing internal_schism.summary: %s" % fid)
		for nid in f.get("primary_nodes", []):
			if not nodes.has(str(nid)):
				errors.append("Faction %s references unknown node: %s" % [fid, str(nid)])

	# 2. Every contested node must have >= 4 contesting factions and valid press links.
	for nid in nodes.keys():
		var n: Dictionary = nodes[nid]
		var cf: Array = n.get("contesting_factions", [])
		if cf.size() < 4:
			errors.append("Node %s has fewer than 4 contesting factions (%d)" % [nid, cf.size()])
		for fid in cf:
			if not factions.has(str(fid)):
				errors.append("Node %s references unknown faction: %s" % [nid, str(fid)])
		for pcode in n.get("press_fulcrums", []):
			if not presses.has(str(pcode)):
				errors.append("Node %s references unknown press: %s" % [nid, str(pcode)])

	# 3. Every newspaper (NP-01..NP-52 + SP-01) must be a multi-faction fulcrum (>= 3 distinct factions
	#    across ownership/revenue/editorial/distribution/pressure) and have an internal fault line.
	var tax := get_press_taxonomy()
	var valid_scopes: Array = tax.get("circulation_scopes", [])
	var valid_genres: Array = tax.get("genres", [])
	if presses.size() != 53:
		errors.append("Expected 53 standardized presses (NP-01..NP-52 + SP-01), got %d" % presses.size())
	for code in presses.keys():
		var p: Dictionary = presses[code]
		if not (str(p.get("circulation_scope", "")) in valid_scopes):
			errors.append("Press %s has invalid circulation_scope" % code)
		if not (str(p.get("genre", "")) in valid_genres):
			errors.append("Press %s has invalid genre" % code)
		if str(p.get("internal_fault_line", "")).strip_edges().is_empty():
			errors.append("Press %s missing internal_fault_line" % code)
		var stakeholders := get_press_stakeholders(str(code))
		if stakeholders.size() < 3:
			errors.append("Press %s is too siloed (only %d stakeholder factions)" % [code, stakeholders.size()])
		for fid in stakeholders:
			if not factions.has(fid):
				errors.append("Press %s references unknown faction: %s" % [code, fid])
		for nid in p.get("linked_nodes", []):
			if not nodes.has(str(nid)):
				errors.append("Press %s references unknown node: %s" % [code, str(nid)])

	# 4. Every incident must span >= 2 nodes, >= 4 factions, and >= 4 newspapers.
	for iid in incidents.keys():
		var inc: Dictionary = incidents[iid]
		if (inc.get("nodes", []) as Array).size() < 2:
			errors.append("Incident %s must span >= 2 nodes" % iid)
		if (inc.get("factions_involved", []) as Array).size() < 4:
			errors.append("Incident %s must involve >= 4 factions" % iid)
		if (inc.get("press_coverage", []) as Array).size() < 4:
			errors.append("Incident %s must be covered by >= 4 presses" % iid)
		for nid in inc.get("nodes", []):
			if not nodes.has(str(nid)):
				errors.append("Incident %s unknown node: %s" % [iid, str(nid)])
		for fid in inc.get("factions_involved", []):
			if not factions.has(str(fid)):
				errors.append("Incident %s unknown faction: %s" % [iid, str(fid)])
		for pcode in inc.get("press_coverage", []):
			if not presses.has(str(pcode)):
				errors.append("Incident %s unknown press: %s" % [iid, str(pcode)])

	# 5. Every ideological current must have historical parallels, internal debate, >= 2 aligned factions & press arenas.
	var currents := get_ideological_currents()
	var clashes := get_ideological_clashes()
	if currents.size() != 5:
		errors.append("Expected 5 historically grounded ideological currents, got %d" % currents.size())
	for cid in currents.keys():
		var c: Dictionary = currents[cid]
		if (c.get("historical_parallels", []) as Array).size() < 2:
			errors.append("Current %s must specify >= 2 real historical_parallels" % cid)
		var debate: Dictionary = c.get("internal_debate", {})
		if str(debate.get("axis", "")).strip_edges().is_empty() or str(debate.get("summary", "")).strip_edges().is_empty():
			errors.append("Current %s missing internal_debate" % cid)
		if (c.get("aligned_factions", []) as Array).size() < 2:
			errors.append("Current %s must span >= 2 aligned_factions" % cid)
		for fid in c.get("aligned_factions", []):
			if not factions.has(str(fid)):
				errors.append("Current %s references unknown faction: %s" % [cid, str(fid)])
		for pcode in c.get("press_arenas", []):
			if not presses.has(str(pcode)):
				errors.append("Current %s references unknown press: %s" % [cid, str(pcode)])

	# 6. Every ideological clash must involve >= 3 currents, >= 2 nodes, and >= 3 press arenas.
	for clid in clashes.keys():
		var cl: Dictionary = clashes[clid]
		if str(cl.get("historical_basis", "")).strip_edges().is_empty():
			errors.append("Clash %s missing historical_basis" % clid)
		if (cl.get("currents_involved", []) as Array).size() < 3:
			errors.append("Clash %s must involve >= 3 ideological currents" % clid)
		for cid in cl.get("currents_involved", []):
			if not currents.has(str(cid)):
				errors.append("Clash %s references unknown current: %s" % [clid, str(cid)])
		for nid in cl.get("nodes", []):
			if not nodes.has(str(nid)):
				errors.append("Clash %s references unknown node: %s" % [clid, str(nid)])
		for pcode in cl.get("press_arenas", []):
			if not presses.has(str(pcode)):
				errors.append("Clash %s references unknown press: %s" % [clid, str(pcode)])

	# 7. Court coalitions (Taisho/Constitutional-era clearinghouse politics) must validate all references.
	var coalitions := get_court_coalitions()
	if coalitions.size() < 3:
		errors.append("Expected >= 3 rival court coalitions, got %d" % coalitions.size())
	for coid in coalitions.keys():
		var co: Dictionary = coalitions[coid]
		if str(co.get("industrial_advantage", "")).strip_edges().is_empty():
			errors.append("Coalition %s missing industrial_advantage" % coid)
		if (co.get("court_objectives", []) as Array).size() < 2:
			errors.append("Coalition %s must specify >= 2 concrete court_objectives" % coid)
		for fid in co.get("member_factions", []):
			if not factions.has(str(fid)):
				errors.append("Coalition %s unknown faction: %s" % [coid, str(fid)])
		for cid in co.get("ideological_currents", []):
			if not currents.has(str(cid)):
				errors.append("Coalition %s unknown current: %s" % [coid, str(cid)])
		for pcode in co.get("press_levers", []):
			if not presses.has(str(pcode)):
				errors.append("Coalition %s unknown press: %s" % [coid, str(pcode)])

	return {
		"ok": errors.is_empty(),
		"errors": errors,
		"faction_count": factions.size(),
		"node_count": nodes.size(),
		"press_count": presses.size(),
		"incident_count": incidents.size(),
		"ideological_current_count": currents.size(),
		"ideological_clash_count": clashes.size(),
		"court_coalition_count": coalitions.size(),
	}
