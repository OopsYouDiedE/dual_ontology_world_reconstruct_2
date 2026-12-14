extends RefCounted
## Scene-specific copy for the shared player interface.
const HINTS := {
	"spring_mattress": ["连跳床垫", "跳上床垫连续弹高     WASD  选落点     Ctrl  停弹"],
	"umbrella": ["左腕伞", "E  佩戴     左键  开合     圈内回球 · 空中滑翔 · 收伞修补"],
	"seesaw": ["跷跷板", "跳上空端弹飞球     E  搬箱     长按右键  抛箱压板"],
	"water_seesaw": ["跳水与回流", "空格  跳水     Q  入水弹射     Shift  冲游     圈内空格  回跳台"],
	"grapple_rope": ["左腕钩索", "E  佩戴     左键  抛钩 / 收回     瞄准墙面、管道或箱球"],
	"passage_camera": ["空间相机", "E  拿相机     左键  拍照 / 贴墙     R  自由取景     右键  取消"],
	"chess_knight": ["黑马棋子", "E  拾取     左键  放下"],
	"chessboard_endgame": ["国际象棋", "E  对局     F3  棋局设置"],
	"crate": ["木箱", "E  搬运 / 桌面     空格  攀上大箱"],
	"ball": ["平衡球", "H  收起物品     E  搬运     空格  骑乘大球"],
	"satchel": ["侦探挎包", "E  装备 / 拾取     I  查看容量"],
	"grid_table": ["网格桌", "E  拿木箱 / 聚焦桌面     7 / 8 / 9  桌面尺寸"],
	"dresser_drawer": ["抽屉柜", "E  打开抽屉     单击取放 · 长按拖动"],
	"swivel_chair": ["转椅", "E  操作     + / −  座高     P  推椅"],
	"lantern": ["提灯", "E  提起     R  开关     中键  查看     H  收纳"],
	"desk_lamp": ["台灯", "E  开关     J / K  转向     B  遮光板"],
	"brass_mirror": ["黄铜镜", "E  操作     R  旋转     F  俯仰     T  光路"],
	"folding_ladder": ["折叠梯", "E  扛梯 / 攀爬     F  斜架 / 架桥     R  折叠"],
	"handcart": ["手推车", "E  抓住扶手     空格  踏上车板"],
	"rolling_barrel": ["滚桶", "E  推倒 / 扶正     空格  骑乘"],
	"swing": ["秋千", "E  坐下     W / S  摆动"],
	"pulley_basket": ["滑轮吊篮", "E  搬运 / 解锁     R  复位"],
}
const MOUNT := {
	"folding_ladder": "W / S  攀爬     Shift  加速     空格  跳离     E  离开",
	"handcart": "W / S  推拉     A / D  转向     Shift  加速     E  离开",
	"swivel_chair": "WASD  滑行     空格  连椅跳     R / F  升降 · 再按停     E  起身",
	"swing": "W / S  借力     右键  抛物     左键  取消     空格  跳离     E  离开",
}
