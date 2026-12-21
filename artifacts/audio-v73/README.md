# V7.3 音频审计与复现（artifacts/audio-v73）

- `build_audio_v73.py`：可复现构建脚本。下载 OpenGameArt CC0 1.0 原始录音包到 `--src`（默认 /tmp/inkfall_audio_src，自动解包 `.zip` / `.7z`），
  按 `POOLS` 定义的层（源文件 / 起始 / 时长 / 增益 / 延迟 / 变调 / 滤波）用 ffmpeg 分层错峰混音，闭环校准到 **-14 LUFS** 且 **true peak ≤ -1.0 dBTP**，
  输出 48 kHz OGG Vorbis 到 `assets/audio/sfx/<pool>-N.ogg`（6 池 × 4 变体 = 24 文件）。
- `audio_v73_manifest.json`：逐变体母带实测（duration / LUFS / dBTP）与每一层的源文件、延迟、增益、变调、滤镜，便于审计与复现。
- `audition.html`：浏览器试听页（相对路径指向 `../../assets/audio/sfx/*.ogg`），列出每池事件挂点与变体实测参数。
- 原始大体积下载包不纳入仓库；重新运行脚本即可完整重建（`python artifacts/audio-v73/build_audio_v73.py`，`.7z` 需要 `py7zr`）。
- 来源包/作者/URL/协议/用途映射全部登记在 `assets/audio/CREDITS.md`（V7.3 段）。
