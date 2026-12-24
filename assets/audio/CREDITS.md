# 《墨劫》（Inkfall）音频资源来源与协议清单（CREDITS）

> 最后更新：T-019R（2026-12-20）—— 全面替换为 OpenGameArt 公开 **CC0 1.0 Universal（Public Domain）** 实录拟音素材（零程序合成电子蜂鸣、零振荡器）。

## 战斗与界面音效（`public/assets/audio/sfx/*.ogg`，68 文件）

所有 17 类 × 4 变体音效均由下列 CC0 实录音频包精选并经 `ffmpeg` 48 kHz / `-1.0 dBTP` 统一母带处理（见 `artifacts/audio-t019/curate_real_cc0_sfx.py`）：

| 音频包名称 | 原作者 / 上传者 | 来源链接 | 协议 | 用途映射 |
| --- | --- | --- | --- | --- |
| 20 Sword Sound Effects (Attacks and Clashes) | StarNinjas / MedicineStorm | https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes | CC0 1.0 | `swing-light-*`、`swing-heavy-*`、`hit-crit-metal-*`、`hit-poise-break-*`、`execute-ink-*`、`skill-q-*`、`skill-f-*` |
| Swishes Sound Pack | artisticdude / qubodup | https://opengameart.org/content/swishes-sound-pack | CC0 1.0 | `swing-light-*`、`dash-whoosh-*`、`jump-cloth-*`、`skill-f-*` |
| RPG Sound Pack | artisticdude / HaelDB | https://opengameart.org/content/rpg-sound-pack | CC0 1.0 | `swing-charge-*`（`sword-unsheathe*.wav`）、`swing-light/heavy`、`player-hurt-*`、`ui-click/equip-*` |
| 80 CC0 RPG SFX | Rubberduck / NoirPhantom89 | https://opengameart.org/content/80-cc0-rpg-sfx | CC0 1.0 | `swing-heavy-*`（`blade_*.ogg`）、`skill-q-sword-wave-*`（`blade_*` + `spell_fire_*`） |
| 75 CC0 Breaking/Falling/Hit SFX | Rubberduck / frances | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | CC0 1.0 | `hit-flesh-*`、`hit-crit-metal-*`、`hit-poise-break-*`、`execute-ink-*`、`player-hurt-*` |
| 50 RPG Sound Effects (Kenney RPG Audio) | Kenney | https://opengameart.org/content/50-rpg-sound-effects | CC0 1.0 | `step-stone-*`、`jump-cloth-*`、`land-stone-*`、`hit-flesh-*`（`chop`/`knifeSlice`）、`execute-ink-*`（`metalLatch` 归鞘）、`ui-click/equip/unequip-*` |
| Battle Sound Effects | remaxim / artisticdude | https://opengameart.org/content/battle-sound-effects | CC0 1.0 | `swing-heavy-*` |
| Different Steps on Wood/Stone/Leaves/Gravel/Mud | kdd / qubodup | https://opengameart.org/content/different-steps-on-wood-stone-leaves-gravel-and-mud | CC0 1.0 | 脚步参考素材库 |

## 背景音乐（`public/assets/audio/bgm/*.ogg`）

沿用项目既有古风氛围 BGM 资产（缺失时静默降级，绝不回退电子蜂鸣）。

---

## V7.3 新增 6 池战斗 / 反馈音效（`assets/audio/sfx/`，24 文件，全部真实 CC0 录音）

> 更新：T-023 V7.3（2026-12）—— 从 OpenGameArt 公开 **CC0 1.0 Universal（Public Domain）** 真实录音包下载原始素材，
> 使用 `artifacts/audio-v73/build_audio_v73.py`（ffmpeg 9.0.2）做截取 / 分层 / 0~22ms 错峰混音 / 频段塑形 / 响度统一（-14 LUFS）
> 与 true-peak ≤ -1.0 dBTP 限幅母带，输出 48 kHz OGG Vorbis。逐变体来源层、增益、延迟、实测 LUFS / dBTP 见
> `artifacts/audio-v73/audio_v73_manifest.json`。严禁程序合成，所有声音均源自下列真实录音。

| 音频包名称 | 原作者 / 上传者 | 来源链接 | 协议 | 用途映射（V7.3 新池） |
| --- | --- | --- | --- | --- |
| 20 Sword Sound Effects (Attacks and Clashes) | StarNinjas / MedicineStorm | https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes | CC0 1.0 | `parry-clang-*`（`sword_clash.1/2/3/5/8.ogg` 清脆弹反金铁主层） |
| Metal Impact Sounds | BMacZero | https://opengameart.org/content/metal-impact-sounds | CC0 1.0 | `parry-clang-*`（`clink1/2/3` `bing1` `bong1` 金属高频/钟形尾音）、`hit-heavy-thud-*` / `guard-block-*`（`thud2` `thud3` 低频闷响层） |
| 100 CC0 SFX | rubberduck | https://opengameart.org/content/100-cc0-sfx | CC0 1.0 | `level-up-gong-*`（`gong_01/02` `bell_01/02/03` 升级钟震）、`red-glint-warn-*`（`bell_*` `metal_*` 危险前摇铃振/金属张力） |
| Impact | qubodup | https://opengameart.org/content/impact | CC0 1.0 | `hit-heavy-thud-*`（`qubodupImpactMeat01/02` `Stone` `Wood` 重击躯体/落点主层）、`guard-block-*`（`Wood` `Meat01` `Stone` 沉闷碰撞） |
| Punch | qubodup | https://opengameart.org/content/punch | CC0 1.0 | `hit-heavy-thud-*`（`qubodupPunch01` 拳拳到肉中低频层） |
| 75 CC0 breaking / falling / hit sfx | rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx | CC0 1.0 | `hit-heavy-thud-*`（`bfh1_hit_02/04` 打击质感层）、`guard-block-*`（`bfh1_hit_06` 挡格主层） |
| Liquid Bottle Drink Set | qubodup | https://opengameart.org/content/liquid-bottle-drink-set | CC0 1.0 | `gourd-drink-*`（`swallow-01..04.flac` 吞咽主层、`bottle-open-01.flac` 开塞轻响） |
| 202 More Sound Effects | OwlishMedia | https://opengameart.org/content/202-more-sound-effects | CC0 1.0 | `gourd-drink-*`（`Drink/Drink_01/02/03/05.wav` 饮液错峰叠层） |
| RPG Sound Pack | artisticdude | https://opengameart.org/content/rpg-sound-pack | CC0 1.0 | `guard-block-*`（`inventory/metal-small1.wav` 闷金属边） |

**新池 → 游戏事件挂点**：`parry_clang` 完美弹反；`guard_block` 普通格挡/弹反叠层；`hit_heavy_thud` 重击终结/暴击/破韧低频层；
`gourd_drink` 饮灯油葫芦回血；`level_up_gong` 升级钟震；`red_glint_warn` 敌人红光危险前摇（含 520ms 冷却防刷屏）。

---

## V8.2 锁定真实录音 10 条 / 11 槽 + 7 预留热替换槽（`assets/audio/boss_mojia/` + `assets/audio/sfx_custom/`）

> 更新：T-028 V8.2 —— 全部经 Freesound 公开页面/公开预览 URL（无需登录）获取 HQ 预览流，FFmpeg 9.0.2 转 48 kHz 立体声 OGG Vorbis（`-c:a libvorbis -q:a 5`）。零合成正弦波；墨蛟 Boss 槽位零金属刀剑池引用。

| 槽位 | 文件 | Freesound 作者 / ID | 许可 | 裁剪 / 转换 |
| --- | --- | --- | --- | --- |
| `boss_mojia.roar` | `assets/audio/boss_mojia/mojia_roar.ogg` | Breviceps / 466830《Dragon: Snarl, Roar + Attack》 | CC0 1.0 | 原速 48k；pitch 0.72~0.85 |
| `boss_mojia.sweep` | `assets/audio/boss_mojia/mojia_sweep.ogg` | Qvantor / 877977《Whoosh Deep Heavy》 | CC0 1.0 | 裁前 0.7s；pitch 0.65~0.78 |
| `boss_mojia.telegraph` | `assets/audio/boss_mojia/mojia_telegraph.ogg` | bevibeldesign / 315800《dragon roar breathy 3.aiff》 | CC0 1.0 | 原速 48k；pitch 0.78~0.92 |
| `boss_mojia.stagger` & `boss_mojia.death` | `assets/audio/boss_mojia/mojia_death_cave.ogg` | Thimblerig / 640706《Chained Monster 1 - SEA CAVE.wav》 | CC-BY 4.0 | 源 24.8s 起裁 6.0s；pitch 0.80~0.95（共用） |
| `boss_mojia.intro_roar` | `assets/audio/boss_mojia/mojia_intro_roar.ogg` | Mateusz_Chenc / 504747《Dragon Roar》 | CC0 1.0 | 裁前 2.0s；pitch 0.78~0.88；BGM duck -8.0dB |
| `skill.blade_wave` | `assets/audio/sfx_custom/skill_blade_wave.ogg` | qubodup / 184422《Sword Slash Attack》 | CC-BY 4.0 | 原速 48k；pitch 1.05~1.20 |
| `skill.dash_step` | `assets/audio/sfx_custom/skill_dash.ogg` | Robinhood76 / 640210《11204 ghostly pass whoosh.wav》（Packs 6417 Swoosh WHOOSH air effects） | CC-BY-NC 4.0 | 源 0.3s 起裁 2.6s；pitch 0.95~1.12 |
| `skill.seal_break` | `assets/audio/sfx_custom/skill_seal_break.ogg` | Qvantor / 879267《Metal Impact》 | CC0 1.0 | 原速 48k；pitch 0.85~1.00 |
| `skill.lantern_ward` | `assets/audio/sfx_custom/skill_ward_gong.ogg` | kevp888 / 710760《CD_VIE_009FX_Gong_3》 | CC-BY 4.0 | 原速 48k；pitch 0.90~1.05 |
| `combat.parry_perfect` | `assets/audio/sfx_custom/parry_perfect.ogg` | ethanchase7744 / 439508《Badass Sword Clang!.wav》 | CC0 1.0 | 原速 48k；pitch 0.96~1.08 |

预留热替换槽（`data/sfx_config.json`，`reserved: true`，当前指向既有真实 CC0 占位音，改 `path`/`paths` 即可热替换）：`combat.execute`、`ui.level_up`、`ui.mastery_chime`、`world.chest_open_t1..t4`（共 7 槽）。

---

## V9.6 新增 / 调整音效（`assets/audio/sfx/`）

| 文件 | 作者 / 来源 | 许可 | 处理 |
| --- | --- | --- | --- |
| `hammer-whoosh-1..4.ogg` | Qvantor / 877977《Whoosh Deep Heavy》(Freesound) | CC0 1.0 | V9.7 由 V9.6 专属重型 whoosh 直接更名（V9.6 专属重型 whoosh 文件更名，内容零变）；由 `assets/audio/boss_mojia/mojia_sweep.ogg` 截取 0.03s 起 0.66s，asetrate 0.76/0.84/0.93/1.02 变调 + 35Hz 高通 / 4.2kHz 低通 + 淡入淡出 + -15 LUFS 母带（48kHz 单声道 OGG，零合成）；专供 `sfx.weapon.hammer.swing` 回退，与 sword/greatsword/spear 槽零文件重叠。 |

## V9.7 新增 / 调整音效（`assets/audio/sfx/`，全部真实 CC0 派生，零合成）

| 文件 | 作者 / 来源 | 许可 | 处理 |
| --- | --- | --- | --- |
| `execute-ink-whoosh-1..4.ogg` | artisticdude / qubodup《Swishes Sound Pack》`dash-whoosh-1..4.ogg` | CC0 1.0 | V9.7 `combat.execute` 通用水墨破风「咻」一声：FFmpeg 由 CC0 dash-whoosh-1..4 分别 1.26/1.18/1.32/1.12 变调 + 180Hz 高通 / 6.8kHz 低通 + 0.26s 裁剪 + 淡入淡出 + 音量 1.2，48kHz 单声道 OGG，零金属/剑鸣/合成；适配全部武器。 |
