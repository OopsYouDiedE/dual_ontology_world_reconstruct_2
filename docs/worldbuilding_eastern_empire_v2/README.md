# 东方帝国（承宪十一年 / 1922）世界观与全报系设计总套件（v3.4 历史文献考据 + 统一架构 + 区域思潮卷 + v2 专题库）

> **严格隔离声明**：本目录（`docs/worldbuilding_eastern_empire_v2/`）全部为**架空世界观、配套历史背景考据与报刊视觉/制度设计资料**，与纯真实历史档案库 `docs/knowledge_base/` 严格隔离，严禁混入 `docs/knowledge_base/`。

## 一、权威入口（v3.4 统一多方博弈架构 · 含漠北/黑水东海滨主权、山川省界要道驻军、大博弈与背景板化公理）

自 v3.3–v3.5 重构起，全帝国统一收口至单一纪年（**承宪十一年 / 1922**，大瘟疫发生于 1880 年代末期）、单一货币单位（**官圆**）、**低魔现实工业帝国（`low_magic_peripheral`）**、**漠北/瀚海与黑水/东海滨完整主权**、**山川经济自治行省 + 中央直辖要道驻军网**、**十大区域财阀集团**、**中亚/现巴基斯坦/东南亚大博弈**、**苏联共产主义“高张力背景板”定调**及 **53 份全帝国标准报刊（`NP-01`–`NP-52` + `SP-01`）**（严禁使用现代省名指代西域，一律称“西域”）：

- **v3.4 统一架构总纲**：[`00_unified_multifaction_empire_architecture_v3.md`](./00_unified_multifaction_empire_architecture_v3.md)
- **十大财阀总图谱与报刊勘误总表**：[`20_ten_regional_zaibatsu_atlas_and_press_realignment.md`](./20_ten_regional_zaibatsu_atlas_and_press_realignment.md)
- **全帝国 53 份报刊登记总表与名城商道图谱**：[`26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md`](./26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md)
- **v3.4 真实历史背景文献档案库（10 份）**：[`../knowledge_base/12_regional_and_geopolitical_historical_sources/`](../knowledge_base/12_regional_and_geopolitical_historical_sources/)（已并入真实历史知识库）
- **Godot 核心体系代码**：`framework/documents/EmpireSystemSchema.gd`
- **报纸数据结构与目录**：`framework/documents/NewspaperIssueData.gd`、`framework/documents/NewspaperCatalog.gd`（完整保留 1900 沉睡学院旧报零回归，新增 4 份 1922 四月同日三报与七月迟发秘钞）
- **无头自动化测试**：`tests/framework/empire_press_system_test.gd`

联邦虚都是独立新建的首都，不是北京（幽州／蓟门）。城市选址与具体迁都时间尚未确定：见总纲 §5.1。

### 单一事实源（SSOT）归口总表

| 设定维度 | 唯一权威文件（SSOT） | 约束说明 |
| :--- | :--- | :--- |
| 纪年、货币、九大势力、七大节点、虚都法理与全局公理 | `00_unified_multifaction_empire_architecture_v3.md` + `EmpireSystemSchema.gd` | 承宪十一年（1922）、1880年代末大疠、官圆、无省籍联邦虚都、三行牌照垄断、商业标纱汇票 |
| 全帝国 53 份报刊编号总表（`NP-01`–`NP-52` + `SP-01`） | `EmpireSystemSchema.gd` + `26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md` | 唯一报刊 ID 登记表；区分 `NP-15`《大东画报》（3角周刊）与 `NP-22`《东方画报》（5角半月刊） |
| 报刊命名法典、审查伏字与视觉 UI 规范 | `10_imperial_press_ecosystem_naming_codex_and_ui_spec.md` | 专管英法日命名法典、伏字/红戳/埋草与纸色排版规范，不另立重复 ID 总表 |
| 全国十大区域财阀总图谱 | `20_ten_regional_zaibatsu_atlas_and_press_realignment.md` | 唯一十大财阀主表（安泰财阀归入江海/岭南商埠与外贸侨资系） |
| 国家度量衡、历法授时与大地测绘 | `08_metrology_timekeeping_geodesy_and_financial_press.md` | 唯一主管机关为**中央权度与观象授时署**（`钦天监世业户`仅为三行会钟表行会） |
| 低魔物理上限、吹哨人与无限之城转场公理 | `25_systemic_risk_whistleblowers_and_infinite_city.md` + `23_scientific_visionaries_and_xinxue_counterculture.md` | `low_magic_peripheral` 边界；将致命“观测即编译”/魂版降格为民间传闻 |
| 1922 文艺遗产、书画润格与八大建筑地标 | `24_arts_literature_and_architectural_heritage.md` | 唯一 1922 建筑与文艺名录（无光学有声电影，为默片配现场念白师） |
| 真实历史考据与区域文献底稿（`HR01`–`HR10`） | `docs/knowledge_base/12_regional_and_geopolitical_historical_sources/` | 纯史料隔离库，禁止混入架空设定 |

## 二、v3.4 真实历史背景文献档案库（已迁入 `docs/knowledge_base/12_regional_and_geopolitical_historical_sources/`）

> 严格基于真实清末民国方志、社会调查、英国与日本近代政治/工运/女权原著法案、大博弈外交档案及历史政治地理学名著编纂，为全套世界书提供可溯源的历史锚点与 v3.4 推演依据。

| 文件名 | 专题调研内容 | 核心真实文献与 v3.4 锚点 |
| :--- | :--- | :--- |
| `HR01_core_regions_republican_sources.md` | 民国江海、岭南、京津、江汉核心区风土文献 | 《清稗类钞》《中华全国风俗志》《上海指南》《北平生活费之分析》《夏口县志》《北戴河海滨志略》《庐山志》 |
| `HR02_shanxi_gansu_xiyu_republican_sources.md` | 民国山西、甘肃宁夏与西域风土文献 | 《太谷县志》《山西票号史》《朔方道志》《中国的西北角》、清末《西域图志》、谢彬《西域游记》、扎吉德教育与敦煌护窟史料 |
| `HR03_sichuan_yunnan_monan_republican_sources.md` | 民国四川云南与内蒙古漠南风土文献 | 《自流井记》《川盐纪要》、个旧砂丁与石龙坝水电、滇越铁路、《禄村农田》、《绥远通志稿》《王同春开发河套记》、大盛魁印票 |
| `HR04_outer_mongolia_outer_manchuria_sources.md` | 外蒙古与外东北历史地理文献及 1922 完整主权推演 | 《朔方备乘》《筹蒙刍议》《止室笔记》《外蒙古近世史》《西伯利东偏纪要》、吴大澂勘界奏疏、海参崴“百万庄”与双海口推演 |
| `HR05_britain_ideology_labor_feminism_sources.md` | 近代英国政治思潮、劳工立法、社会调查与平权文献 | 费边社、韦伯夫妇、科尔基尔特社会主义、霍布豪斯、布思与朗特里贫困调查、1833–1919 工厂/矿山/国民保险法、NUWSS/WSPU 与 1918 参政法 |
| `HR06_japan_taisho_democracy_labor_feminism_sources.md` | 明治—大正日本政治思潮、大正民主、工运与女权文献 | 美浓部达吉、吉野作造、河上肇《贫乏物语》、山川均、友爱会、1911《工厂法》、贺川丰彦、平冢雷鸟《青鞜》、新妇人协会与全国水平社 |
| `HR07_great_game_central_asia_pakistan_sources.md` | 中亚与现巴基斯坦方向大博弈文献与 1922 战略推演 | 霍普柯克、拉铁摩尔、马继业/彼得罗夫斯基喀什噶尔档案、荣赫鹏、薛福成日记、1891 坎巨提交涉档、1895 帕米尔协定、巴斯马奇与开伯尔铁路 |
| `HR08_great_game_southeast_asia_nanyang_sources.md` | 东南亚与南洋大博弈文献与 1922 南向战略推演 | 温雄飞《南洋华侨通史》、滇缅界务与片马档、达维斯《云南》、1903《滇越铁路章程》、暹罗等距外交、陈嘉庚/陆佑/张弼士/陈慈黉侨商档案 |
| `HR09_natural_provinces_and_chokepoint_garrisons.md` | “山川形便”经济省界与中央交通要道驻军史料及架构 | 顾祖禹《读史方舆纪要》、康有为/梁启超/张相文/翁文灏/胡焕庸缩省文献、周振鹤理论、八旗/北洋/护路军/要塞司令部史料与全国架构表 |
| `HR10_soviet_communism_background_comparative_sources.md` | 苏联革命外溢、工业社会缓冲机制与“背景板化”研究 | 两次《加拉罕宣言》、共产国际二大提纲、远东共和国、NEP 与罗素论战、英日德美 1920s 工业社会四大缓冲阀与 v3.4 定调红线 |

## 三、v3.3 区域风土、十大财阀、社会保障与思潮扩展卷（11–20）

> 基于 1910s–1920s 真实地方县志记闻、旅游资源与近代工业推演编写，完整补全全国十大区域财阀、长期贫困带与七大社会平权抗争（贫民保障、工人劳保、社会爱老、消灭童工、八小时工作制、教育平权、男女平权）、全国铁道巡回演讲网及影响力巨大的思想家书院。

| 文件名 | 专题内容 | 核心覆盖要点 |
| :--- | :--- | :--- |
| `11_region_shanxi_zaibatsu_and_customs.md` | 山西（三晋）风土推演、晋商煤铁财阀与劳工抗争 | 正太/同蒲准窄换装、晋恒—保晋系、晋祠/五台/云冈旅游、炭窑童工抗争、三晋实学讲习所 |
| `12_region_gansu_ningxia_zaibatsu_and_customs.md` | 甘肃与宁夏（陇宁/河西）风土、水利皮毛财阀与贫民保障 | 引黄水电提灌、敦煌/沙坡头干线旅游、陇兴/河套兴水财阀、西海固赈济与天课义仓、皋兰实学书院 |
| `13_region_xiyu_zaibatsu_and_customs.md` | 西域（天山南北）风土、绿洲棉矿财阀与教育平权 | 水泥坎儿井与多语交易所、欧亚丝路特快、天昆实业联营、废债役与地毯童工查禁、北庭格致书院 |
| `14_region_monan_mongolia_zaibatsu_and_customs.md` | 内蒙古（漠南/阴山/河套）风土、旅蒙财阀与牧区社会保障 | 漠南干线贯通包头、洗毛冷链与白云鄂博早期勘探、大盛元系、勒勒车流动学堂与牧区合作社、青山实学书院 |
| `15_region_northeast_zaibatsu_and_customs.md` | 东北（关东/辽沈松黑）风土、重工粮油财阀与工人运动 | 寒带集中供暖、大豆化工与新闻纸霸权、辽沈兴业财团、“冰泉特快”、抚顺/本溪工运、松辽工学书院 |
| `16_region_sichuan_yunnan_zaibatsu_and_customs.md` | 四川与云南（巴蜀—滇黔）风土、盐矿财阀与消灭童工斗争 | 石龙坝水电与立体山城索道、自贡氯碱与云锡、川滇通济系、消灭个旧砂丁童工斗争、锦江新蜀书院 |
| `17_region_coastal_and_heartland_customs_tourism.md` | 江海、岭南、京津与江汉核心区风土、旅游现代化与贫民窟抗争 | 四大核心区摩登风土、西湖/庐山/泰山/北戴河铁道旅游、沿海—内陆产业链博弈、都会棚户区女工抗争、`NP-19` 样本 |
| `18_labor_rights_communism_and_social_welfare.md` | 长期贫困带、劳工保护、消灭童工与社会平权斗争总史 | 结构性贫困地图、四大改良/抗争力量谱系、七大社会议题 1915–1922 制度拉锯与跨阵营案例 |
| `19_ideological_bloom_lecture_tours_and_academies.md` | 社会思潮百花齐放、全国巡回演讲网与七大思想家书院 | 八大民间思潮全景、铁道巡讲与速记电传机制、七大独立书院画像、两场全国思想大交锋实录 |
| `20_ten_regional_zaibatsu_atlas_and_press_realignment.md` | 帝国十大区域财阀全景总图谱与 v3.3 报刊/公理勘误总表 | 十大财阀双表对照、统一市场纳什均衡模型、劳资分化、核心报刊重校准与 `01`–`10` 勘误表（全 53 份总表见 `EmpireSystemSchema.gd` 与 `26_`） |

## 四、v2 专题素材库（01–10 背景、礼俗、器物与版式参考）

> 下述 10 篇保留作视觉版式、风物细节与行会/生活史参考；凡涉及年号、权力结构、魔力上限或单一派系归属的早期写法，一律以 `00_unified_multifaction_empire_architecture_v3.md` 与 `EmpireSystemSchema.gd` 为准。

| 文件名 | 专题内容 | 配套报刊标准编号映射 | 篇幅 |
| :--- | :--- | :--- | :--- |
| `01_ideology_constitutionalism_and_political_press.md` | 宪政法统思潮与中央/省宪大报版式参考 | 《帝都时报》(NP-04)、《岭南卫报》(NP-07) | 289 行 / 45.4 KB |
| `02_occultism_psychical_science_and_esoteric_press.md` | 格物灵学与测微学会刊版式参考（v3 已降格为低魔边缘现象） | 《帝国心灵研究会汇报》(NP-14)、《帝国理化学士院纪要》(NP-11) | 254 行 / 41.4 KB |
| `03_guilds_zaibatsu_and_trade_association_press.md` | 三行世业、财阀商社与行业协会报参考 | 《帝国工部建筑杂志》(NP-12)、《东洋经济新报》(NP-09) | 242 行 / 37.0 KB |
| `04_regional_powers_autonomy_and_local_press.md` | 地方议会、帮会网络与地方大/晚/黑报参考 | 《岭南卫报》(NP-07)、《西京每日新闻》(NP-08)、《京畿提塘秘钞》(NP-18) | 232 行 / 43.9 KB |
| `05_society_post_plague_customs_and_lifestyle_press.md` | 后瘟疫日常礼俗与卫生/生活画报参考 | 《杏林柳叶医报》(NP-13)、《大东画报》(NP-15) | 252 行 / 38.0 KB |
| `06_literature_arts_architecture_and_cultural_press.md` | 文学艺术建筑流派与文艺副刊参考 | 《江海公论新报》(NP-05)、《新潮文艺评论》(NP-16) | 255 行 / 35.6 KB |
| `07_science_academia_riken_and_scientific_press.md` | 学士院、医学院与科学医卫公报参考 | 《帝国理化学士院纪要》(NP-11)、《杏林柳叶医报》(NP-13) | 237 行 / 39.8 KB |
| `08_metrology_timekeeping_geodesy_and_financial_press.md` | 度量衡、授时测绘与金融行情表参考 | 《帝国官报》(NP-01)、《东洋经济新报》(NP-09) | 264 行 / 40.8 KB |
| `09_global_influence_diplomacy_and_bilingual_maritime_press.md` | 国际标准、洋行海运与涉外检疫报参考 | 《帝都时报》(NP-04)、《帝国海事与检疫录》(NP-10) | 245 行 / 44.0 KB |
| `10_imperial_press_ecosystem_naming_codex_and_ui_spec.md` | 帝国报刊英法日命名法典、审查伏字与视觉 UI 规范 | 命名/伏字/红戳/UI 规范（全 53 份报刊 `NP-01`–`NP-52` + `SP-01` 登记总表见 `EmpireSystemSchema.gd` 与 `26_`） | 286 行 / 37.3 KB |

## 五、v3.5 深度专题扩展与无限之城总卷（21–26）

> 覆盖工业生态治理、食安与铁路黑产、科学先知与心学反文化、建筑与文艺遗产、系统性风险与冬至无线电耦合异变（无限之城转场公理），以及帝国名城港埠特产与青藏高原商道报系图谱。

| 文件名 | 专题内容 | 核心覆盖要点 |
| :--- | :--- | :--- |
| `21_ecology_pollution_and_environmental_governance.md` | 工业生态、流域污染与环境治理体系 | 枕木伐一补四与杂酚油防腐、淮河水患博弈、江汉冶炼烟害与大冶土地补偿、苯胺潜伏期津贴、喀斯特重金属胶体与稻田还原环境 |
| `22_food_safety_counterfeits_and_railway_underworld.md` | 食品安全、假药伪钞与铁路灰区黑产 | 百丈路界×省界防区灰区、生石膏掺白玉粉、米浆掺奶与化验室贿赂博弈、假药三层暴利与假 606 针剂、坡道红灯响墩劫车案 |
| `23_scientific_visionaries_and_xinxue_counterculture.md` | 科学先知群像与“心学/致知派”反文化 | 沈观澜气候外推、陆枢衡铜木继电残局机、谢澄斋提神散药理、周素心；致知派与察心会、安西青露与洋金花定神酊配伍边界 |
| `24_arts_literature_and_architectural_heritage.md` | 帝国文学艺术、书画润格与八大建筑遗产 | 严衡之/祝南山等五大建筑师、书画润格体系、虚都议事堂/沪江摩擦桩筏板/永明城花岗岩深基/庭州夯土钢混角柱/乌尔嘎冻土塔等八大地标 |
| `25_systemic_risk_whistleblowers_and_infinite_city.md` | 系统性风险、吹哨人档案与无限之城转场公理 | 许承谟/韦克勤/林素仪三线吹哨、17 秒结算差、湿电池环路自激与 12 孔地址帧、承宪十一年冬至 72 小时窗口、0.17 秒电报早到与封楼事故掩体 |
| `26_imperial_cities_ports_specialties_and_qinghai_tibet_press_atlas.md` | 帝国名城港埠特产与青藏高原商道报系图谱 | 全国名城通商口岸物产索引、川青藏茶马与高原驿站商道、全帝国 53 份报刊（`NP-01`–`NP-52` + `SP-01`）登记总表 |

## 审校备查（非正典）

- [第五轮史料与报刊核查](审校/第五轮核查.md)
- [东方帝国社会样貌缺口首轮](审校/东方帝国社会样貌缺口首轮.md)
- [谁有权说这是迷信？弘一的铜模字、信教自由论争与沪江夜学拟稿](审校/谁有权说这是迷信.md)
- [晚清至民国的思想流派与论战 · 36题、人物回读与史料](审校/晚清民国思想流派与论战.md)
- [承宪十一年以后的思想分流 · 五派、七院与三代人的条件推演](审校/承宪十一年以后思想分流推演.md)
