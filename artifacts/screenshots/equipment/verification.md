# 《墨劫》inkfall 群装备审片复验

在 `e6ba448` 上补修，保留 `513cf0b` 的 T-041 方案 A、全仓 18 图及第一章 14 图。未收到原始参考图 1–5。按文字、上轮实机图与本次取帧对照。所有下列图片均来自本项目，展示倍率采用最近邻整数放大。

## 先看这几张图

| 证据 | 复核要点 |
|---|---|
| [01 状态条](01_hud.png) · [单房](raw/single.png) · [14 房](raw/chapter.png) · [手柄](raw/pad.png) | 断墙竹廊标题、15/15、999999、静音 M 与葫芦 H 各自留位。手柄通过输入系统模拟，未接实体手柄。 |
| [02 行囊](02_inventory.png) · [图集](atlas.png) · [逐 ID 清单](coverage.csv) | 网格及五个穿戴槽来自同一组图标，穿戴槽显示全名。图集按清单从左到右逐行排布。 |
| [03 剑枪锤左右朝向](03_mounts.png) · [普通相机](normal_camera.png) | 从左到右为无名铁剑、巡山铁枪、镇阶重锤。上排向右，下排向左。前者是 3× 场景相机特写，后者取自独立的 1× 相机帧，每格原生 100×88，原帧见 raw/normal_*.png。 |
| [04 三套换装](04_outfits.png) · [左一](raw/outfit0_left.png) · [左二](raw/outfit1_left.png) · [左三](raw/outfit2_left.png) | 蓑衣竹笠、重甲玄墨束冠、朱砂束腕衣裂翠玉冠。核对靴口接缝、头饰、披风和背挂遮挡。 |
| [05 同 ID 四处对照](05_same_ids.png) · [原行囊](raw/same_bag.png) · [原房间](raw/same_live.png) | 同一个禁渡竹林实例，保留玩家控制、1× 镜头与 7 名敌人。先取静立帧，随即打开行囊。两张完整原帧横拼，未改色或替换角色。 |
| [全部地名](headers.png) | 顺序与 rooms.json 一致。切换 18 个房间状态，从真实 HUD 截取各自 104×16 标题，原帧见 raw/header_*.png。这组只检验标题排版，未据此判定各房场景。 |

图 05 的网格首行第 3–6 格及第二行第 1 格，依次是 `wpn_v9_crimson_hammer`、`arm_ch1_cinnabar_wraps`、`boot_ch1_cinnabar_greaves`、`head_ch1_jade_crown`、`clk_ch1_cloud_cloak`。已穿戴实例会离开网格，因此向本次隔离行囊再发一件各自同 ID 的装备。五个穿戴槽、人物预览、实机角色持有同一套已装备实例，网格中的是同 ID 备件，词条可不同。其余特写使用隔离场景和测试配装，清除敌人以免打断动作。53 张 [原始帧](raw/) 为 480×270。改造前的 [HUD](before/hud.png)、[行囊](before/bag.png)、[锤](before/hammer.png) 另保留在 before/。

## 几何与像素

以下为 Godot 运行时脚本对实心纹理和变换的独立读取。以脚底为原点，右为正 X，下为正 Y，单位为原生像素。表中取向右的一个待机呼吸帧，换向后横坐标反号，端点镜像误差小于 0.05 px。

| 武器 | 偏离竖直 | 握点 | 柄尾端 | 另一轴端 |
|---|---:|---:|---:|---:|
| 无名铁剑 | 43° | (7, −42) | (13.14, −48.58) | (−14.82, −18.60) |
| 巡山铁枪 | 45° | (−2, −36) | (−24.63, −13.37) | (22.75, −60.75) |
| 镇阶重锤 | 38° | (9, −42) | (15.77, −50.67) | (−15.63, −10.48) |

- 原枪头的窄亮脊在斜向 NEAREST 下盖掉刃面，剑尖多列退化为单列等宽亮线。五剑、五枪都检查末 12 列。剔除墨边后，铁剑宽度为 `555544332211`，铁枪为 `777755533311`。枪杆保留 1px 实体加两侧墨边，枪颈分离，青缨贴颈。保留月牙、分叉、芦节、倒钩和各剑原有结构。枪头宽度断言从 4–5 改为精确 9（含墨边），保留 10–13 列亮钢、杆宽、明暗与色相检验。
- 六锤均只加长柄部 8px，握点从 (10,12) 改到 (11,12)，挂点偏移从 (5,4) 改到 (9,3)，背挂倍率 1。钟锤下缘另收角。旧锤宽上限 46 改为精确 54。镇阶重锤头部不透明像素中心 (−12.20, −15.67)，最低像素中心离脚底 4.06，柄尾与脸部横向轮廓相距 4.36。六锤实测脸侧最小间距 3.36。
- [六锤逐帧数据](hammer_geometry.csv) 来自纹理 x≥36 的不透明像素中心经模板和皮肤挂点换算，共 60 个朝右姿态。待机、跑、跳、落到脚底基线的最低余量分别为 3.45、1.05、5.05、6.65 px。跳跃和下落的数值相对脚底，不是离地高度。实机脚本另核对六把锤左右静立。保留七层、呼吸、平 A 结束立即 0.18 秒回背及中断。
- 4 双靴、4 件头饰覆盖 20 姿态。在每个靴口和发冠的 9×9 局部窗口统计装备与身体实像素交集，160 次靴口、80 次头饰检查最小分别 23 和 24，阈值 20。布靴绑带接上小腿。共 71 条物品，53 件装备含朱砂限定 10 件。按同类透明轮廓裁切并归一至 64×64 比较，最大交并比 0.8388，低于 0.85，图集另行目视核对。
- 对照 `513cf0b`、`e6ba448` 与当前物品表、Player、PaperDollRig 和行囊代码。原有可见饰品挂点为 0，10 件均为被动槽位饰品，沿用六个编号槽，网格和左槽共用图标。逐件为无字腰牌、驭气青玉佩、孤灯残片、墨玉念珠、断碑残符、守桥铜铃、盘龙古玉牌、断钟回声坠、鬼渡青灯佩、断弦听雾玦。
- 原 9px 回退字体在复杂字上掉笔，现按字复用 58 个 9×9 点阵，覆盖当前全部章名与地图短名，每字留 1px 字距。保留原房名规则，如“断墙竹廊与耳房”在小地图显示“断墙竹廊”。今后加新字时，验证脚本会报告未覆盖字形。

## 复现与边界

- 工作区 `C:\Users\xyz\orca\workspaces\inkfall-godot\inkfall-equipment-art`。在此运行 `开始试玩_墨劫.bat`。分支 `hufangyuan460-blip/inkfall-equipment-art`，本次本地提交 `559b32c` 造型和接缝、`9249ec8` 字形与几何测试、`28072a3` 实机复拍。未合并、推送或开 PR。
- Godot 4.8 stable 6b1d9928d、Python 3.11、Pillow。验证子进程独立 APPDATA 与 LOCALAPPDATA，目录含 inkfall-review，临时 override.cfg 另设 application/config/name 为 InkfallEquipment_1a97e897d649，结束后移除。未操作真实存档或玩家进程。
- 仓库根运行 `python tools/build_equipment.py`，逐像素核对源图、装备帧与图标并检查剪影和接缝。主动重建时加 `--write`。Godot `--headless --import`、`--headless --quit` 和 `python tools/normalize_pixel_art.py --check` 最终均退出 0，像素 109/109。
- 递归运行全部 `tests/**/verify_*.gd`，Godot 参数 `--headless --path . --script res://tests/…`，子目录另加 `--fixed-fps 60`。装备套件独立于截图，检查 26 把武器实心端点、手背互斥、53 件槽位和预览、小地图字形等。director 另验双向连击、回背及攻击、弹反、技能中断。
- 窗口复拍参数 `--audio-driver Dummy --fixed-fps 60 --position 3000,1800 --resolution 1440x810 --quit-after 1150 --script res://tests/capture_equipment.gd`，RTX 4060 Laptop GPU，Compatibility 渲染。最终 CAPTURE OK，退出 0，无警告或错误。初次导入时 Godot 从缓存补建 7 个既有脚本和着色器的 UID，复导干净。调试期巡山铁枪色相采样及新增地名检查的脚本加载顺序问题均已修复。

## 最终结果与离线包

35 套进程全部退出 0，4,262 条 `[PASS]`，0 FAIL、0 SCRIPT ERROR、0 ENGINE ERROR。唯一 WARNING 为 V9.8 加载页测试把超时设置为 90 ms 后触发的 `SceneRouter: loading overlay safety timeout triggered`，随后自动隐藏和解除阻断均通过。装备套件 131 项，director 137 项，文字 123 项。四张主图和同 ID 对照已逐张复看，并核对各图每个原生像素对应的原帧采样值。

- 离线包在本工作区 `artifacts/screenshots/_inkfall-equipment-review.zip`，解压后打开 index.html。内含本报告、上轮 e6ba448 成图、改前原图、本轮 PNG、原帧、图集、CSV 及日志。SHA256SUMS.txt 可核对各文件。
- 单独图片和报告在 `artifacts/screenshots/equipment/`。本机原始日志在 `.staging/reviewFinal/` 以及 `.staging/` 的 rimport.log、rboot.log、rpixel.log、seams.log、shots.log。

| 脚本 | 退出码 | PASS 条数 | 警告 |
|---|---:|---:|---:|
| `tests/director/verify_director.gd` | 0 | 137 | 0 |
| `tests/director/verify_text.gd` | 0 | 123 | 0 |
| `tests/equipment/verify_equipment.gd` | 0 | 131 | 0 |
| `tests/verify_ch1_expansion.gd` | 0 | 62 | 0 |
| `tests/verify_ch1_playthrough.gd` | 0 | 45 | 0 |
| `tests/verify_chapter1_looter_loop.gd` | 0 | 32 | 0 |
| `tests/verify_core_systems.gd` | 0 | 68 | 0 |
| `tests/verify_debug_panel.gd` | 0 | 25 | 0 |
| `tests/verify_prologue_and_ab_combat.gd` | 0 | 53 | 0 |
| `tests/verify_stage2_ch1_map_mechanics.gd` | 0 | 57 | 0 |
| `tests/verify_stage3_gameplay_content.gd` | 0 | 63 | 0 |
| `tests/verify_v1.gd` | 0 | 45 | 0 |
| `tests/verify_v6_combat.gd` | 0 | 76 | 0 |
| `tests/verify_v6_prologue.gd` | 0 | 127 | 0 |
| `tests/verify_v7_1_polish.gd` | 0 | 217 | 0 |
| `tests/verify_v7_2_mojia_stagger.gd` | 0 | 18 | 0 |
| `tests/verify_v7_3_audio_juice_input.gd` | 0 | 313 | 0 |
| `tests/verify_v7_balance.gd` | 0 | 27 | 0 |
| `tests/verify_v7_systems.gd` | 0 | 158 | 0 |
| `tests/verify_v7_world.gd` | 0 | 73 | 0 |
| `tests/verify_v8_1_polish.gd` | 0 | 209 | 0 |
| `tests/verify_v8_2_parry_shortcut_audio.gd` | 0 | 280 | 0 |
| `tests/verify_v8_3_1_execute_y.gd` | 0 | 37 | 0 |
| `tests/verify_v8_3_feel_loot_ux.gd` | 0 | 226 | 0 |
| `tests/verify_v8_4_timestop_feel.gd` | 0 | 235 | 0 |
| `tests/verify_v8_precise_rework.gd` | 0 | 433 | 0 |
| `tests/verify_v9_1_warps_minimap.gd` | 0 | 162 | 0 |
| `tests/verify_v9_2_hud_sfx_steles.gd` | 0 | 169 | 0 |
| `tests/verify_v9_3_godogen_pixelfx.gd` | 0 | 123 | 0 |
| `tests/verify_v9_4_timescale_steles_weapons.gd` | 0 | 161 | 0 |
| `tests/verify_v9_5_weapon_mount_rework.gd` | 0 | 27 | 0 |
| `tests/verify_v9_6_backmount_pixel_sfx.gd` | 0 | 52 | 0 |
| `tests/verify_v9_7_paperdoll_arch.gd` | 0 | 90 | 0 |
| `tests/verify_v9_8_startup_loading.gd` | 0 | 100 | 1 |
| `tests/verify_v9_weapon_templates.gd` | 0 | 108 | 0 |
