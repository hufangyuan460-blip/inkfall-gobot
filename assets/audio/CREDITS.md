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
