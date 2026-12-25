# 《墨劫》装备与 HUD 验收记录

本工作区从本地 main 的 `513cf0b` 新建，保留 T-041 方案 A。未收到图 1–5，按明文、原项目实机和实际纹理端点检查。项目根没有 AGENTS.md 和 README，按现有工程文档与 engine-guide 执行。

## 画面和根因

- [原 HUD](before/hud.png)、[原行囊](before/bag.png)、[原战锤](before/hammer.png) 在改动前录取。原挂装使用大块遮罩和重复形状，预览另算武器位置，主槽只为饰品显示图标。现在按 20 个姿势的颈、腰、腿部坐标绘制，薄边和开叉保留底身。手持与背挂切换共用纹理，预览使用实机待机帧、材质和挂点。
- [01 HUD](01_hud.png) 和 [单房](raw/single.png)、[手柄](raw/pad.png)、[14 房](raw/chapter.png)。旧图按整章固定留位，计数和键标宽度不足。现在按已探索边界绘制，保留完整查询模型。9px 标题对“序章 断墙竹廊”和“卷一”手绘字形，其他字使用项目字体。静音 M 与葫芦 H 分开。手柄由输入系统模拟，未接实体手柄。
- [02 行囊](02_inventory.png) 的五件主装均显示图标和全名，饰品沿用六个编号槽，不在角色身上叠加饰品。按 [coverage.csv](coverage.csv) 从左至右逐行核对 [全图集](atlas.png)，每组为源图或合身图及图标。共 71 条物品，53 件装备含 10 件朱砂限定。轮廓以不透明边界裁切、最近邻归一到 64×64，按类型两两比较交并比，阈值 <0.85。最大 0.8388 出现在驭气青玉佩与无字腰牌，明细以 ID 为准。
- [03 背挂](03_mounts.png) 从左到右为剑、枪、锤。原统一方向不能表现枪尖朝前上与锤头朝后下。现在以握点到有效末端为轴，模板局部旋转角为剑 133°、枪 −45°、锤 128°、大剑 135°、腰镖 131°。相对竖直倾角依次为 43°、45°、38°、45°、41°。修正默认待机未播放、背挂随呼吸偏移和相对层深检测。平 A 尾帧启动 0.18 秒回背。
- [04 换装](04_outfits.png) 依次为蓑衣竹笠、重甲玄墨束冠、朱砂束腕衣玉冠。配套 ID 见 `tests/capture_equipment.gd` 的 STYLES。相同镜头倍率展示靴筒、下摆和披风。[raw](raw/) 共 24 帧，含五类武器双朝向、跑、跳、落、攻击、回背与就位。采集脚本在隔离场景移除敌人，配置装备和界面数值。特写使用 3× Camera2D，三联图等宽取各实机帧中央 160×270，四张成图均由 480×270 最近邻放大到 1440×810。

## 复验

本机使用 Godot 4.8 stable 6b1d9928d、Python 3.11 与 Pillow。在工作区运行 `开始试玩_墨劫.bat` 可正常启动本地版本。验证时独立设置子进程 APPDATA、LOCALAPPDATA，目录名含 inkfall-review，每套单独建目录，另用临时 override.cfg 将 application/config/name 隔离为 InkfallEquipment_bd148edeb3ec。临时配置不交付。未读写玩家存档或操作玩家进程。

1. 从仓库根执行 `python tools/build_equipment.py`，逐像素比对 53 件装备的源图、逐帧图集和图标。仅主动重建时加 `--write`。
2. 依次运行 Godot `--headless --import`、`--headless --quit` 及 `python tools/normalize_pixel_art.py --check`，三者退出 0，像素 109/109。新增 8 把原先共用纹理的武器纳入清单。
3. 递归发现 tests 下所有 verify_*.gd，逐个调用 Godot `--headless --path . --script res://tests/…`。子目录套件另加 `--fixed-fps 60`。旧断言把剑和枪规定成相同方向，部分旧角度为 12°–20°，现按五类固定倾角和端点区分。枪头按柳叶、月牙、分叉分设横宽，保留杆宽、亮脊长度、明暗差及标志色检验。新增脚本核对 26 把真实纹理左右端点、镜像、刃向、呼吸、53 件槽位、预览贴图和 HUD。director 另验五类左右连招、收背互斥和攻击、弹反、技能中断。
4. 用 Godot `--audio-driver Dummy --fixed-fps 60 --position 3000,1800 --resolution 1440x810 --quit-after 950 --script res://tests/capture_equipment.gd` 录取窗口帧。使用 NVIDIA RTX 4060 Laptop GPU 的 Compatibility 渲染器。早期调试发现截图退出残留循环音频，改为停止截图进程音轨后退出，最终 CAPTURE OK，退出 0，无警告或错误。前轮调试的色相、枪头亮脊、层深和行囊滚动问题均已修正。

## 最终结果

35 套进程均退出 0，日志含 4,222 条 `[PASS]`，0 FAIL、0 SCRIPT ERROR、0 ENGINE ERROR。唯一 WARNING 为 verify_v9_8_startup_loading.gd 将超时调到 90 ms 主动触发的 `SceneRouter: loading overlay safety timeout triggered`，随后的自动隐藏与解除阻断检查通过。调试期一次并行传送测试落点有偏差，未改传送逻辑或阈值，最终回归通过。完整日志保存在本机该工作区 `.staging/release/`，另有 `.staging/lastimport.log`、`lastboot.log`、`lastpixel.log` 和 `shots.log`。

本地分批提交为 `defe1f5` 原图、`9aadfcd` 装备源图与骨架、`ce7eb66` 挂点和造型复修、`4ad3a59` 界面与回归、`0d3267e` 实机截图。未合并、推送或开 PR。

| 脚本 | 退出码 | PASS 条数 | 警告 |
|---|---:|---:|---:|
| `tests/director/verify_director.gd` | 0 | 137 | 0 |
| `tests/director/verify_text.gd` | 0 | 123 | 0 |
| `tests/equipment/verify_equipment.gd` | 0 | 91 | 0 |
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
