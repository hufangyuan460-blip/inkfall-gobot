#!/usr/bin/env python3
"""V7.3 音频素材构建脚本（可审计 / 可复现）。

从 OpenGameArt 公开 CC0 1.0 真实录音包下载原始素材，使用 ffmpeg 做
截取 / 分层 / 错峰混音 / 频段塑形 / 响度统一（-14 LUFS）/ 限幅（true peak <= -1.0 dBTP），
输出 48 kHz OGG Vorbis 到 assets/audio/sfx/。

用法：
    python artifacts/audio-v73/build_audio_v73.py --src /tmp/inkfall_audio_src
如果 --src 目录不存在，脚本会按 SOURCE_URLS 自动下载并解包（.zip 用 zipfile，
.7z 需要 py7zr；单个 .wav 直接下载）。

输出 6 池 × 4 变体 = 24 个 ogg（每池 4 变体）：
  parry_clang-1..4     清脆弹反金铁鸣响
  hit_heavy_thud-1..4  低频重击闷响 / 重击落点
  guard_block-1..4     格挡沉闷碰撞
  gourd_drink-1..4     饮灯油葫芦 / 回血
  level_up_gong-1..4   升级钟震
  red_glint_warn-1..4  红光危险前摇提示音
"""
from __future__ import annotations

import argparse
import json
import math
import os
import re
import shutil
import subprocess
import sys
import urllib.request
import zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "audio", "sfx")
MANIFEST_OUT = os.path.join(ROOT, "artifacts", "audio-v73", "audio_v73_manifest.json")

UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) InkfallAudioBuild/7.3"

# 全部为 OpenGameArt 公开 CC0 1.0 素材包（下载 URL / 作者 / 协议见 assets/audio/CREDITS.md）
SOURCE_URLS = {
    "sword.zip": "https://opengameart.org/sites/default/files/sword_-_starninjas_1.zip",
    "sword_clash.zip": "https://opengameart.org/sites/default/files/sword_clash_-_starninjas_0.zip",
    "cc0_100.zip": "https://opengameart.org/sites/default/files/100-CC0-SFX_0.zip",
    "more_sounds.zip": "https://opengameart.org/sites/default/files/MoreSounds.zip",
    "breakfall75.zip": "https://opengameart.org/sites/default/files/sfx_breaking_and_falling.zip",
    "qubodup_impact.7z": "https://opengameart.org/sites/default/files/qubodupImpact.7z",
    "qubodup_punch.7z": "https://opengameart.org/sites/default/files/qubodupPunch.7z",
    "qubodup_drink.7z": "https://opengameart.org/sites/default/files/qubodup-bottle-and-drink-sounds.7z",
}

SINGLE_URLS = {
    "bing1.wav": "https://opengameart.org/sites/default/files/bing1.wav",
    "bong1.wav": "https://opengameart.org/sites/default/files/bong1.wav",
    "clink1_0.wav": "https://opengameart.org/sites/default/files/clink1_0.wav",
    "clink2.wav": "https://opengameart.org/sites/default/files/clink2.wav",
    "clink3.wav": "https://opengameart.org/sites/default/files/clink3.wav",
    "thud2.wav": "https://opengameart.org/sites/default/files/thud2.wav",
    "thud3.wav": "https://opengameart.org/sites/default/files/thud3.wav",
}

TARGET_LUFS = -14.0
TRUE_PEAK_LIMIT_DB = -1.0


def run(cmd: list[str], capture: bool = False) -> subprocess.CompletedProcess:
    p = subprocess.run(cmd, stdout=subprocess.PIPE if capture else None,
                       stderr=subprocess.PIPE if capture else None, text=True)
    if p.returncode != 0:
        sys.stderr.write("CMD FAILED: %s\n%s\n" % (" ".join(cmd), (p.stderr or "")[-2000:]))
        raise SystemExit(1)
    return p


def download(url: str, dst: str) -> None:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=120) as r, open(dst, "wb") as f:
        shutil.copyfileobj(r, f)


def ensure_sources(src: str) -> None:
    ex = os.path.join(src, "ex")
    single = os.path.join(src, "single")
    os.makedirs(ex, exist_ok=True)
    os.makedirs(single, exist_ok=True)
    for name, url in SOURCE_URLS.items():
        p = os.path.join(src, name)
        if not os.path.exists(p):
            print("[src] download", name)
            download(url, p)
        d = os.path.join(ex, name.rsplit(".", 1)[0])
        marker = os.path.join(d, ".extracted")
        if not os.path.exists(marker):
            os.makedirs(d, exist_ok=True)
            if name.endswith(".zip"):
                with zipfile.ZipFile(p) as z:
                    z.extractall(d)
            else:
                import py7zr  # 仅 .7z 需要
                with py7zr.SevenZipFile(p, "r") as z:
                    z.extractall(d)
            open(marker, "w").close()
    for name, url in SINGLE_URLS.items():
        p = os.path.join(single, name)
        if not os.path.exists(p):
            print("[src] download", name)
            download(url, p)


def S(src: str, *parts: str) -> str:
    return os.path.join(src, *parts)


# 每层：src(相对 src 目录) / start(秒) / dur(秒, None=整段) / gain_db / filt(ffmpeg 滤镜链) / delay_ms / pitch(倍率)
# pitch != 1.0 通过 asetrate 变速（同时变调）实现，保持真实录音质感。
POOLS: dict[str, list[dict]] = {
    "parry_clang": [
        {"layers": [
            {"src": "ex/sword_clash/sword_clash.1.ogg", "start": 0.0, "dur": 0.64, "gain_db": 0.0},
            {"src": "single/clink1_0.wav", "start": 0.0, "dur": 0.30, "gain_db": -4.0, "delay_ms": 6, "filt": "highpass=f=600"},
            {"src": "single/bing1.wav", "start": 0.0, "dur": 0.50, "gain_db": -8.0, "delay_ms": 12, "filt": "highpass=f=900"},
        ], "dur": 0.72},
        {"layers": [
            {"src": "ex/sword_clash/sword_clash.2.ogg", "start": 0.0, "dur": 0.58, "gain_db": 0.0},
            {"src": "single/clink2.wav", "start": 0.0, "dur": 0.30, "gain_db": -3.5, "delay_ms": 5, "filt": "highpass=f=700"},
            {"src": "ex/cc0_100/bell_02.ogg", "start": 0.0, "dur": 0.45, "gain_db": -12.0, "delay_ms": 10, "pitch": 1.35, "filt": "highpass=f=900"},
        ], "dur": 0.66},
        {"layers": [
            {"src": "ex/sword_clash/sword_clash.5.ogg", "start": 0.0, "dur": 0.54, "gain_db": 0.0},
            {"src": "single/clink1_0.wav", "start": 0.0, "dur": 0.30, "gain_db": -4.0, "delay_ms": 8, "pitch": 1.08, "filt": "highpass=f=650"},
            {"src": "ex/sword_clash/sword_clash.3.ogg", "start": 0.02, "dur": 0.40, "gain_db": -8.0, "delay_ms": 18},
        ], "dur": 0.62},
        {"layers": [
            {"src": "ex/sword_clash/sword_clash.8.ogg", "start": 0.0, "dur": 0.62, "gain_db": 0.0},
            {"src": "single/clink3.wav", "start": 0.0, "dur": 0.28, "gain_db": -4.0, "delay_ms": 4, "filt": "highpass=f=750"},
            {"src": "single/bong1.wav", "start": 0.0, "dur": 0.55, "gain_db": -11.0, "delay_ms": 9, "pitch": 1.6, "filt": "highpass=f=800"},
        ], "dur": 0.70},
    ],
    "hit_heavy_thud": [
        {"layers": [
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactMeat01.flac", "start": 0.0, "dur": 0.44, "gain_db": 0.0, "filt": "bass=g=5:f=85:t=q:w=0.7"},
            {"src": "single/thud2.wav", "start": 0.0, "dur": 0.44, "gain_db": -1.5, "delay_ms": 4, "filt": "lowpass=f=190"},
            {"src": "ex/qubodup_punch/qubodupPunch/qubodupPunch01.flac", "start": 0.0, "dur": 0.38, "gain_db": -3.0, "delay_ms": 8, "filt": "lowpass=f=280"},
        ], "dur": 0.50},
        {"layers": [
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactStone.flac", "start": 0.0, "dur": 0.44, "gain_db": 0.0, "filt": "bass=g=4:f=80:t=q:w=0.7"},
            {"src": "single/thud3.wav", "start": 0.0, "dur": 0.40, "gain_db": -1.5, "delay_ms": 3, "filt": "lowpass=f=200"},
            {"src": "ex/breakfall75/bfh1_hit_02.ogg", "start": 0.0, "dur": 0.34, "gain_db": -7.0, "delay_ms": 10, "filt": "lowpass=f=700"},
        ], "dur": 0.50},
        {"layers": [
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactWood.flac", "start": 0.0, "dur": 0.46, "gain_db": 0.0, "filt": "bass=g=5:f=90:t=q:w=0.7"},
            {"src": "single/thud2.wav", "start": 0.0, "dur": 0.44, "gain_db": -1.0, "delay_ms": 5, "filt": "lowpass=f=170"},
            {"src": "ex/qubodup_punch/qubodupPunch/qubodupPunch01.flac", "start": 0.0, "dur": 0.36, "gain_db": -4.0, "delay_ms": 9, "pitch": 0.92, "filt": "lowpass=f=300"},
        ], "dur": 0.52},
        {"layers": [
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactMeat02.flac", "start": 0.0, "dur": 0.44, "gain_db": 0.0, "filt": "bass=g=5:f=85:t=q:w=0.7"},
            {"src": "single/thud3.wav", "start": 0.0, "dur": 0.40, "gain_db": -1.0, "delay_ms": 4, "filt": "lowpass=f=190"},
            {"src": "ex/breakfall75/bfh1_hit_04.ogg", "start": 0.0, "dur": 0.32, "gain_db": -8.0, "delay_ms": 8, "filt": "lowpass=f=650"},
        ], "dur": 0.50},
    ],
    "guard_block": [
        {"layers": [
            {"src": "single/thud2.wav", "start": 0.0, "dur": 0.34, "gain_db": 0.0, "filt": "lowpass=f=2400"},
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactWood.flac", "start": 0.0, "dur": 0.32, "gain_db": -3.0, "delay_ms": 3, "filt": "lowpass=f=1500"},
            {"src": "single/clink2.wav", "start": 0.0, "dur": 0.24, "gain_db": -10.0, "delay_ms": 5, "filt": "highpass=f=400,lowpass=f=1800"},
        ], "dur": 0.44},
        {"layers": [
            {"src": "single/thud3.wav", "start": 0.0, "dur": 0.32, "gain_db": 0.0, "filt": "lowpass=f=2200"},
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactStone.flac", "start": 0.0, "dur": 0.30, "gain_db": -3.5, "delay_ms": 2, "filt": "lowpass=f=1300"},
            {"src": "single/clink3.wav", "start": 0.0, "dur": 0.22, "gain_db": -11.0, "delay_ms": 4, "filt": "highpass=f=400,lowpass=f=1700"},
        ], "dur": 0.42},
        {"layers": [
            {"src": "ex/breakfall75/bfh1_hit_06.ogg", "start": 0.0, "dur": 0.34, "gain_db": 0.0, "filt": "lowpass=f=2000"},
            {"src": "single/thud2.wav", "start": 0.0, "dur": 0.34, "gain_db": -3.0, "delay_ms": 4, "filt": "lowpass=f=200"},
            {"src": "ex/rpg_sound_pack/RPG Sound Pack/inventory/metal-small1.wav", "start": 0.0, "dur": 0.24, "gain_db": -12.0, "delay_ms": 6, "filt": "lowpass=f=1900"},
        ], "dur": 0.44},
        {"layers": [
            {"src": "ex/qubodup_impact/qubodupImpact/qubodupImpactMeat01.flac", "start": 0.0, "dur": 0.34, "gain_db": 0.0, "filt": "lowpass=f=1600"},
            {"src": "single/thud3.wav", "start": 0.0, "dur": 0.32, "gain_db": -2.5, "delay_ms": 5, "filt": "lowpass=f=190"},
            {"src": "single/clink1_0.wav", "start": 0.0, "dur": 0.22, "gain_db": -11.0, "delay_ms": 5, "pitch": 0.9, "filt": "lowpass=f=1600"},
        ], "dur": 0.42},
    ],
    "gourd_drink": [
        {"layers": [
            {"src": "ex/qubodup_drink/qubodup-bottle-and-drink-sounds/swallow-01.flac", "start": 0.0, "dur": 0.33, "gain_db": 0.0},
            {"src": "ex/more_sounds/Drink/Drink_01.wav", "start": 0.0, "dur": 0.44, "gain_db": -8.0, "delay_ms": 20},
        ], "dur": 0.52},
        {"layers": [
            {"src": "ex/qubodup_drink/qubodup-bottle-and-drink-sounds/swallow-02.flac", "start": 0.0, "dur": 0.72, "gain_db": 0.0},
            {"src": "ex/more_sounds/Drink/Drink_02.wav", "start": 0.0, "dur": 0.42, "gain_db": -9.0, "delay_ms": 40},
        ], "dur": 0.86},
        {"layers": [
            {"src": "ex/qubodup_drink/qubodup-bottle-and-drink-sounds/swallow-03.flac", "start": 0.0, "dur": 0.45, "gain_db": 0.0},
            {"src": "ex/qubodup_drink/qubodup-bottle-and-drink-sounds/bottle-open-01.flac", "start": 0.0, "dur": 0.22, "gain_db": -11.0, "delay_ms": 0},
            {"src": "ex/more_sounds/Drink/Drink_03.wav", "start": 0.0, "dur": 0.42, "gain_db": -8.5, "delay_ms": 40},
        ], "dur": 0.66},
        {"layers": [
            {"src": "ex/qubodup_drink/qubodup-bottle-and-drink-sounds/swallow-04.flac", "start": 0.0, "dur": 0.47, "gain_db": 0.0},
            {"src": "ex/more_sounds/Drink/Drink_05.wav", "start": 0.0, "dur": 0.80, "gain_db": -9.5, "delay_ms": 60},
        ], "dur": 0.92},
    ],
    "level_up_gong": [
        {"layers": [
            {"src": "ex/cc0_100/gong_01.ogg", "start": 0.0, "dur": 1.70, "gain_db": 0.0},
            {"src": "ex/cc0_100/bell_02.ogg", "start": 0.0, "dur": 0.50, "gain_db": -9.0, "delay_ms": 35, "pitch": 0.9},
        ], "dur": 1.80},
        {"layers": [
            {"src": "ex/cc0_100/gong_02.ogg", "start": 0.0, "dur": 1.60, "gain_db": 0.0},
            {"src": "ex/cc0_100/bell_01.ogg", "start": 0.0, "dur": 0.85, "gain_db": -10.0, "delay_ms": 28},
        ], "dur": 1.72},
        {"layers": [
            {"src": "ex/cc0_100/gong_01.ogg", "start": 0.0, "dur": 1.70, "gain_db": 0.0, "pitch": 0.92},
            {"src": "ex/cc0_100/bell_03.ogg", "start": 0.0, "dur": 1.10, "gain_db": -8.0, "delay_ms": 24},
            {"src": "single/bong1.wav", "start": 0.0, "dur": 1.10, "gain_db": -9.0, "delay_ms": 12, "pitch": 0.85},
        ], "dur": 2.00},
        {"layers": [
            {"src": "ex/cc0_100/gong_02.ogg", "start": 0.0, "dur": 1.60, "gain_db": 0.0, "pitch": 1.06},
            {"src": "ex/cc0_100/bell_01.ogg", "start": 0.0, "dur": 0.90, "gain_db": -9.0, "delay_ms": 32, "pitch": 0.94},
            {"src": "ex/cc0_100/metal_04.ogg", "start": 0.02, "dur": 0.70, "gain_db": -14.0, "delay_ms": 16, "filt": "highpass=f=500"},
        ], "dur": 1.78},
    ],
    "red_glint_warn": [
        {"layers": [
            {"src": "ex/cc0_100/bell_03.ogg", "start": 0.0, "dur": 0.50, "gain_db": 0.0, "pitch": 1.32, "filt": "highpass=f=700"},
            {"src": "ex/cc0_100/metal_04.ogg", "start": 0.0, "dur": 0.46, "gain_db": -7.0, "delay_ms": 8, "filt": "highpass=f=900"},
            {"src": "single/bong1.wav", "start": 0.0, "dur": 0.40, "gain_db": -10.0, "delay_ms": 4, "filt": "lowpass=f=260"},
        ], "dur": 0.58},
        {"layers": [
            {"src": "ex/cc0_100/bell_02.ogg", "start": 0.0, "dur": 0.50, "gain_db": 0.0, "pitch": 1.5, "filt": "highpass=f=750"},
            {"src": "ex/cc0_100/metal_07.ogg", "start": 0.0, "dur": 0.46, "gain_db": -8.0, "delay_ms": 6, "filt": "highpass=f=850"},
            {"src": "single/thud3.wav", "start": 0.0, "dur": 0.32, "gain_db": -9.0, "delay_ms": 3, "filt": "lowpass=f=230"},
        ], "dur": 0.58},
        {"layers": [
            {"src": "ex/cc0_100/bell_01.ogg", "start": 0.0, "dur": 0.52, "gain_db": 0.0, "pitch": 1.28, "filt": "highpass=f=650"},
            {"src": "ex/cc0_100/metal_10.ogg", "start": 0.0, "dur": 0.46, "gain_db": -7.5, "delay_ms": 9, "filt": "highpass=f=800"},
            {"src": "single/bong1.wav", "start": 0.0, "dur": 0.36, "gain_db": -10.0, "delay_ms": 5, "pitch": 1.15, "filt": "lowpass=f=280"},
        ], "dur": 0.60},
        {"layers": [
            {"src": "ex/cc0_100/bell_03.ogg", "start": 0.0, "dur": 0.50, "gain_db": 0.0, "pitch": 1.58, "filt": "highpass=f=800"},
            {"src": "ex/cc0_100/metal_02.ogg", "start": 0.0, "dur": 0.26, "gain_db": -6.0, "delay_ms": 7, "filt": "highpass=f=900"},
            {"src": "single/thud2.wav", "start": 0.0, "dur": 0.34, "gain_db": -10.0, "delay_ms": 3, "filt": "lowpass=f=240"},
        ], "dur": 0.58},
    ],
}


def parse_ebur128(text: str) -> tuple[float, float]:
    """返回 (integrated LUFS, true peak dBFS)。"""
    i_vals = re.findall(r"I:\s*(-?[\d.]+)\s*LUFS", text)
    tp = re.findall(r"True peak:\s*\n?\s*Peak:\s*(-?[\d.]+)\s*dBFS", text)
    if not tp:
        tp = re.findall(r"Peak:\s*(-?[\d.]+)\s*dBFS", text)
    if not i_vals or not tp:
        return -70.0, 0.0
    return float(i_vals[-1]), float(tp[-1])


def build_variant(src: str, pool: str, idx: int, spec: dict, tmp: str) -> dict:
    layers = spec["layers"]
    total_dur = float(spec.get("dur", 0.6))
    inputs: list[str] = []
    fparts: list[str] = []
    for li, layer in enumerate(layers):
        path = os.path.join(src, layer["src"])
        if not os.path.exists(path):
            raise FileNotFoundError(path)
        inputs += ["-i", path]
        st = float(layer.get("start", 0.0))
        dur = layer.get("dur")
        chain: list[str] = []
        pitch = float(layer.get("pitch", 1.0))
        if abs(pitch - 1.0) > 1e-4:
            # 变速变调：asetrate 改变采样率后重采样回 48k
            chain.append("aresample=48000")
            chain.append("asetrate=%d" % int(round(48000.0 * pitch)))
        chain.append("aresample=48000")
        if dur is not None:
            chain.append("atrim=start=%.4f:duration=%.4f" % (st, float(dur)))
        elif st > 0.0:
            chain.append("atrim=start=%.4f" % st)
        chain.append("asetpts=PTS-STARTPTS")
        chain.append("aformat=sample_fmts=fltp:channel_layouts=stereo")
        chain.append("volume=%.2fdB" % float(layer.get("gain_db", 0.0)))
        if layer.get("filt"):
            chain.append(str(layer["filt"]))
        delay_ms = int(layer.get("delay_ms", 0))
        if delay_ms > 0:
            chain.append("adelay=%d|%d" % (delay_ms, delay_ms))
        fparts.append("[%d:a]%s[s%d]" % (li, ",".join(chain), li))
    mix_in = "".join("[s%d]" % i for i in range(len(layers)))
    fade_st = max(0.0, total_dur - 0.045)
    fparts.append(
        "%samix=inputs=%d:normalize=0:dropout_transition=0,atrim=duration=%.3f,"
        "afade=t=in:st=0:d=0.003,afade=t=out:st=%.3f:d=0.04,volume=0.0dB[mix]"
        % (mix_in, len(layers), total_dur, fade_st)
    )
    raw_wav = os.path.join(tmp, "%s-%d.raw.wav" % (pool, idx))
    fc = ";".join(fparts)
    run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", *inputs,
         "-filter_complex", fc, "-map", "[mix]", "-ar", "48000", "-ac", "2",
         "-c:a", "pcm_f32le", raw_wav])

    # 响度测量
    p = run(["ffmpeg", "-hide_banner", "-nostats", "-i", raw_wav, "-af", "apad=whole_dur=2.5,ebur128=peak=true:framelog=quiet", "-f", "null", "-"], capture=True)
    lufs, tp = parse_ebur128(p.stderr)
    gain = TARGET_LUFS - lufs if lufs > -69.0 else 0.0
    gain = max(-24.0, min(18.0, gain))
    # 限幅 + 响度闭环校准：确保解码后的 true peak <= -1.0 dBTP 且响度贴近目标 LUFS
    out_name = "%s-%d.ogg" % (pool.replace("_", "-"), idx + 1)
    os.makedirs(OUT_DIR, exist_ok=True)
    out_path = os.path.join(OUT_DIR, out_name)
    g = gain
    lim_db = TRUE_PEAK_LIMIT_DB - 0.6
    lufs2, tp2 = -70.0, 0.0
    for _it in range(8):
        limit_lin = 10.0 ** (lim_db / 20.0)
        af = "volume=%.3fdB,alimiter=limit=%.4f:attack=2:release=50:level=disabled,aresample=48000" % (g, limit_lin)
        run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", raw_wav,
             "-af", af, "-ar", "48000", "-ac", "2", "-c:a", "libvorbis", "-q:a", "6", out_path])
        p2 = run(["ffmpeg", "-hide_banner", "-nostats", "-i", out_path, "-af", "apad=whole_dur=2.5,ebur128=peak=true:framelog=quiet", "-f", "null", "-"], capture=True)
        lufs2, tp2 = parse_ebur128(p2.stderr)
        ok_lufs = abs(lufs2 - TARGET_LUFS) <= 0.6
        ok_tp = tp2 <= TRUE_PEAK_LIMIT_DB - 0.02
        if ok_lufs and ok_tp:
            break
        if not ok_tp:
            lim_db -= max(0.1, tp2 - TRUE_PEAK_LIMIT_DB + 0.12)
        if not ok_lufs:
            g += max(-5.0, min(5.0, TARGET_LUFS - lufs2))
    lufs, tp = lufs2, tp2
    info = {
        "file": "assets/audio/sfx/" + out_name,
        "pool": pool,
        "variant": idx + 1,
        "duration_sec": round(total_dur, 3),
        "integrated_lufs": round(lufs2, 2),
        "true_peak_dbtp": round(tp2, 2),
        "layers": [
            {"source": l["src"], "start": l.get("start", 0.0), "dur": l.get("dur"),
             "gain_db": l.get("gain_db", 0.0), "delay_ms": l.get("delay_ms", 0),
             "pitch": l.get("pitch", 1.0), "filt": l.get("filt", "")}
            for l in layers
        ],
    }
    print("[build] %-28s dur=%.2fs LUFS=%6.2f TP=%6.2f dBTP" % (out_name, total_dur, lufs2, tp2))
    if tp2 > TRUE_PEAK_LIMIT_DB + 0.01:
        raise SystemExit("true peak exceeded limit for %s: %.2f" % (out_name, tp2))
    return info


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="/tmp/inkfall_audio_src")
    ap.add_argument("--tmp", default="/tmp/inkfall_audio_v73_tmp")
    args = ap.parse_args()
    ensure_sources(args.src)
    os.makedirs(args.tmp, exist_ok=True)
    manifest = {"version": 1, "sample_rate": 48000, "format": "ogg_vorbis",
                "target_lufs": TARGET_LUFS, "true_peak_limit_dbtp": TRUE_PEAK_LIMIT_DB,
                "pools": {}}
    for pool, specs in POOLS.items():
        entries = []
        for i, spec in enumerate(specs):
            entries.append(build_variant(args.src, pool, i, spec, args.tmp))
        manifest["pools"][pool] = entries
    os.makedirs(os.path.dirname(MANIFEST_OUT), exist_ok=True)
    with open(MANIFEST_OUT, "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)
    print("[build] manifest ->", MANIFEST_OUT)


if __name__ == "__main__":
    main()
