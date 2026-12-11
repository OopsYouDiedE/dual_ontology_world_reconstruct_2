# 东方帝国（民国十一年 / 1922）世界观与全报系设计总套件（v3 统一架构 + v2 专题素材库）

> **严格隔离声明**：本目录（`docs/worldbuilding_eastern_empire_v2/`）全部为**架空世界观与报刊视觉/制度设计资料**，与纯真实历史档案库 `docs/knowledge_base/` 严格隔离，严禁混入 `docs/knowledge_base/`。

## 一、权威入口（v3 统一多方博弈架构 · 已实装入代码）

自 v3 重构起，全帝国打破原 v2 的十维切割与高魔玄幻倾向，统一收口至单一纪年（**民国十一年 / 1922**）、**低魔现实工业帝国（`low_magic_peripheral`）**、**9 大内部分裂势力**、**7 大多方共争咽喉节点**与 **18 份多方支点报刊（`NP-01`–`NP-18`）**：

- **v3 统一架构总纲**：[`00_unified_multifaction_empire_architecture_v3.md`](./00_unified_multifaction_empire_architecture_v3.md)
- **Godot 核心体系代码**：`framework/documents/EmpireSystemSchema.gd`
- **报纸数据结构与目录**：`framework/documents/NewspaperIssueData.gd`、`framework/documents/NewspaperCatalog.gd`（完整保留 1900 沉睡学院旧报零回归，新增 4 份 1922 同日四报罗生门）
- **无头自动化测试**：`tests/framework/empire_press_system_test.gd`

---

## 二、v2 专题素材库（10 篇背景、礼俗、器物与版式参考）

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
| `10_imperial_press_ecosystem_naming_codex_and_ui_spec.md` | 18 份核心报刊英法日命名法典与审查伏字 UI 规范 | 全帝国 18 份核心报纸 (`NP-01`–`NP-18`) | 286 行 / 37.3 KB |
