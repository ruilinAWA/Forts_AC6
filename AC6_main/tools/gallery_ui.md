# 画廊与菜单贴图

在 AC6 开发目录中运行下列工具。使用与项目其余贴图工具相同的 Python、Pillow、NumPy 和 Windows 字体环境。测试还需要 Lupa 的 Lua 5.1 运行时。

| 命令 | 用途 |
| --- | --- |
| `python -B tools/gallery_ui.py` | 生成战果和战斗统计的底纹、航线、数字、三语文字与 15 关的选择贴图，保留现有 map.png |
| `python -B tools/menu_type.py` | 从现有简报、出击卡片和音乐播放器布局读取字形位置，重建透明文字层和局部遮罩 |
| `python -B tools/hangar_ui.py` | 重建机库面板和玩家、僚机标题 |
| `python -B tools/localize.py` | 重建通用菜单和三语提示 |
| `python -B tools/check_gallery.py` | 检查菜单导航、贴图透明度、击杀归属、检查点和保存后的读回 |
| `python -B tools/audit_runtime.py` | 检查资源引用，包含已准备但尚未开放的关卡贴图 |

## 数据来源

[gallery.lua](../scripts/gallery.lua) 将累计数据放在单人游戏的 `data.ac6Gallery` 中。新沙盒使用独立记录。击杀只在目标死亡时登记一次，SHAMROCK 已计入友军，跳关指令清掉的目标不算击杀。场均值按出击次数向下取整。COMBO 沿用第三关的多种武器击杀规则。飞行时间按 120 Hz 模拟步数累计，暂停、菜单和结算不增加时长。

通关记录从 [debrief.lua](../scripts/debrief.lua) 的结算结果复制，每关保留最近一次成功结算。重试、浏览地图和查看未通关任务不会覆盖已有记录。进入简报或出击时更新已到达的关卡。下次正式增加任务时，还要更新 `G.reach` 和 `G.count` 的上限并加入对应航线。

## 战斗统计底图

[map.png](../media/menu/logbook/map.png) 由内置 ImageGen 根据用户提供的第三张参考图清理生成。地图背景不含分数、航线、光标和文字。其余控件由项目工具生成，游戏根据本局进度绘制。原始图片和简报视频保持不变。

生成底图使用的提示词如下。

> Use case: precise-object-edit. Edit target is the attached 16:9 game screen supplied for this project. Extract just the FULL-BLEED opaque background of this mission selection screen, at 16:9 landscape. Keep the exact unique coastlines, shapes, placement, scale and very low opacity of the fictional continent and islands across the upper half of the picture. Keep the original dark indigo-to-midnight-blue gradient and fine subtle 8-pixel circular grid texture all the way across, smooth dark navy lower half. Remove all foreground UI: no lettering, symbols, boxes, badge, numbers, frames, arrows, routes, points, crosshair lines, selection signs, buttons or dark data panel. Seamlessly continue the original background through those areas. No new details, no new contours, no labels, do not substitute a map of Earth. Match original darkness, no brightening. Keep the exact full-screen framing, no borders, no vignetting, no rotation.
