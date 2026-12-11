# 《光蚀之屿 · Luxnoria》

基于 **Godot 4.7.2 + Apple Metal (Forward+)** 开发的 **「晴海绘本 × 轻悬疑羁绊」** 开放世界动作探索 RPG（完整世界观与美术规范见 `docs/WORLD_AND_ART_BIBLE.md`）。

## 1. 核心特色

- **晴海绘本群岛（主岛 + 4 座外海孤岛，`r = 520m`）**：
  - 60-30-10 日光海盐美学：15:42 黄金斜阳默认光影，自动在晴空 / 细雨 / 轻雪与昼夜间平顺流转（`[F10]` 可唤出调试抽屉）。
  - 涵盖山顶折光白塔、西坡西风帆坊与风车塔、东谷风铃草坡、南湾晴风港与 6 阶段白帆船坞建造、东崖瀑布石拱桥、西南吊桥及 4 座外海卫星岛。
- **VRM 4 人小队零卡顿切换 + 通用人形动捕物理**：
  - `[1]-[4]` / `[Tab]` 即时切换预实例化 4 人小队，非当前队员暂停模拟节省 CPU 与功耗。
  - `MocapRetargetLibrary`（Quaternius CC0 通用人形重定向 + 30 指骨解剖学微蜷 + 世界空间稳头 + `game/assets/animations/personas/` 分角色动捕覆盖接口）+ `AnimationTree` `BlendSpace1D` 连续速度混合 + `HeroGazeModifier` + 局部空间 SpringBone 防翻裙。
  - 骨骼贴合观海长椅坐姿、`WindWingsRig` 折光风帆滑翔/收帆缓降、`GPUTrail3D` 刀光与 `[Q]` 电影级终结技。
- **核心玩法闭环**：
  - 6 处旧物记忆回声收集（`EchoQuestSystem`，原子写存档 + `.bak` 回落）、船坞阶段建造与雾散归人回归（`IslandEcology`）、4 尊蚀影守卫战斗（`MistSentinelSystem`）、6 道上升气流与 20 个跨海加速风环及东海樱岛 45s 限时竞速（`SkyWindCurrents`）。

---

## 2. 工程目录结构

```text
Luxnoria/                                # Git 仓库根目录（非 res://）
├── README.md                            # 本说明文档
├── docs/WORLD_AND_ART_BIBLE.md          # 世界观、五幕主线与晴海绘本美术圣经
├── tools/Godot.app                      # Godot 4.7.2 macOS Universal 二进制（不入库）
├── launchers/                           # macOS 原生双击启动器（指向 game/）
│   ├── Luxnoria.app                     # 主游戏启动器
│   └── Luxnoria-ModelViewer.app         # 全模型展厅启动器
├── qa/                                  # 自动化 QA 门禁与实机视觉回归
│   ├── run_qa.sh                        # 统一门禁（--unit / --smoke / --visual-only / --baseline / --replay）
│   ├── QA_GUIDE.md                      # QA 体系指南
│   └── screenshots/                     # 巡检宫格图、telemetry.json 与 2x2 实机预览图
└── game/                                # ← 唯一真源 Godot 4 项目根（res://）
    ├── project.godot                    # Forward+ / Jolt Physics / 120 FPS / 已启用 vrm, mtoon, GPUTrail
    ├── autoload/hot_reloader.gd         # 开发期 .gdshader / .gd 热重载（导出包自动禁用）
    ├── core/                            # island_math.gd / sound_fx.gd / vrm_loader.gd / game_data.gd / stylized_assets.gd
    ├── data/                            # quests.json / lore.json
    ├── entities/
    │   ├── player/                      # island_hero.gd / mocap_retarget_library.gd / hero_gaze_modifier.gd / anime_locomotion_synthesizer.gd / clean_humanoid_rig.gd / wind_wings_rig.gd
    │   └── combat/                      # mist_sentinel_system.gd
    ├── world/
    │   ├── levels/                      # main.tscn / model_viewer.tscn
    │   └── scripts/                     # island_world.gd / island_districts.gd / island_ecology.gd / echo_quest_system.gd / sky_wind_currents.gd / model_viewer.gd
    ├── ui/                              # island_hud.gd / title_overlay.gd / stamina_wheel.gd
    ├── assets/                          # characters/ / animations/ / audio/ / shaders/ / models/（含 .gdignore）
    └── tests/                           # test_runner.tscn / test_invariants.gd / auto_qa.gd
```

---

## 3. 快速上手与 QA 门禁

### 启动游戏 / 模型展厅
- **双击启动**：`launchers/Luxnoria.app` 或 `launchers/Luxnoria-ModelViewer.app`
- **命令行启动**：
  ```bash
  ./tools/Godot.app/Contents/MacOS/Godot --path game
  ./tools/Godot.app/Contents/MacOS/Godot --path game res://world/levels/model_viewer.tscn
  ```

### 运行 QA 自动化门禁
```bash
./qa/run_qa.sh --unit          # 核心系统不变量单元测试（headless，毫秒级）
./qa/run_qa.sh --smoke         # 全量导入 + 语法/着色器/零泄漏冒烟
./qa/run_qa.sh --visual-only   # 实机 16 宫格自动巡检与门禁
./qa/run_qa.sh                 # 完整门禁（smoke + unit + visual）
./tools/Godot.app/Contents/MacOS/Godot --path game --resolution 1280x720 -- --capture-preview
```

---

## 4. 环境准备与第三方资产说明

本仓库仅包含项目源码、着色器、场景配置及可自由再分发的开源依赖，**不包含**大体积引擎二进制与受许可限制的第三方角色模型：

1. **Godot 引擎**：请自行下载 **Godot 4.7.2 (macOS Universal / Forward+)** 并放置于 `tools/Godot.app`（或系统 `/Applications/Godot.app`）。
2. **角色 VRM 模型**：请将具备合法使用权限的 4 位主角 VRM 模型放置于 `game/assets/characters/`（对应 `hero_lingyun.vrm`、`hero_shuangren.vrm`、`hero_cangheng.vrm`、`hero_miti.vrm`），NPC 与野生动物模型放置于 `game/assets/models/`。
3. **第三方开源致谢**：
   - [godot-vrm](https://github.com/V-Sekai/godot-vrm) & MToon Shader（MIT）
   - [GPUTrail](https://github.com/celyk/godot-useful-stuff)（MIT）
   - [Quaternius Universal Animation Library](https://quaternius.com/)（CC0）
   - [Kenney RPG & Impact Audio](https://kenney.nl/)（CC0）

## 5. 开源许可

本项目自研代码与着色器采用 [MIT License](LICENSE) 开源。
