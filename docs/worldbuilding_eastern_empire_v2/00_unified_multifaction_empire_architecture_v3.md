# 东方帝国多方博弈与报业支点统一架构（v3 · 代码实装总纲）

> **权威性说明**：本文件为东方帝国（民国十一年 / 1922）世界观与报业生态的 **v3 统一权威架构**，已直接编码实装至 Godot 框架代码 `framework/documents/EmpireSystemSchema.gd` 与 `framework/documents/NewspaperCatalog.gd`，并通过无头测试 `tests/framework/empire_press_system_test.gd` 校验。原 `01`–`10` 篇 v2 专题档案保留作视觉、礼俗与风物素材库，凡涉及年号、政治权力结构、异常魔力上限或报刊立场归属者，一律以本文件及 `EmpireSystemSchema.gd` 为准。

---

## 一、针对 v2 十维切割与高魔玄幻化的四项核心重构原则

1. **打破十维切割，建立共享博弈节点（De-siloing）**
   - 废除 v2 各篇各自为政的十个孤立维度与混乱纪年（`中元`/`宪政`/`太一纪元`/`大历`等），统一收口至单一纪年 **民国十一年（1922）**。
   - 不再按“政治/经济/科学/宗教/地方”分章单写，而是以 **7 个现实战略咽喉节点**为骨架，每个节点同时汇集 **4–6 方势力**围绕具体利益（公债利率、1435mm/1067mm 轨距换装、棉纱 8.5%/9.0% 公定回潮率、检疫滞港费、17 秒清算差、行会定检权）实时拉锯。
2. **同一份报纸作为多方共同支点（Multi-Faction Fulcrum Press）**
   - 废除“一派一报”的纸片人设定。全帝国 18 份标准报刊（`NP-01`–`NP-18`）全部按五维控制向量建模：`ownership_factions`（资本控股）、`revenue_factions`（广告与订阅金主）、`editorial_factions`（编辑采编立场）、`distribution_factions`（发行与报贩通路）、`pressure_factions`（检阅、诉讼或黑市施压），并显式标注 `internal_fault_line`（报社内部张力线）。
   - 结果：同一期报纸的头版、二版财团广告、副刊公开信与检阅伏字之间天然存在撕裂与互相拆台，玩家必须跨版、跨报交叉核验。
3. **废除铁板一块的阵营，引入体系内激烈争斗（Internal Schisms）**
   - 全部 9 大现实势力均内置 `internal_schism`：中央财政内部有“保外债信用派”与“印钞救急派”之争；自治省内部有“财政强硬扣关派”与“出口商务实放行派”之争；警保检阅系统内部有“查禁立威派”与“借黑报放风反制财部派”之争；财团、三行会、学界与码头帮会无一铁板一块。
4. **保留五大原设思潮派系，但交锋方式彻底对齐真实近现代史（v3.1 双层架构）**
   - 原 v2 设计的**五大宪政与思想派系**（墨辩格致派、公羊释宪派、古文通志派、勉仁教养派、省宪联治派）本身具有很强的历史原型，v3.1 予以完整保留并写入 `EmpireSystemSchema.get_ideological_currents()`，但剥离“浮空隐藏帝都”“用岁差凭空改铁路里程”“玄幻朝堂辩经”等脱离现实的桥段。
   - 所有思潮交锋均落地于 **1910s–1920s 真实东亚与欧陆宪政工业史的制度场域**：议会与预算审批、高等文官铨叙试科目权、平政院行政诉讼与审计院档案核销、大理院量刑情理裁量、省宪与国宪的关税/轨距/检疫分权，以及各大报“自由论坛”与“副刊”的公开笔战。
   - **异常上限**：严格锁定为 `low_magic_peripheral`（低魔、边缘化、可被官僚话术归档为常规工业/气象/行政事故），无缝衔接游戏现有规则（`T-04`、`I-03`、`I-04`、`A-07`）。

---

## 一之二、五大真实历史原型思潮及其现实交锋（`get_ideological_currents()` / `get_ideological_clashes()`）

五大思潮不是与现实脱节的“铁板政党”，而是**跨越多方机构、各自内部存在路线争论、并通过具体法案/诉讼/报刊交锋**的制度性思潮网络：

| 思潮 ID | 思潮名称 | 真实 1910s–1920s 历史原型对标 | 现实制度场域 | 思潮内部争论（`internal_debate`） |
| :--- | :--- | :--- | :--- | :--- |
| `mobian_technocrats` | 墨辩格致派 | 1923 民国科玄论战“科学派”（丁文江）、日本革新官僚与理研（RIKEN）、魏玛德国“产业合理化” | 权度统计局、铁道与司氮系统、高等文官乙科试 | 国家统制计划派 vs 财团/理研市场合理化派 |
| `gongyang_constitutionalists` | 公羊释宪派 | 明治—大正美浓部达吉“国家法人/机关说”、梁启超立宪国家主义、魏玛第48条紧急敕令权 | 太政咨议院法制局、内阁法制院、帝大公法门 | 责任内阁宪政开明派 vs 枢密紧急敕令强权派 |
| `guwen_archivalists` | 古文通志派 | 清末民初古文实证史学（章太炎）、德国萨维尼历史法学派、平政院与审计院程序法定主义 | 平政院（行政诉讼）、审计院档案核销、修律馆 | 现代行政法程序宪政派 vs 保守旧档乡例派 |
| `mianren_humanists` | 勉仁教养派 | 1923 科玄论战“人生观派”（张君劢/梁漱溟）、大正“教养主义”、大陆法系司法情理酌减权 | 帝大教养部、大理院民刑庭、各大报自由论坛与副刊 | 学院清流教养派 vs 介入工潮与社会立法改良派 |
| `provincial_federalists` | 省宪联治派 | 1920–1923 民国联省自治（湘宪/粤宪/浙宪）、德意志联邦财政分权、口岸商会自治 | 各省议会与省宪法院、省际路税协定、口岸总商会 | 商埠契约自由贸易派（沪/粤） vs 内陆乡治保丁派（湘/川） |

### 三大真实历史型制度交锋（`get_ideological_clashes()`）
1. `clash_1922_science_vs_humanism_civil_service`（壬戌科玄论战与高等文官铨叙改制之争）：围绕乙科统计考试与甲科教养面试权重、大理院是否采纳机械损失算表展开，最终在议会与内阁达成典型制度妥协。
2. `clash_1922_emergency_decree_vs_provincial_charter`（中央紧急敕令、国家法人说与省宪财税边界之争）：公羊释宪派援引国家法人紧急权推行统一回潮率与干线调度，省宪联治派联合古文通志派在平政院援引旧路契与口岸商约提起程序诉讼反制。
3. `clash_1922_rationalization_vs_guild_and_labor`（产业合理化、财阀统制与三行会劳工立法之争）：泰勒制/机械定额推行触发三行会技师锁机与副刊舆论反弹，迫使省议会与商会起草工厂定检与计件公示条例。

---

## 二、九大现实势力及其内部裂痕（`EmpireSystemSchema.get_factions()`）

| 势力 ID | 名称 | 核心筹码 | 体系内部争斗（`internal_schism`） |
| :--- | :--- | :--- | :--- |
| `cabinet_finance_bureau` | 枢密财政与公债司 | 关余分配、春债发行、金本位储备 | 外债信用硬派 vs 财政贴水通胀派 |
| `metrology_rail_technocrats` | 权度局与铁道技术官僚 | 1435mm 干线调度、8.5% 回潮标准、母钟授时 | 标准统一教条派 vs 一线工务妥协派 |
| `interior_police_censorship` | 内务警保与新闻检阅处 | 刊号查禁、伏字删改、口岸巡捕 | 严厉查禁派 vs 借黑报放风争预算派 |
| `provincial_autonomists` | 联省自治与地方议会 | 省营 1067mm 窄轨、地方护路捐、省立检疫章 | 财政强硬扣关派 vs 省内出口商务实派 |
| `zaibatsu_syndicates` | 江海与实业财团银团 | 纱交清算、春季押汇、大报控股与广告 | 金融套利买办派 vs 实业纱厂保产派 |
| `three_guilds_technicians` | 三行会与高阶技师团 | 精纺机定检、气动阀维护、营造蓝图签章 | 老派师徒行规派 vs 新式工团计件维权派 |
| `academic_medical_cliques` | 帝国学士院与医卫学界 | 检疫科学背书、理化检测报告、高校期刊 | 依附官费实验室派 vs 独立公信力派 |
| `maritime_foreign_consortia` | 涉外洋行与海运保险团 | 劳合社承保标准、租界仲裁、远洋航线 | 坚持外商治外标准派 vs 华洋合股妥协派 |
| `dock_underground_networks` | 码头帮口与提塘黑报网 | 报贩发行线、夜间驳运、废单窃密流转 | 帮口走私盈利派 vs 底层报贩与抄录人 |

---

## 三、七大共享多方博弈节点（`EmpireSystemSchema.get_contested_nodes()`）

| 节点 ID | 节点名称 | 同时介入势力数 | 现实博弈焦点 | 低魔异常伪装口径 |
| :--- | :--- | :---: | :--- | :--- |
| `node_hujiang_yarn_exchange` | 沪江纱布交易所与清算室 | 5 | 8.5% vs 9.0% 回潮率、17 秒平仓差、押汇展期 | 继电器触点氧化与经线换算误差（`I-03`） |
| `node_beijiangkou_gauge_quarantine` | 北江口换轨与联合检疫枢纽 | 5 | 1435mm/1067mm 倒装费、二次熏蒸与护路捐 | 货棚江雾返潮与 20 分钟周期湿痕（`T-04`） |
| `node_taiyi_datum_and_pneumatic_hub` | 太一经纬基准站与气动中枢 | 5 | 帝国母钟授时权威、公文气动管废单泄密 | 铜阀潮湿阻滞 0.3 秒与暗室纸页串行（`I-03`） |
| `node_hankou_nitrogen_and_spinning` | 汉口司氮厂与精纺联合区 | 4 | 合成氨高压阀定检停工、资方扣薪与行会锁厂 | 高压表读数漂移归因于蒸汽冷凝（`A-07`） |
| `node_yuzhou_vertical_port` | 渝州山城缆索与雾港转运站 | 4 | 缆车配重检修权、地方盐税与晚报黑市流言 | 江雾穿制服轮廓与廊道静步避让（`I-04`） |
| `node_guandong_rail_quarantine` | 关东干线寒带检疫与粮栈 | 4 | 麦价统购、寒带疫防封锁与外资铁路联运 | 冻土沉降与煤油灯焰骤暗（`A-07`） |
| `node_wusong_maritime_airship_port` | 吴淞海空联运锚塔与十号码头 | 5 | 滞港优先费、租界/华界水域交叉与无单夜卸 | 雾期灯塔折射与海盐结晶滞后（`I-04`） |

---

## 四、三起跨节点连环危机与四报罗生门实装

`EmpireSystemSchema.get_contested_incidents()` 定义了 3 起跨节点危机：
- `inc_1922_spring_parity_squeeze`（民国十一年春·纱交回潮与十七秒平仓挤兑案）—— **已实装为 4 份可玩报纸**
- `inc_1922_hankou_valve_lockout`（汉口司氮高压阀定检锁厂案）
- `inc_1922_guandong_mai_dispute`（关东检疫粮栈统购与走私纠纷）

### 已接入 `NewspaperCatalog.gd` 的 4 份 1922 多方博弈可玩报纸（同日四报罗生门）
- `ISSUE_IMPERIAL_TIMES_4812`（`NP-04`《帝都时报》）：头版力挺财部 8.5% 统一标准，二版却并列刊出银团“按 9.0% 旧约展期”广告与警保伏字（`××`/`○○`）。
- `ISSUE_JIANGHAI_CHRONICLE_2891`（`NP-05`《江海公论新报》）：控股财团与外资保险团施压内阁，同报副刊却刊出三行会技师公开信揭露资方车间压秤克扣，并含吴淞夜卸伏字（`△△`）。
- `ISSUE_LINGNAN_GUARDIAN_4219`（`NP-07`《岭南卫报》）：省议会以北江口滞留反制中央抽税，二版却曝光广肇丝茶商会反弹与省立医学院检疫官反对“检疫章变税章”的抗议（含护路税伏字 `□□`）。
- `ISSUE_DELAYED_GAZETTE_094`（`NP-18`《京畿提塘秘钞》）：还原 `××`/`○○` 原件，揭露利用 17 秒时间差做空沪江春纱的三家匿名户头竟同时横跨京官、省代表与财团买办，并揭示警保系统内部“放风派”纵容黑报流通的现实博弈。

---

## 五、代码入口与验证方式

- **核心结构模型**：`res://framework/documents/EmpireSystemSchema.gd`（`get_factions()`, `get_contested_nodes()`, `get_press_ecosystem()`, `get_contested_incidents()`, `get_factions_at_node()`, `get_press_stakeholders()`, `validate_all()`）
- **报纸数据结构**：`res://framework/documents/NewspaperIssueData.gd`（向后兼容扩展 `press_code`, `incident_id`, `node_ids`, `stakeholder_factions`, `censorship_stamps`, `fuseji_markers`）
- **可玩报纸目录**：`res://framework/documents/NewspaperCatalog.gd`（完整保留 `ISSUE_METRO_047` 与 `ISSUE_ACADEMY_012` 零回归，新增 4 份 1922 跨方报纸及按节点/势力/事件反查接口）
- **无头回归测试**：`res://tests/framework/empire_press_system_test.gd`
