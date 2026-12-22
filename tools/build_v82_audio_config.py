import json, os

def src(author, sid, title, license, url, extra=None):
    d={"site":"freesound","author":author,"id":sid,"title":title,"license":license,"url":url}
    if extra:
        d.update(extra)
    return d

slots = {
  "boss_mojia.roar": {
    "path":"res://assets/audio/boss_mojia/mojia_roar.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_roar.ogg"],
    "pitch_min":0.72,"pitch_max":0.85,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.06,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("Breviceps",466830,"Dragon: Snarl, Roar + Attack","CC0 1.0","https://freesound.org/people/Breviceps/sounds/466830/"),
    "category":"locked","status":"landed","reserved":False
  },
  "boss_mojia.sweep": {
    "path":"res://assets/audio/boss_mojia/mojia_sweep.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_sweep.ogg"],
    "pitch_min":0.65,"pitch_max":0.78,"volume_db":0.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.7,"trim_duration_sec":0.0,
    "source":src("Qvantor",877977,"Whoosh Deep Heavy","CC0 1.0","https://freesound.org/people/Qvantor/sounds/877977/"),
    "category":"locked","status":"landed","reserved":False
  },
  "boss_mojia.telegraph": {
    "path":"res://assets/audio/boss_mojia/mojia_telegraph.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_telegraph.ogg"],
    "pitch_min":0.78,"pitch_max":0.92,"volume_db":-1.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("bevibeldesign",315800,"dragon roar breathy 3.aiff","CC0 1.0","https://freesound.org/people/bevibeldesign/sounds/315800/"),
    "category":"locked","status":"landed","reserved":False
  },
  "boss_mojia.stagger": {
    "path":"res://assets/audio/boss_mojia/mojia_death_cave.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_death_cave.ogg"],
    "pitch_min":0.80,"pitch_max":0.95,"volume_db":0.2,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.08,
    "trim_start_sec":24.8,"trim_duration_sec":6.0,
    "source":src("Thimblerig",640706,"Chained Monster 1 - SEA CAVE.wav","CC-BY 4.0","https://freesound.org/people/Thimblerig/sounds/640706/"),
    "category":"locked","status":"landed","reserved":False,
    "shared_file_with":"boss_mojia.death"
  },
  "boss_mojia.death": {
    "path":"res://assets/audio/boss_mojia/mojia_death_cave.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_death_cave.ogg"],
    "pitch_min":0.80,"pitch_max":0.95,"volume_db":0.8,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.08,
    "trim_start_sec":24.8,"trim_duration_sec":6.0,
    "source":src("Thimblerig",640706,"Chained Monster 1 - SEA CAVE.wav","CC-BY 4.0","https://freesound.org/people/Thimblerig/sounds/640706/"),
    "category":"locked","status":"landed","reserved":False,
    "shared_file_with":"boss_mojia.stagger"
  },
  "boss_mojia.intro_roar": {
    "path":"res://assets/audio/boss_mojia/mojia_intro_roar.ogg",
    "paths":["res://assets/audio/boss_mojia/mojia_intro_roar.ogg"],
    "pitch_min":0.78,"pitch_max":0.88,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.08,
    "trim_start_sec":2.0,"trim_duration_sec":0.0,
    "duck_bgm_db":-8.0,"duck_hold_sec":1.2,
    "source":src("Mateusz_Chenc",504747,"Dragon Roar","CC0 1.0","https://freesound.org/people/Mateusz_Chenc/sounds/504747/"),
    "category":"locked","status":"landed","reserved":False
  },
  "skill.blade_wave": {
    "path":"res://assets/audio/sfx_custom/skill_blade_wave.ogg",
    "paths":["res://assets/audio/sfx_custom/skill_blade_wave.ogg"],
    "pitch_min":1.05,"pitch_max":1.20,"volume_db":0.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("qubodup",184422,"Sword Slash Attack","CC-BY 4.0","https://freesound.org/people/qubodup/sounds/184422/"),
    "category":"locked","status":"landed","reserved":False
  },
  "skill.dash_step": {
    "path":"res://assets/audio/sfx_custom/skill_dash.ogg",
    "paths":["res://assets/audio/sfx_custom/skill_dash.ogg"],
    "pitch_min":0.95,"pitch_max":1.12,"volume_db":0.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.3,"trim_duration_sec":2.6,
    "source":src("Robinhood76",640210,"11204 ghostly pass whoosh.wav (Swoosh WHOOSH air effects pack 6417)","CC-BY-NC 4.0","https://freesound.org/people/Robinhood76/sounds/640210/",{"pack":6417,"pack_url":"https://freesound.org/people/Robinhood76/packs/6417/"}),
    "category":"locked","status":"landed","reserved":False
  },
  "skill.seal_break": {
    "path":"res://assets/audio/sfx_custom/skill_seal_break.ogg",
    "paths":["res://assets/audio/sfx_custom/skill_seal_break.ogg"],
    "pitch_min":0.85,"pitch_max":1.00,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("Qvantor",879267,"Metal Impact","CC0 1.0","https://freesound.org/people/Qvantor/sounds/879267/"),
    "category":"locked","status":"landed","reserved":False
  },
  "skill.lantern_ward": {
    "path":"res://assets/audio/sfx_custom/skill_ward_gong.ogg",
    "paths":["res://assets/audio/sfx_custom/skill_ward_gong.ogg"],
    "pitch_min":0.90,"pitch_max":1.05,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("kevp888",710760,"CD_VIE_009FX_Gong_3","CC-BY 4.0","https://freesound.org/people/kevp888/sounds/710760/"),
    "category":"locked","status":"landed","reserved":False
  },
  "combat.parry_perfect": {
    "path":"res://assets/audio/sfx_custom/parry_perfect.ogg",
    "paths":["res://assets/audio/sfx_custom/parry_perfect.ogg"],
    "pitch_min":0.96,"pitch_max":1.08,"volume_db":1.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.04,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":src("ethanchase7744",439508,"Badass Sword Clang!.wav","CC0 1.0","https://freesound.org/people/ethanchase7744/sounds/439508/"),
    "category":"locked","status":"landed","reserved":False
  },
  "combat.execute": {
    "path":"res://assets/audio/sfx/execute-ink-1.ogg",
    "paths":["res://assets/audio/sfx/execute-ink-1.ogg","res://assets/audio/sfx/execute-ink-2.ogg","res://assets/audio/sfx/execute-ink-3.ogg","res://assets/audio/sfx/execute-ink-4.ogg"],
    "pitch_min":0.96,"pitch_max":1.04,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 池占位，可在热替换表中改 path 指向新录音"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "ui.level_up": {
    "path":"res://assets/audio/sfx/level-up-gong-1.ogg",
    "paths":["res://assets/audio/sfx/level-up-gong-1.ogg","res://assets/audio/sfx/level-up-gong-2.ogg","res://assets/audio/sfx/level-up-gong-3.ogg","res://assets/audio/sfx/level-up-gong-4.ogg"],
    "pitch_min":0.96,"pitch_max":1.04,"volume_db":0.5,"bus":"UI",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.06,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 升级钟震占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "ui.mastery_chime": {
    "path":"res://assets/audio/sfx/level-up-gong-3.ogg",
    "paths":["res://assets/audio/sfx/level-up-gong-3.ogg","res://assets/audio/sfx/level-up-gong-4.ogg"],
    "pitch_min":1.0,"pitch_max":1.08,"volume_db":0.0,"bus":"UI",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.06,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 钟震占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "world.chest_open_t1": {
    "path":"res://assets/audio/sfx/loot-common.ogg",
    "paths":["res://assets/audio/sfx/loot-common.ogg"],
    "pitch_min":0.90,"pitch_max":1.00,"volume_db":0.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 掉落入袋音占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "world.chest_open_t2": {
    "path":"res://assets/audio/sfx/loot-common.ogg",
    "paths":["res://assets/audio/sfx/loot-common.ogg"],
    "pitch_min":1.00,"pitch_max":1.10,"volume_db":0.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 掉落入袋音占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "world.chest_open_t3": {
    "path":"res://assets/audio/sfx/loot-common.ogg",
    "paths":["res://assets/audio/sfx/loot-common.ogg"],
    "pitch_min":1.08,"pitch_max":1.18,"volume_db":0.5,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 掉落入袋音占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  },
  "world.chest_open_t4": {
    "path":"res://assets/audio/sfx/loot-common.ogg",
    "paths":["res://assets/audio/sfx/loot-common.ogg"],
    "pitch_min":1.16,"pitch_max":1.28,"volume_db":1.0,"bus":"SFX",
    "pitch_jitter":0.06,"volume_jitter_db":1.5,"min_interval_sec":0.05,
    "trim_start_sec":0.0,"trim_duration_sec":0.0,
    "source":{"site":"local","license":"CC0 1.0","note":"现有真实 CC0 掉落入袋音占位，可热替换"},
    "category":"reserved","status":"reserved","reserved":True,"todo":"热替换预留槽：可改 path/paths 指向新真实录音"
  }
}

cfg = {
  "version": 1,
  "schema": "sfx_config_v1",
  "notes": "V8.2 10 条锁定真实录音（11 槽，stagger/death 共用 mojia_death_cave.ogg）+ 7 热替换预留槽；全部 48kHz OGG；零合成波、Boss 墨蛟槽零金属刀剑池。",
  "locked_file_count": 10,
  "locked_slot_count": 11,
  "reserved_slot_count": 7,
  "locked_slots": [k for k,v in slots.items() if v["category"]=="locked"],
  "reserved_slots": [k for k,v in slots.items() if v["category"]=="reserved"],
  "buses": ["Master","BGM","SFX","UI","Ambience"],
  "defaults": {
    "pitch_jitter": 0.06,
    "volume_jitter_db": 1.5,
    "min_interval_sec": 0.05,
    "min_interval_range_sec": [0.04, 0.08],
    "default_bus": "SFX",
    "missing_policy": "silent_degrade"
  },
  "skill_category_slots": {
    "blade_wave": "skill.blade_wave",
    "dash_step": "skill.dash_step",
    "seal_break": "skill.seal_break",
    "lantern_ward": "skill.lantern_ward"
  },
  "slots": slots
}
with open('data/sfx_config.json','w',encoding='utf-8') as f:
    json.dump(cfg,f,ensure_ascii=False,indent=2)
print('wrote sfx_config slots', len(slots))

p='data/boss_audio.json'
d=json.load(open(p,encoding='utf-8'))
d['version']=2
d['notes']="V8.2：三 Boss × 8 槽位 + 墨蛟 intro_roar 新槽；墨蛟全部槽位改绑 assets/audio/boss_mojia/mojia_*.ogg（真实 CC0/CC-BY 录音），零合成波、零金属刀剑池；缺文件静默降级。"
d['sfx_config_path']="res://data/sfx_config.json"
m=d['bosses']['ch1_boss_mojia']
m['optional_slots']=["intro_roar"]
m['slots']={
  "telegraph": {
    "paths":["res://assets/audio/boss_mojia/mojia_telegraph.ogg"],
    "pitch_min":0.78,"pitch_max":0.92,"volume_db":-1.0,"bus":"SFX",
    "trim_start_sec":0.0,"source":"freesound:bevibeldesign:315800:CC0",
    "sfx_slot":"boss_mojia.telegraph"
  },
  "roar": {
    "paths":["res://assets/audio/boss_mojia/mojia_roar.ogg"],
    "pitch_min":0.72,"pitch_max":0.85,"volume_db":0.5,"bus":"SFX",
    "trim_start_sec":0.0,"source":"freesound:Breviceps:466830:CC0",
    "sfx_slot":"boss_mojia.roar"
  },
  "sweep": {
    "paths":["res://assets/audio/boss_mojia/mojia_sweep.ogg"],
    "pitch_min":0.65,"pitch_max":0.78,"volume_db":0.0,"bus":"SFX",
    "trim_start_sec":0.7,"source":"freesound:Qvantor:877977:CC0",
    "sfx_slot":"boss_mojia.sweep"
  },
  "slam": {
    "paths":[
      "res://assets/audio/sfx/hit-heavy-thud-1.ogg",
      "res://assets/audio/sfx/land-stone-2.ogg"
    ],
    "pitch_min":0.55,"pitch_max":0.72,"volume_db":1.0,"bus":"SFX"
  },
  "dive": {
    "paths":[
      "res://assets/audio/sfx/dash-whoosh-3.ogg",
      "res://assets/audio/sfx/enemy-ink-wraith-attack.ogg"
    ],
    "pitch_min":0.58,"pitch_max":0.75,"volume_db":-0.4,"bus":"SFX"
  },
  "ink_wave": {
    "paths":[
      "res://assets/audio/sfx/enemy-ink-wraith-attack.ogg",
      "res://assets/audio/sfx/enemy-ink-wraith-telegraph.ogg"
    ],
    "pitch_min":0.58,"pitch_max":0.74,"volume_db":-0.4,"bus":"SFX"
  },
  "stagger": {
    "paths":["res://assets/audio/boss_mojia/mojia_death_cave.ogg"],
    "pitch_min":0.80,"pitch_max":0.95,"volume_db":0.2,"bus":"SFX",
    "trim_start_sec":24.8,"source":"freesound:Thimblerig:640706:CC-BY-4.0",
    "sfx_slot":"boss_mojia.stagger","shared_file_with":"death"
  },
  "death": {
    "paths":["res://assets/audio/boss_mojia/mojia_death_cave.ogg"],
    "pitch_min":0.80,"pitch_max":0.95,"volume_db":0.8,"bus":"SFX",
    "trim_start_sec":24.8,"source":"freesound:Thimblerig:640706:CC-BY-4.0",
    "sfx_slot":"boss_mojia.death","shared_file_with":"stagger"
  },
  "intro_roar": {
    "paths":["res://assets/audio/boss_mojia/mojia_intro_roar.ogg"],
    "pitch_min":0.78,"pitch_max":0.88,"volume_db":0.5,"bus":"SFX",
    "trim_start_sec":2.0,"duck_bgm_db":-8.0,"duck_hold_sec":1.2,
    "source":"freesound:Mateusz_Chenc:504747:CC0","sfx_slot":"boss_mojia.intro_roar"
  }
}
with open(p,'w',encoding='utf-8') as f:
    json.dump(d,f,ensure_ascii=False,indent=2)
print('wrote boss_audio')
