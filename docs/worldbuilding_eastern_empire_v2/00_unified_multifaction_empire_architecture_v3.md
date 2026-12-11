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
4. **去玄幻化，回归低魔现实工业帝国（Low-Magic Realpolitik）**
   - 彻底删除玄幻小说式的“朝堂墨辩 vs 勉仁”二元法统辩经、浮空都城、晶体化眼球与“观测即编译”类施法设定。
   - 政治博弈完全落地于 1910s–1920s 工业化帝国的财政赤字、铁路轨距、海关检疫、银团押汇与行会劳资冲突。
   - 异常现象严格限定为 `low_magic_peripheral`（低魔、边缘化、可被官僚话术伪装为工程/潮湿/仪表损耗的局部异常），无缝衔接游戏核心规则（`T-04` 20 分钟返潮周期、`I-03` 离线纸本微移、`I-04` 礼貌漠视、`A-07` 先检器具再开闸）。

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
