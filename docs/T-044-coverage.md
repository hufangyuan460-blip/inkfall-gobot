# T-044 门廊立体石拱与随躯干贴合穿戴推广 — 覆盖清单与验证证据

- 工作区：`C:/Users/xyz/orca/workspaces/inkfall-godot/T044-fit-review`
- 分支：`hufangyuan460-blip/T044-fit-review`；基线 `64c5399`（`hufangyuan460-blip/T043-playtest-fixes`，只读未改）
- 本地提交：`36e70d9`（入口推广）→ `885c5f5`（穿戴推广）→ `15095e0`（首轮验收）→ 本次穿戴和回程提示复核。未 push、未合 main、未触碰真实存档。
- 保留基线：HUD `64c5399`（左右上角 102×36.75 / 78×40.5 / 78×25.5，e449 已确认）、`BellPassage` 样板、旧观灰衫纸娃娃层与图标、精通/灯点复活/攻背武器一致修复。

## 1. RoomExitPortal 全图覆盖（9 房 11 出口 + 合成镜像/石碑对照）

| 截图格位 | 源房 | exit_id | 目标房 / 落点 | 方向 | 门禁（数据语义未改） | 实现与状态 |
|---|---|---|---|---|---|---|
| 1×1 | ch1_01 | ch1_01_to_bell_corridor | ch1_05_broken_bell_corridor / from_ch1_01 | up | 无 | **BellPassage 样板保持原样**（md5 b42dfb…，无 PortalArch 叠加；开态提示「[E] 前往 · 断钟残廊」） |
| 1×2 | ch1_02 | ch1_02_to_sword_grave | ch1_07_sword_grave / from_ch1_02 | up | 无 | PortalArch(up) 上旋石阶+拱顶+暖灯+`^`（弃剑冢） |
| 1×3 | ch1_08_dry_well_cavern | ch1_08_back_to_ch1_02 | ch1_02 / from_ch1_08 | up | 无 | PortalArch(up) 同上（返回止步坡） |
| 1×4 | ch1_10_sunken_reed_marsh | ch1_10_back_to_ch1_03 | ch1_03 / from_ch1_10 | up | 无 | PortalArch(up) 同上（返回雾溪古渡） |
| 2×1 | ch1_05_broken_bell_corridor | ch1_05_back_to_ch1_01 | ch1_01 / from_ch1_05 | down | 无 | PortalArch(down) 下旋石阶+深井暗口+`v`（下山驿道） |
| 2×2 | ch1_02 | ch1_02_to_dry_well | ch1_08_dry_well_cavern / from_ch1_02 | down | 无 | PortalArch(down) 同上（枯井墨窟） |
| 2×3 | ch1_07_sword_grave | ch1_07_back_to_ch1_02 | ch1_02 / from_ch1_07 | down | 无 | PortalArch(down) 同上（止步坡） |
| 2×4 | ch1_03 | ch1_03_to_reed_marsh | ch1_10_sunken_reed_marsh / from_ch1_03 | down | 无 | PortalArch(down) 同上（沉船苇荡） |
| 3×1 | ch1_13_ink_vault_sanctum | ch1_13_back_to_ch1_12 | ch1_12_bridge_outpost / from_ch1_13 | down | 无 | PortalArch(down) 同上（返回断桥前哨） |
| 3×2 | ch1_08_dry_well_cavern | ch1_08_to_sluice_chamber | ch1_09_well_sluice_chamber / from_right | left | `mechanic:…sluice_ch1_08_main` | **锁闭**：PortalArch(left, water 封印) 石板封阻+水纹+冷色交叉封条+无暖灯；提示「墨水没道 · 需先绞开水闸退水」；E 拒交互/拒传 |
| 3×3 | ch1_08_dry_well_cavern | ch1_08_to_sluice_chamber | 同上 | left | 同上（真实消费信号解锁） | **解锁**：封印石移开，左侧廊/台阶+暖灯亮起+`<` 方向提示；提示「[E] 前往 · 井底水闸室」；E 进 ch1_09/from_right |
| 3×4 | ch1_12_bridge_outpost | ch1_12_to_ink_vault | ch1_13_ink_vault_sanctum / from_ch1_12 | secret | `mechanic:…wall_ch1_12_sanctum` | **锁闭**：PortalArch(secret, wall 封印) 窄拱+裂墙岩壁+裂石封印；提示「裂墙封秘 · 需击碎前哨暗墙」；E 拒交互/拒传 |
| 4×1 | ch1_12_bridge_outpost | ch1_12_to_ink_vault | 同上 | secret | 同上（真实消费信号解锁） | **解锁**：窄拱开放+玉青雾光/暖芯+`^`+菱形秘径提示；提示「[E] 踏入 · 墨窟秘境」；E 进 ch1_13/from_ch1_12 |
| 4×2 | ch1_05_broken_bell_corridor（临时合成） | t044_synthetic_right（仅截图演示，不写 rooms.json） | ch1_03 / default | right | 无 | 合成右向镜像验证：PortalArch(right) 镜像侧廊+`>`；地图实际无 right 出口，右向由该合成图与套件断言覆盖 |
| 4×3 | 同上（临时合成） | t044_synthetic_right（锁闭态） | — | right | 临时演示锁 | 合成右向封阻态：石板+冷色封条+无暖灯；提示「前路受阻」 |
| 4×4 | ch1_01 | （无出口，实机加载对照） | — | — | — | **PairedWarpPoint 传送石碑未被改成石门拱**：原石碑造型/提示保持，仅作类别区分对照 |

- 全 11 个实际出口映射：`1样板 + 10 PortalArch`；方向计数 `up=4, down=5, left=1, secret=1`（right 仅合成验证）。全 9 出口房 + 其余 9 无出口房共 18 房均实机加载断言。
- `PortalArch.gd`：`configure(direction, open, seal_kind)` 数据驱动；`get_visual_signature()` 输出方向/镜像/箭头/开合/封印/层级；左=`mirror_x` 严格镜像右，左右箭头相反；上下台阶方向相反；`up/secret/left/right/down` 共用同一绘制器零逐门复制。
- `RoomExitPortal.gd`：仅 `ch1_01_to_bell_corridor` 保留原 `BellPassage`；其余自动生成 `PortalArch3D`（scale=0.5）并随 `is_unlocked()` 实时 `set_open`；`_draw_arch_variant_dynamic` 仅绘制 7 余烬 + 双灯芯/拱顶微闪 + 方向箭头；封阻态仅冷色封条，无暖灯/箭头。
- 未改：`rooms.json`（md5 11dc07…）、`items.json`、`weapon_templates.json`、`PairedWarpPoint.gd`、`ChapterGate.gd`、`ShortcutGate.gd`、`Player.gd`、`PaperDollRig.gd`、`GameHud.gd`、`MiniMapWidget.gd`、`StoryToast.gd`、`BellPassage.gd`、`verify_playtest_52.gd`。

## 2. 17 件衣装推广清单（6 护甲 + 4 靴 + 4 头 + 3 披风）

| 行囊格位 | id | 名称 | 槽 | 随躯干贴合 | 本分支变更 | 最近剪影 IoU | 图标（gear_2x） |
|---|---|---|---|---|---|---|---|
| 1×1 | arm_ch1_grey_shirt | 旧观灰衫 | armor | 基准（`_fit_grey_robe` 原样） | 纸娃娃层/图标与 64c5399 **字节不变**（md5 135aa5…/0b8ab5…） | 0.6986 | 同源不变 |
| 1×2 | arm_ch1_night_vest | 巡夜短褐 | armor | **推广**（P0 母版行投影） | 纸娃娃层更新；图标不变（母版 1432c0…） | 0.7839 | 同源不变 |
| 1×3 | arm_ch1_old_guard_armor | 守山旧铠 | armor | **推广**（P0 母版行投影，保留肩甲） | 纸娃娃层更新；图标不变（37c6d0…） | 0.7839 | 同源不变 |
| 2×1 | arm_ch1_stop_raincoat | 止步蓑衣 | armor | **推广**（拆层母版行投影，idle0 1:1） | 纸娃娃层更新；图标不变（cfc857…） | 0.4559 | 同源不变 |
| 2×2 | arm_ch1_ink_heavy_armor | 玄墨重铠 | armor | **推广**（拆层母版行投影，death1 沿用 affine） | 纸娃娃层更新；图标不变（ffb79f…） | 0.5517 | 同源不变 |
| 2×3 | arm_ch1_cinnabar_wraps | 朱砂束腕衣 | armor | **推广**（拆层母版行投影，长摆随腰） | 纸娃娃层更新；图标不变（133567…） | 0.6731 | 同源不变 |
| 3×1 | boot_ch1_cloth_wraps | 巡山布靴 | boots | 不适用躯干投影（沿小腿骨/脚底） | 未改（f61aff…） | 0.5807 | 同源不变 |
| 3×2 | boot_ch1_ink_treads | 踏墨云靴 | boots | 不适用（P0 静态 idle + 腿骨动态） | 未改（52e6a9…） | 0.3336 | 同源不变 |
| 3×3 | boot_ch1_iron_greaves | 铁鳞护胫 | boots | 不适用（沿腿骨） | 未改（62a5d6…） | 0.5807 | 同源不变 |
| 4×1 | boot_ch1_cinnabar_greaves | 玄铁朱砂胫甲 | boots | 不适用（沿腿骨） | 未改（544de5…） | 0.5239 | 同源不变 |
| 4×2 | head_ch1_cloth_band | 素布头巾 | head | 不适用躯干投影（随头骨+护脸） | 未改（a72952…） | 0.2980 | 同源不变 |
| 4×3 | head_ch1_bamboo_hat | 遮雨斗笠 | head | 不适用（随头骨+护脸） | 未改（3534d6…） | 0.3936 | 同源不变 |
| 5×1 | head_ch1_ink_crown | 玄墨束冠 | head | 不适用（随头骨+护脸） | 未改（9090b2…） | 0.2891 | 同源不变 |
| 5×2 | head_ch1_jade_crown | 裂翠玉冠 | head | 不适用（随头骨+护脸） | 未改（69f2f0…） | 0.3936 | 同源不变 |
| 5×3 | clk_ch1_tattered_cloak | 残墨披风 | cloak | 不适用躯干投影（披风动态布摆） | 未改（4f3e86…） | 0.4761 | 同源不变 |
| 6×1 | clk_ch1_ink_cloak | 墨染玄氅 | cloak | 不适用（披风动态布摆） | 未改（720be7…） | 0.7399 | 同源不变 |
| 6×2 | clk_ch1_cloud_cloak | 云纹残墨氅 | cloak | 不适用（披风动态布摆） | 未改（782bd6…） | 0.7399 | 同源不变 |
| 6×3 | （旧观灰衫实机样板参照，行囊+破阵战锤） | — | — | — | 保留 64c5399 核准样板外观 | — | — |

- `tools/gear_patterns.py`：新增 `TORSO_FIT_SPECS`（6 甲逐件参数：source/width/height/top/waist_row/below_slope/neck_dx/drift/profile/body_dilate/skin_margin/shade）与通用 `_fit_torso_garment()`；旧观灰衫 `TORSO_FIT_SPECS['arm_ch1_grey_shirt']['approved']=True` 且仍走原 `_fit_grey_robe` 字节不变。其余 5 甲按颈部→腰部行投影贴躯干、沿身体轮廓/指定膨胀裁剪、排除肤色手脸、按体表明暗着色；拆层 3 甲使用参考姿态逆映射使 idle0 与拆层母版逐像素一致，death[1] 沿用原 affine 防空帧。
- 6 甲逐帧（24 帧）：肤色/手脸重叠 0、越出允许体表轮廓（描边容差 +1px）0、24 帧掩码互不重复（帧同步）、idle→run 质心随躯干中轴位移；6 甲两两剪影 IoU<0.85（最差 0.7839 night_vest/old_guard）。11 件靴/头/披风 24 帧非空、逐帧骨架锚定（靴近双腿骨/头冠近头骨/披风近颈后）、头部不遮脸（原容差 ≤12px 仅描边/帽檐）。
- 图标同源：6 甲图标 64×64 硬边/≤32 色/#161b22 描边且哈希与 64c5399 全同；P0 三甲图标源自 `t043_gap` 母版，拆层三甲图标源 = 其 idle0 纸娃娃层逐字节一致。17 衣装图标哈希唯一、两两 IoU<0.85（最差 0.789）。

### 动作/朝向实机矩阵（`t044-wearables-motion.png`，4×3，2× 特写）

| 行 | 格1 | 格2 | 格3 | 格4 |
|---|---|---|---|---|
| 1 | 旧观灰衫 静立右 | 巡夜短褐 静立右 | 守山旧铠 静立右 | 止步蓑衣 静立右 |
| 2 | 玄墨重铠 静立右 | 朱砂束腕衣 静立右 | 旧观灰衫 静立左（翻转） | 止步蓑衣 跑（run） |
| 3 | 守山旧铠 跳/落（滞空） | 玄墨重铠 攻击1（active） | 朱砂束腕衣 攻击2（active） | 旧观灰衫 弹反（parry hold） |

### 试玩复核

- 每件衣装按自己的肩、胸、腰和下摆宽度裁剪。巡夜短褐和守山旧铠原来的躯干裁剪宽度固定为 40 和 48 像素，前冲时会盖住衣袖。两件现在按灰衫样板收腰，保留原护肩和襟带。新增 44 项检查，覆盖两件各 22 个非倒地帧，含描边的腰带半宽分别限制在 9 和 11 像素。
- `t044-fit-1.png` 从上到下为旧观灰衫、巡夜短褐、守山旧铠。`t044-fit-2.png` 为止步蓑衣、玄墨重铠、朱砂束腕衣。每行同机位从左到右为静立、跑动、挥击、弹反。每次换装前重新进房，截图逐格核对动画名。
- 止步坡、雾溪古渡、断桥前哨三个回程入口直接显示「返回」和目的地，去掉重复动词。门禁、传送目标和出生点未改。
- 首轮日志保留在 `artifacts/logs/t044/`，下方原始路径与首次验收对应。补修版结论见 `artifacts/logs/t044-review/`。

## 3. 验证命令、日志与统计

- 隔离环境：`APPDATA=C:/Users/xyz/AppData/Local/Temp/inkfall-review-t044-*`（所有 Godot 进程隔离；`PYTHONPATH=C:/Users/xyz/AppData/Roaming/Python/Python311/site-packages` 仅用于隔离 APPDATA 下仍可导入 numpy/Pillow；未触碰 `%APPDATA%/Godot/app_userdata` 真实存档；夹具即隔离 user:// 空档 + `start_new_journey()`）。
- Godot：`C:/Users/xyz/AppData/Local/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.8-stable_win64_console.exe`（4.8.stable）。
- 导入/空启：`--headless --path . --import` 与 `--headless --path . --quit` 均 rc=0、0 ERROR（日志 `artifacts/logs/t044/import.log` / `quit.log`）。
- 全量回归：`tests/**/verify_*.gd` 共 **41 套**（根 38 + 子目录 equipment/director/text 3；子目录带 `--fixed-fps 60`，headless）。最终结果：**41 套全部 rc=0，0 FAIL，0 SCRIPT ERROR；`[PASS]` 合计 4781 行（含 T-044 新套件 145 项）**。日志：`artifacts/logs/t044/verify_*.log`（41 份）+ `artifacts/logs/t044/verify_summary.tsv`。旧断言仅 4 处“根目录测试套数”由 36 等效更新为 38（`verify_v9_7_paperdoll_arch.gd`、`verify_ch1_expansion.gd`、`verify_v9_6_backmount_pixel_sfx.gd`、`verify_v9_8_startup_loading.gd`），因新增 T-044 套件使根目录文件数 37→38；未削弱/删除任何机制断言。
- 资产工具：`python tools/build_equipment.py`（53/53 + 288 接缝，min `boot_ch1_ink_treads 92/441`、`head_ch1_cloth_band 53/441`）、`python tools/build_equipment_2x.py --check`（85 项 ALL PASS）、`python tools/normalize_pixel_art.py --check`（204 项 ALL PASS）、`python tools/verify_t044_assets.py`（829 项 ALL PASS）。日志：`artifacts/logs/t044/build_equipment.log` / `build_equipment_2x_check.log` / `normalize_check.log` / `verify_t044_assets.log`。
- 截图（1440×810 原生窗口，`--fixed-fps 60 --resolution 1440x810`，隔离 APPDATA，逐张目视复核）：
  - `artifacts/screenshots/t044-portals-coverage.png`（5760×3240，4×4：11 实际出口 + 2 解锁态 + 2 合成 right + 1 传送石碑对照）
  - `artifacts/screenshots/t044-wearables-coverage.png`（4320×4860，3×6：17 衣装行囊左槽图标+名称/右网格同源图标/2× 人物预览 + 旧观灰衫样板实机）
  - `artifacts/screenshots/t044-wearables-motion.png`（5760×2430，4×3，2× 实机特写：6 甲静立/左向/跑/跳/攻1/攻2/弹反）
  - 复拍命令与日志：`tests/capture_t044.gd`，`artifacts/logs/t044/capture.log`。
- 临时生成物清理：新截图未提交 `.import`；删除 `tools/__pycache__`、临时脚本/探针；新 `.uid` 未入库（仅提交源码/资产/证据/文档/日志）。收尾工作区 clean。

## 4. 已知边界

1. `rooms.json` 实际无 `direction="right"` 出口；右向由 `PortalArch` 合成单元断言 + 截图 4×2/4×3 覆盖，不改房间数据/连通。
2. 靴/头/披风不采用“躯干行投影”，沿用并逐帧复核既有腿骨/头骨/披风布摆贴合；未改其资产（与 64c5399 字节一致）。
3. 旧观灰衫整层与其图标完全冻结在 64c5399（md5 校验）；其余 5 甲图标同源未改，纸娃娃层按新贴合重新生成。
4. 两条机关门禁仅通过现有 `mark_world_consumed` 真实信号演示解锁；门禁判定/`rooms.json`/传送石碑/落点/房间连通均未改。
