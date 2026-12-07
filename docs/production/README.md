# 制作入口｜沉睡学院

从玩家能走的那条路组织工作：营地决定队伍和路线，房间让物资变成解题手段，固定的天文台检验一路的选择。正式制作分四层：**《蓝图王子》主导第一人称画面，《巴别塔圣歌》补充建筑色面；《邪恶冥刻》主导房间连接与事件节奏；单房布局按空间问题选参考；所有正式人形使用写实 6.5 头身。** 仓库内的专项实验另行验证。

```text
README.md                                         启动游戏与玩家操作
AGENTS.md                                         仓库维护与提交约束
docs/production/
  README.md                                       制作入口（本页）
  gameplay.md                                     《邪恶冥刻》式分支、汇合与事件节奏
  layout.md                                       单房动线、楼层与白盒
  art.md                                          房间构图、色面、Shader 和后处理
  characters.md                                   写实 6.5 头身与角色变体
  detective-redesign.md                           侦探 MPFB2 重设计规格（四张设定图为准）
  media/detective_sheets/                         侦探四张设定图
  media/hall-04.jpg                                 大厅 04 原始画面标尺
  verification.md                                 逻辑、资产、实机三层验证
world/building/production/README.zh-CN.md  建筑生成、参数与装配
mcp/game/README.md                                实机输入与观察协议
docs/research/expedition/
  README.md                                       参考游戏的画面与取舍
  frames.csv                                      本地研究帧尺寸、哈希依索引复核
  sources/                                        商店视频与采样时间清单
```

| 要交付的东西 | 从这里开始 | 通过什么验收 |
|---|---|---|
| 可玩的一个分支 | [路线](gameplay.md) | 门前读得懂收益；图、门、事件一致；三种背包都可过关 |
| 一间可辨认的房间 | [单房布局](layout.md) → [美术](art.md) → [建筑生成与参数](../../world/building/production/README.zh-CN.md) | 先在入口看懂门与高差，再走近辨认可操作部件；墙洞与实际碰撞一致 |
| 一个居民 | [人物](characters.md) | 裸足比例有测量，服饰、动作和角色 ID 都经过正式加载器 |
| 一次合入 | [验证](verification.md) → [实机协议](../../mcp/game/README.md) | 逻辑日志与同种子实机各回答自己的问题 |

**首轮制作顺序：** 用折返闸验证路线图、物理门与第一人称读图，再复查营地与天文台。沿用已接入的固定地标、一次折返和晨钟三解。正式人物为主角 GLB（assets/characters/heroes），居民暂无身体模型；逐个完善居民的脸型、裁片与动作。

代码放置：新增文件前查[项目结构与放置规范](project-structure.html)。

建筑生成：查当前实现用[房间结构分步工序图](room-structure-steps.html)（[PDF](room-structure-steps.pdf)）；设计后续构件用[学院建筑生成规格与逐件工序](architecture-generation-spec.html)（[PDF](architecture-generation-spec.pdf)）。

## 现役链路

- **入口与关卡：** `Run.tscn` → `FirstWatch.gd` → `HouseMap` 与出征房间。从公共大厅出生。
- **资产与画面：** ArchBuilder 负责线控结构、规则构件与复合装配，三类共用构件目录和工厂。门窗、墙板与普通石木表面共用柔色阶，玻璃、裸金属与发光件保留专用材质。大厅、房间与出征由 [AcademyStage](../../framework/rendering/AcademyStage.gd) 配置同一环境与视点，以[原始大厅截图](media/hall-04.jpg)校准。正式人形由 `Roster → ProductionCast` 接入同一 MPFB2 R-05 骨架。
- **验收：** [verify.py](../../tools/expedition/verify.py) 是统一测试入口，运行方法见[验证](verification.md)。物理 L03、规则评测和白盒保留各自的专项用途。L03 的旧角色是其观测实验的固定夹具。
- **历史查阅：** 旧交接 PDF、旧人物研究和前代战役由 Git 历史保存。制作变更更新本目录及配套测试。

[箱庭关卡设计指南（HTML）](level-atlas/index.html) · [A4 PDF](level-atlas/guide.pdf)。六种拓扑、真实关卡拆解、六步白盒工序，以及表盘桥厅双层图纸、状态表和试玩验收单。
