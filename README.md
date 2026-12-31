# 神秘 Undertale DDD 同人

> 这是一个由神秘 dongo08 花几天时间做出来的 Undertale DDD 同人游戏。

用 **Godot 4.8** 写的 Undertale DDD 同人战斗 Demo：Undertale 的回合制战斗、东方 Project 风格的弹幕、
多敌人对话，以及一套**逐物理帧可复现的录像回放**。

比起一部完整的剧情游戏，它更像一套能跑、能改、能自测的战斗框架 —— 目前装了两章 Boss 战：

| 章节 | 场景 | 内容 | 状态 |
| --- | --- | --- | --- |
| 第 0 章 · Eanaro | `scene/battle/levels/level0/level0.tscn` | 七回合教程：白弹 → 蓝弹 → 橙弹 → 蓝魂重力 → 绿魂盾反 → 紫魂三线 → 黄魂射击 | 主菜单 **E** 进入；还没有结局 |
| 第 0 章后半 · Eanaro s2 | `scene/battle/levels/level0/level0_s2.tscn` | 1 个弹幕回合 + Warp 3D 背景 + 前奏接循环的 BGM | 进行中，还没接进主流程 |
| 第 1 章 · Toriel | `scene/battle/levels/level1/level1_sub_battle.tscn` → `level1.tscn` | 遭遇演出 + 10 个弹幕回合 + 最后一轮「饶恕」与结局 | 主菜单 **Start** 进入 |
| 第 2 章 | `scene/battle/levels/level2/level2.tscn` | 只有场景骨架和 BGM | 占位 |

逻辑分辨率 **640×480**，窗口默认 1280×960（2 倍）；拉伸方式是 `canvas_items + expand`，
窗口比例变了画面也不会变形，多出来的区域直接变成额外可视范围。

## 截图

| | |
| --- | --- |
| ![第 0 章战斗界面](screenshots/battle.jpg)<br>第 0 章 · 战斗界面 | ![蓝魂重力](screenshots/blue_gravity.jpg)<br>蓝魂重力：按住 ↑ 跳过弹墙 |
| ![绿魂护盾](screenshots/green_shield.jpg)<br>绿魂：←→ 转盾，把子弹原路弹回去 | ![紫魂](screenshots/purple.jpg)<br>紫魂：三条弦，←→ 沿线走，↑↓ 换线 |
| ![黄魂射击](screenshots/yellow.jpg)<br>黄魂：按 Z 发射灵魂子弹 | ![蓝弹](screenshots/blue_bullets.jpg)<br>蓝弹：静止不动才不会受伤 |
| ![橙弹](screenshots/orange.jpg)<br>橙弹：保持移动才不会受伤 | ![东方弹幕](screenshots/touhou_bullets.jpg)<br>东方弹幕：17 种弹型 × 黑白 |
| ![TH15 风激光预警](screenshots/th15_laser_warning.jpg)<br>TH15 风激光：滚动虚线预警 + 发射点充能 | ![水平条纹激光](screenshots/th15_laser_stripes.jpg)<br>「条纹深渊」式五排交替水平激光，中间留折线缺口 |
| ![纵向推进中的激光](screenshots/th15_laser_gate.jpg)<br>纵向光束头推进：只伤到已经扫过的部分 | ![从下往上的蓝色激光](screenshots/th15_laser_gate_bottom.jpg)<br>换方向、颜色、缺口和速度，都是同一套 `Th15Laser` |
| ![纯粹的疯狂曲线预警](screenshots/pure_madness_warning.jpg)<br>「纯粹的疯狂」风曲线激光的预警：虚线沿着整条弯道滚动 | ![曲线激光：洋红](screenshots/pure_madness_wave_a.jpg)<br>14 道光束从中心放射，光束头沿正弦轨迹向外推进 |
| ![曲线激光：紫红](screenshots/pure_madness_wave_b.jpg)<br>第二圈相位翻转、波长和幅度改变，弯向相反 | ![直线环收尾](screenshots/pure_madness_straight.jpg)<br>最后换成普通 `Th15Laser` 的直线环收尾 |

## 已经做了什么

**战斗**

- Undertale 的完整行动菜单：`FIGHT / ACT / ITEM / MERCY`，支持多敌人、选敌光标、`查看` + 每个敌人自定义的 ACT 选项
- FIGHT 的时机条判定；伤害公式沿用原作思路（攻击力 × 判条系数 − 防御 × 剩余血量比例，再加 ±5% 随机，完美命中额外加成）
- 道具背包（分页）、回血、使用文本；死亡 / Game Over / 结算演出
- 四档难度 `EASY / NORMAL / HARD / EXTREME`，每轮可以是**四份不同的弹幕脚本**；没做的难度会自动回退到 `normal`

**灵魂与弹幕**

- 五种灵魂全部实装：红（普通）、蓝（重力 + 跳跃）、绿（左右转盾，反弹子弹）、黄（按 Z 发射灵魂子弹）、紫（三条平行弦，沿线移动 + 换线）
- 蓝 / 橙弹规则：蓝色弹幕「移动时受伤」，橙色弹幕「站着不动受伤」，红色弹幕直接秒杀
- 基础弹幕：直线 `NormalBullet`、正弦 `SineBullet`，以及扇形 / 环形 / 定点生成等管理器快捷方法
- 东方风 `TouhouBullet`：17 种弹型（点弹、环玉、米弹、小玉、链弹、针弹、中玉、火弹、剑弹、大玉、札弹、铳弹、小星弹、大星弹、椭弹、蝶弹、光玉）× 黑白两版，每种弹型按原作数据配判定半径；第 0 章已经用它出弹
- TH15 风 `Th15Laser`：滚动细线预警 → 白芯 + 彩色辉光 → 淡出；矩形判定贴着光束铺开，`extend_speed` 可让光束头像 TH15 的扫射激光一样推进；沿用 `HitBox` 的普通 / 蓝 / 橙 / 红规则和无敌帧
- TH15 曲线激光 `Th15CurvedLaser`（纯狐「纯粹的疯狂」风）：光束中心线按正弦横向摆动，也可以用 `custom_path` / `set_custom_points()` 换成任意 `Curve2D` / 点列；光束头沿弯道推进；判定是逐 tick 重新铺的 `CollisionPolygon2D`，只覆盖实际点亮的那段弯道，外圈辉光仍不算判定
- TH15 头部运动学激光 `Th15HeadLaser`：**发射点固定不动**，光头按 `linear_velocity`（世界坐标线速度向量）前进、按 `angular_velocity`（角速度）转向，扫过的轨迹成为光束与判定；`spawn_th15_laser` 传入非零线速度 / 角速度时自动使用它
- 激光拖尾：`tail_retract_speed` + `tail_delay` 让尾端从发射点一侧沿光束追向光头，可见段变成 `[tail_length, current_length]`；直线 / 曲线都支持；`tail_fade_length` 让尾端平滑渐变为透明，**透明渐变区不算判定**，碰撞只覆盖不透明段 `[tail+fade, current_length]`
- 灵魂子弹 `SoulBullet` + 可破坏弹 `BreakableBullet`（黄魂打掉）；护盾 `SoulShield`（绿魂反弹）
- 蓝魂重力、绿魂盾、紫魂弦、黄魂射击、慢速效果、镜头震动、战斗框多边形变形

**叙事与表现**

- 打字机对话框：支持 `[p:秒]` 停顿和 `[w:秒]` 变速；Z 推进、X 跳过整句
- 表情立绘：`ExpressionSet` 把表情名映射到图片，对话里一句 `ExpressionDialog` 就能让立绘自动切换；支持拆图部件（身体 / 眼睛 / 嘴各自转发）
- 多敌人同时说话：`DialogBatch` 把一批对白分到各自的对话框上并行播放
- 主菜单 shader 背景、战斗背景、爆炸 / 血液 / 死亡特效、sRGB alpha 补偿
- 全局 BGM 总线（`BGM` / `SlowBGM`，后者带高通滤波，用于「慢速变奏」）；支持前奏 → 循环尾曲的队列（`BGM.enqueue()`，自动续播时保留 slow / pitch）
- 手机触摸操作：自动显示虚拟摇杆 + Z / X / C / 慢速四个功能键，桌面端不挡画面
- 中 / 英翻译表（`assets/translation/translation.csv`）

**工程**

- 确定性回放：只存「随机种子 + 每物理帧按键掩码」，重跑一遍逐帧一致；支持分段、跳过当前场景、结尾 checksum 校验
- 一套无头自测场景：确定性、录制 / 回放、RNG、输入、触摸、场景加载、弹幕展示
- HDR 2D 下的色彩补偿、旧的黑边填充方案等踩坑记录都在 `docs/`

## 操作

| 操作 | 键盘 | 手机 |
| --- | --- | --- |
| 移动 / 选择 | 方向键 | 左侧虚拟摇杆 |
| 确认 / 推进对话 | `Z` / `Enter` / `Space` | 右下 Z 键 |
| 取消 / 慢速 | `X` / `Shift` | 右下 X 键 |
| 跳过对话 | `C` / `Ctrl` | — |
| 全屏 | `F4` | — |
| 录制中存档并结束本场 | `F5` | — |

## 运行

### 环境

- **Godot 4.8 stable**（`project.godot` 的 `config/features` 写的就是 `4.8`）
- 渲染器：Mobile，2D 开启 HDR（`viewport/hdr_2d=true`），纹理过滤为最近邻（像素风）
- 桌面导出只需要标准导出模板；Android 导出需要自备 Android SDK / JDK

### 编辑器

用 Godot 4.8 打开 `project.godot`，等首次导入完成，`F5` 运行。主场景就是
`scene/UI/main_menu/main_menu.tscn`，没有额外的包装场景。

### 命令行

```powershell
# 直接跑
& "E:\game_program\Godot\Godot_v4.8-stable_win64_console.exe" --path .

# 无头跑自测（不弹窗口）
& "E:\game_program\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path . res://tools/DeterminismTest.tscn
```

### 导出

`export_presets.cfg` 里有三个预设：

| 预设 | 产物 | 说明 |
| --- | --- | --- |
| Windows Desktop | `build/undertale ddd.exe` | 需要已配置的导出模板 |
| Android | `build/undertale ddd.apk` | 已开启签名，包名 `com.example.$genname` |
| Web | 未填路径 | 预留 |

`build/` 在 `.gitignore` 里，仓库不带二进制。当前工作区保留了一份 180 MB 的 APK，方便直接装手机试。

## 项目结构

```text
undertale-ddd/
├─ project.godot              # 分辨率、输入映射、autoload、物理 / 渲染设置
├─ scene/
│  ├─ battle/                 # 战斗通用场景：battle / sub_battle / soul / bullets / 战斗框 / 按钮
│  │  └─ levels/              # 各章节：level0 / level1 / level2 / test
│  ├─ UI/                     # 主菜单、Game Over、选敌界面原型
│  └─ effect/                 # 爆炸、血液、死亡、随机扰动
├─ scripts/
│  ├─ battle/                 # BattleData / EnemyStatus / 回合管理器 / 子弹（含可破坏弹）
│  ├─ replay/                 # BattleClock / BattleInput / BattleRNG / BattleReplay
│  ├─ dialog/                 # 对话资源 + DialogDirector
│  ├─ player/                 # 玩家状态、道具
│  ├─ global/                 # Global（场景切换 / 难度）、BGM
│  └─ UI/                     # 主菜单 / Game Over / 选敌界面原型（旧 TouchControls 脚本已不使用）
├─ shader/                    # 加性去色、sRGB alpha、背景、光束 / 爆炸
├─ resource/                  # 战斗数据 .tres、表情表、道具
├─ assets/                    # 音频 / 字体 / 音效 / 贴图 / 翻译
├─ tools/                     # 自测场景 + 截屏工具（.tscn 直接 F6 跑）
├─ screenshots/               # README 用的 900px 截图
├─ docs/                      # 设计笔记与截图（本机未提交，见文末）
├─ UndertaleAssets/           # 原版 Undertale 素材参考（未提交）
├─ UnpackedDDD/               # 用 UndertaleModTool 解包的 DDD 资源（未提交）
├─ build/                     # 导出产物（未提交）
└─ export_presets.cfg
```

## 架构

### 1. 启动场景与分辨率

`project.godot` 里主场景直接指向 `scene/UI/main_menu/main_menu.tscn`，没有额外的包装场景：

```ini
[display]

window/size/viewport_width=640
window/size/viewport_height=480
window/size/window_width_override=1280
window/size/window_height_override=960
window/stretch/mode="canvas_items"
window/stretch/aspect="expand"
```

逻辑分辨率 640×480，窗口默认开 2 倍。`canvas_items` + `expand` 的行为是：画面按窗口等比放大，
窗口不是 4:3 时**多出来的部分变成额外可视区域**，不拉伸变形、也不加黑边；战斗场景里有一个停在
`(320, 240)` 的 `BattleCamera`，保证画面始终以 640×480 的中心为准。

> 以前试过一版 `initial.tscn`：把游戏塞进 4:3 的 `SubViewport`，外面用 `edge_fill` shader 补
> 「边缘延伸 + 模糊背景 + 渐黑」。能跑，但观感不行，方案连同 `initial.tscn`、`edge_fill.gd`、
> `edge_fill.gdshader` 一起删了，只留下 `docs/edge_fill/README.md` 的记录。

### 2. 战斗循环

`scene/battle/battle.gd`（`class_name BattleManager`）是战斗主状态机：

```text
ACTION（选 FIGHT / ACT / ITEM / MERCY）
  ├─ FIGHT → 选敌 → 时机条 → 结算伤害 → 敌人回合
  ├─ ACT   → 选敌 → 选行动 → 敌人回合
  ├─ ITEM  → 选道具 → 使用 → 敌人回合
  └─ MERCY → 饶恕 → 敌人回合
ENEMY_TURN
  ├─ 台词（DialogDirector，可选）
  ├─ 弹幕管理器（按难度取脚本）
  └─ 战斗框复位 → round_index + 1 → ACTION
```

`BattleState` 管大阶段，`Choice` 管「选敌 / 选行动 / 选道具」这些子层；输入统一走
`BattleInput`（见第 5 节），`set_process_input()` 只当「现在能不能操作」的开关。

### 3. 数据：一场战斗长什么样

```text
BattleData
├─ player_status : PlayerStatus   # LOVE / HP / 攻击力 / 背包
├─ enemys        : [EnemyStatus]  # 血量 / 防御 / 描述 / 自定义 ACT
└─ rounds        : [EnemyRoundSet]  # 下标就是回合下标，顺序就是出招顺序
```

`EnemyRoundSet`（`scripts/battle/enemy_round_set.gd`）是一轮敌人的全部内容：

```text
EnemyRoundSet
├─ dialog_list      # 这一轮开始前的台词，四档难度共用
├─ battleframe_text # 战斗框里显示的那行字
├─ easy / normal / hard / extreme : GDScript
└─ manager_for(难度) # 取脚本；没做该难度就回退 normal，再回退第一个填了的
```

于是「加一轮」= 写一个弹幕脚本 + 在 `.tres` 里挂到对应难度，不用动战斗主流程。

### 4. 确定性：回放能成立的三条铁律

这是整个项目最核心、也最容易写坏的部分。回放**不存画面、不存状态**，只存「随机种子 + 每物理帧的按键掩码」，
播放时把同一个场景重跑一遍。所以任何一处「同一输入、不同结果」都会让回放跑歪。三条规则：

| 想做的事 | 应该用 | 不能用 |
| --- | --- | --- |
| 等一段时间 | `BattleClock.wait_seconds()` / `wait_ticks()`（按物理帧） | `create_timer()`、`await get_tree().create_timer(...)` |
| 取随机数（影响玩法） | `BattleRNG.randf() / randf_range() / randi_range()` | 全局 `randf()` / `randi()` |
| 平滑改变 gameplay 数值 | `ramp_property()`，或手写逐 tick 线性插值 | 用 `Tween` 驱动碰撞框、弹道位置、伤害等 |
| 推进逻辑 | `_physics_process`、物理帧 | 依赖渲染帧的 `_process`、动画播放完毕的信号 |

为什么这么严：

- `Tween` 的起点/终点会落在两个物理帧之间，同样输入的两次运行实测能差出 0.6 tick，弹幕就对不上了；
- 音频长度、动画长度都是真实时间，不能拿来当逻辑计时器（`sub_battle.gd` 里等遭遇音效就是按音频长度换算成 tick 的）；
- 特效、粒子、纯视觉的东西可以随便用全局随机和 tween —— 但**不能碰 `BattleRNG`**，否则会扰动玩法随机序列。

`project.godot` 里 `physics_jitter_fix=0.0`，也是为了让物理帧稳定。

### 5. 输入与回放

`scripts/replay/` 四个 autoload 各管一件事：

| 文件 | 作用 |
| --- | --- |
| `battle_clock.gd` | 逻辑等待按物理帧走（60 tick/秒） |
| `battle_rng.gd` | 玩法随机唯一来源，记录本局种子 |
| `battle_input.gd` | 每物理帧采样一次按键掩码；`LIVE` / `RECORD` / `PLAY` 三种模式 |
| `battle_replay.gd` | 录制、存读档、分段、快进、校验 |

`BattleInput` 只记录 8 个 action：`up / down / left / right / accept / cancel / skip / slow`，
顺序就是位掩码的位序（**改顺序会让旧回放全部失效**）。回放时真实按键被忽略，业务代码里不需要判断
「现在是回放还是游玩」—— 菜单、对话、灵魂移动读到的都是同一套 action。

回放文件（`.rpy`，存在 `user://replays`）格式：

| 字段 | 类型 | 说明 |
| --- | --- | --- |
| magic | string | `DDDRPL` |
| version | u32 | 当前 2（兼容读 1） |
| gameplay hash | u32 | 占位，留给以后「玩法改了旧档作废」 |
| scene | string | 起始场景 |
| difficulty | u32 | 四档难度 |
| seed | u64 | 本局随机种子 |
| ticks | u32 | 总帧数 |
| result | u8 | `UNKNOWN / WIN / DEAD / QUIT` |
| dropped | u8 | 录制时是否检测到丢帧 |
| date / engine | string | 录制时间、引擎版本 |
| checksum | u32 | 结束时校验（占 0 表示不校验） |
| segments | u8 + 数组 | 跨场景的分段表：`{tick, scene}` |
| frames | u32 + RLE | 每帧 2 字节掩码 + 1 字节重复次数 |

「跳过当前场景」不能瞬移（回放没有中途存档），只能把 `Engine.time_scale` 拉到 30 倍，
逐 tick 高速跑过去；`time_scale` 只改速率、不改物理 delta，所以结果和正常速度一致。

### 6. 弹幕

```text
BaseBullet（Area2D）
├─ NormalBullet           直线
├─ SineBullet             正弦
├─ TouhouBullet           东方风，17 种弹型 × 黑白
│  └─ TouhouNormalBullet  直线飞行的东方弹
├─ BreakableBullet        能被 SoulBullet 打掉
│  └─ BreakableNormalBullet
└─ Th15Laser              TH15 风“预警 → 光束”激光（直线，矩形判定）
   └─ Th15CurvedLaser     正弦 / 自定义弯道版（沿曲线生长，CollisionPolygon2D 判定）
      └─ Th15HeadLaser    光头按线速度 / 角速度移动，逐 tick 扫出圆弧轨迹
```

每轮弹幕写成一个 `BaseEnemyTurnManager` 子类，`start()` 里用管理器提供的快捷方法出弹：

| 方法 | 作用 |
| --- | --- |
| `wait(t)` | 等 t 秒（换算成物理帧） |
| `ramp_property(prop, from, to, seconds)` | 按 tick 线性插值一个属性 |
| `get_soul_pos()` / `get_frame_rect()` / `get_frame_center()` | 灵魂位置、战斗框范围 |
| `move_soul(pos)` / `set_soul_mode(Type, fx)` / `set_soul_gravity(dir)` / `lock_soul(bool)` | 控制灵魂 |
| `spawn_base_bullet(pos, dir, speed, lifetime)` | 生成一发基础弹 |
| `spawn_touhou_bullet(kind, variant, pos, dir, speed, damage, type)` | 生成一发东方弹（`TouhouBullet`） |
| `spawn_th15_laser(origin, angle, length, width, warn, fire, extend_speed, damage, linear_velocity=Vector2.ZERO, angular_velocity=0, type, glow_color, glow_width, tail_retract_speed=0, tail_delay=0, tail_fade_length=0)` | 生成 TH15 风激光（预警 → 光束 → 淡出），返回 `Th15Laser`；线速度 / 角速度都为零时是固定直线激光，任一非零时生成 `Th15HeadLaser`（固定发射点、移动光头）。线速度是世界坐标向量 px/s，角速度单位 rad/s |
| `spawn_th15_curved_laser(origin, angle, length, amplitude, wavelength, phase, width, warn, fire, extend_speed, damage, type, glow_color, glow_width, tail_retract_speed=0, tail_delay=0, tail_fade_length=0)` | 生成会拐弯的 `Th15CurvedLaser`（「纯粹的疯狂」风） |
| `spawn_th15_custom_laser(origin, angle, points, length, width, warn, fire, extend_speed, damage, type, glow_color, glow_width, smooth=true, tail_retract_speed=0, tail_delay=0, tail_fade_length=0)` | 用本地坐标点列定义中心线，生成 `Th15CurvedLaser` |
| `spawn_bullet_packed(scene)` | 生成任意子弹场景 |
| `spawn_bullet_fan(origin, dir, spread, count, speed, even, lifetime)` | 扇形，返回生成的子弹数组 |
| `spawn_bullet_fan_packed(scene, ...)` | 用任意子弹场景摆扇形，返回数组 |
| `spawn_bullet_circle(center, count, speed, offset_angle, bscale, change_rotate, lifetime)` | 环形，返回数组 |
| `spawn_bullet_circle_packed(scene, ...)` | 用任意子弹场景摆环形，返回数组 |
| `set_battleframe_polygon(poly)` / `set_battleframe_polygon_trans(poly, duration)` | 战斗框变形（碰撞框逐 tick 插值） |
| `play_sound(stream)` / `self_play_sound(stream)` | 音效 |
| `create_explode_effect(pos, scale)` / `shake_camera(strength, seconds)` | 特效 / 震屏 |
| `enter_green_soul()` / `enter_purple_soul(center, angle, offsets, min_along, max_along)` | 切换绿魂 / 紫魂（绿魂缩战斗框，紫魂自动画弦） |

子弹的 `type` 决定判定：`NORMAL` 普通、`BLUE` 移动时受伤、`ORANGE` 静止时受伤、`RED` 秒杀。
`hit_destory` 为 true 的子弹会在「真正命中」时销毁（普通弹一碰就碎；蓝弹只在你移动时、橙弹只在你静止时），
不命中就穿过去；`is_shielded` 标记防止同一发弹被护盾反复弹。
命中判定在 `Soul/HitBox` 里做，子弹只负责自己的碰撞形状和生存时间。

`Th15Laser` 是独立的激光类型（继承 `BaseBullet`，不是 `TouhouBullet.Kind` 的一种弹型）：只有 `ACTIVE` 且已经伸出的那一段是矩形判定；
白芯宽度 / 判定宽度都是 `beam_width`，外圈 `glow_color` / `glow_width` 只是外观。它没有 `direction` 属性，所以绿魂护盾不会把它弹回去，蓝 / 橙 / 红规则照常复用。

`Th15CurvedLaser` 继承 `Th15Laser`，状态机、预警、无敌帧和 `type` 规则全部沿用，只把中心线换成
`P(s) = (s, A × (sin(2πs / W + phase) − sin(phase)))`（`A` = 幅度、`W` = 波长、`s` = 沿基础方向的推进量）。
外观是一整条按中心线生成、由同一个 shader 着色的三角带；判定是一个跟随不透明段 `[tail+fade, current_length]` 变长的 `CollisionPolygon2D`，所以弯道远端不会提前伤人，尾巴收过的地方和透明渐变段也不再伤人。
给 `custom_path` 赋一个 `Curve2D`（或用 `set_custom_points()` 传入点列），就能把正弦换成任意曲线；预设的幅度 / 波长 / 相位此时不参与计算。
给 `tail_retract_speed` 一个正值并设置 `tail_delay`，尾端就会在进入 ACTIVE 后从发射点一侧向光头收，光束随时间变短（见下面「让拖尾随时间变短」）。

灵魂在 `scene/battle/soul/soul.gd`，五种形态都已经能玩：

| 灵魂 | 操作 | 入口 |
| --- | --- | --- |
| 红 | 自由移动，按住 X / Shift 慢速 | 默认 |
| 蓝 | 重力 + 跳跃（按住上方向键） | `set_soul_mode(Soul.Type.BLUE)` + `set_soul_gravity(...)` |
| 绿 | 灵魂固定在中间，←→ 旋转护盾；护盾把飞来的子弹原路弹回去 | `enter_green_soul()`（战斗框缩成方形） |
| 紫 | ←→ 沿弦走，↑↓ 换线；不能斜着走 | `enter_purple_soul(center, angle_deg, offsets, min_along, max_along)` |
| 黄 | 正常移动，按 Z 发射 `SoulBullet`；打掉 `BreakableBullet` | `set_soul_mode(Soul.Type.YELLOW)`，方向由 `Soul.yellow_dir` 决定 |

`Soul.change_type()` 会播放换魂音效 / 粒子并按类型换贴图（素材在 `assets/sprites/UI/battle_screen/SOUL/heart/`）。

### 7. 对话

```text
BaseDialog（content / can_skip）
├─ ExpressionDialog  + expression（表情名）+ enemy_index（第几个敌人说）
└─ DialogBatch       + dialogs（一批同时说的对白）

DialogDirector
├─ panels : [DialogPanel]   # 下标 = 敌人下标
├─ play(dialogs)            # 连续单句自动合批；DialogBatch 按敌人分组同播
└─ finished                 # 所有批次播完
```

`DialogPanel` 里挂 `TypewriterLabel`，打字机按物理帧推进，所以「这一下 Z 是推进还是被跳过」在回放里也不会分叉。
每句开始时会发 `dialog_started`（带着当前这句 `ExpressionDialog`），`EnemyIllustration` 收到后自动切表情；
拆图角色每个部件各挂一份脚本、各配一张表情表，父节点负责转发。

### 8. 触摸

唯一在用的触摸层是全局自动加载 `TouchInput`（`scene/global/touch_input.tscn` + `touch_input.gd`）：
收到触摸事件时，左下角摇杆（`Control/VirtualJoystick`）和右下角四个 `TouchScreenButton`
（`accept / cancel / skip / slow`，共用 `assets/sprites/UI/TouchButtons.png` 图集）会**一起**显示；
收到键盘 / 手柄输入时收起，并松开触摸按下的 action，避免幽灵输入。
`sub_battle.tscn` 以前自带的 `TouchControls` 叠层已经移除，这个节点现在只叫 `FadeLayer`、只留黑幕 `ColorRect`。
摇杆输出的是模拟量 strength，`BattleInput` 采样时按 `tan(22.5°)` 吸附到最近的 4 / 8 方向，
避免推正上方时左右轴的一点分量被当成斜向。`scripts/UI/touch_controls.gd` 是旧实现，场景已经不再挂载，
它引用的旧按键贴图也已经删除。因为最终读到的还是 `Input` 的 action，摇杆、键盘、回放三者天然共存，
回放不需要为触摸做任何特判。

## 怎么加东西

### 加一轮弹幕

1. 在 `scripts/battle/levels/<章节>/` 下新建 `roundN.gd`，继承该章节的 manager（没有就直接继承 `BaseEnemyTurnManager`）；
2. 写 `start()`，用 `wait()` / `spawn_*` / `set_battleframe_polygon_trans()` 编排，最后 `end()`；
3. 打开对应的 `BattleData.tres`，在 `rounds` 里加一条 `EnemyRoundSet`，把脚本挂到 `normal`（或其他难度）。

```gdscript
extends Level1EnemyTurnManager

## 一轮 = 一个 start()。逻辑等待都用物理帧，别换成 create_timer。
func start() -> void:
	await set_battleframe_polygon_trans(
		[Vector2(40, 300), Vector2(600, 300), Vector2(600, 440), Vector2(40, 440)], 0.6)

	for i in 8:
		var origin := Vector2(320, 120)
		spawn_bullet_fan(origin, direction_to_soul(origin), deg_to_rad(50), 5, 300)
		await wait(0.35)

	await wait(0.5)
	end()
```

> 只有 `NORMAL` 一档时，EASY / HARD / EXTREME 会自动回退到它；想让某档更难，就给 `hard` 挂另一份脚本。

### 加一个敌人 / 章节

1. 复制 `scene/battle/levels/level2/level2.tscn`（空壳）或 `scene/battle/battle.tscn` 当骨架，根节点脚本 `extends BattleManager`；
2. 准备 `BattleData`：`PlayerStatus`、`EnemyStatus`、若干 `EnemyRoundSet`。第 0 / 1 章都是存成 `.tres` 的
   （`resource/battle_data/level0.tres`、`level1.tres`）；也可以在代码里 `BattleData.new()` 拼；
3. 关卡 `_ready()` 里按顺序调：

```gdscript
func _ready() -> void:
	BattleReplay.begin_battle("res://scene/battle/levels/xxx/xxx.tscn")  # 录制
	BattleInput.attach()                                                # 从这一 tick 开始喂输入
	await BattleClock.wait_seconds(1.0)                                 # 开场演出，按 tick 等
	super._ready()                                                      # 启动战斗状态机
```

4. 最后接到主菜单（`scene/UI/main_menu/main_menu.gd`）的场景切换里。

### 加对话 / 表情

在编辑器里新建 `BaseDialog` / `ExpressionDialog` 资源，或直接写：

```gdscript
var line := ExpressionDialog.new()
line.content = "你好啊，人类。[p:0.4]\n你可能很好奇发生了什么。"
line.expression = ExpressionSet.SURPRISED
line.enemy_index = 0
```

表情名是自由字符串，常用值见 `ExpressionSet` 里的常量（`NORMAL / HAPPY / SURPRISED / ANGRY / WORRIED / SAD / CRY / HURT / DEFEATED / SPARE / EYES_CLOSED / DETERMINED`），
只要表情表里有对应图片就能用；留空表示这一句不动立绘。

### 加一种弹型

在 `TouhouBullet.Kind` 里加枚举，再到 `BULLETS` 表（`kind -> 贴图行 / 格子 / 判定半径`）里补一行。
贴图只用 `bullet1/2/3.png` 的黑白两列；大玉那类没有黑白版的，用 `additive_gray.gdshader` 去色 + 加法混合。
判定圈默认在贴图格子正中；贴图本身偏的（火弹的亮心在 32×32 格子上方）就在表里写
`"hitbox_offset": Vector2(0, -4)` 把判定挪过去（实例上的 `hitbox_offset` 导出属性是在这个基础上的额外偏移）。
`gray_amount` / `color_amount` 只作用在贴图上，**modulate 的颜色是最后才乘回去的**，所以
`b.modulate = Color(0, 1, 1)` 就是青色大玉 / 青色火弹，不会被去色或白色剪影吃掉。
要临时换掉某颗子弹的材质就 `b.change_material(材质)`（传 `null` 恢复按弹型自动选；改 kind / variant 不会把它顶掉），
例如 `b.change_material(TouhouBullet._get_big_ball_material())` 让普通小弹也走大玉那种加法发光。
跑 `tools/TouhouBulletShowcase.tscn` 可以直接把新弹型摆进展示图，顺便看判定圈位置对不对。

### 加 TH15 风激光

`Th15Laser`（`scene/battle/bullets/th15_laser/`）复刻的是 TH15 五面那种“先出预警线，再整条光束扫过来”的激光。
它的状态机是：`WARNING`（滚动虚线 + 充能点，无判定）→ `ACTIVE`（白芯彩边光束，有矩形判定）→ `FADING`（立刻关判定，视觉淡出）→ `DONE`（自动从 `manager.bullets` 删除）。

最快的用法是管理器快捷方法：

```gdscript
func start() -> void:
	# 在 y=220 摆一排左右夹击的水平激光，中间留 120px 缺口。
	# 参数：位置, 方向(弧度), 长度, 判定宽, 预警秒, 光束秒,
	#       extend_speed, 伤害, type, 辉光色, 单侧辉光宽
	var y := 220.0
	var gap_center := 320.0
	var gap_half := 60.0
	spawn_th15_laser(Vector2(32, y), 0.0, gap_center - gap_half - 32.0, 18.0, 1.2, 3.0)
	spawn_th15_laser(Vector2(608, y), PI, 608.0 - gap_center - gap_half, 18.0, 1.2, 3.0)
	await wait(1.2 + 3.0 + 0.4)  # 给淡出和收尾留一点时间
	end()
```

- `angle` 就是光束方向：`0` 向右、`PI` 向左、`PI/2` 向下、`-PI/2` 向上；`origin` 是发射点，所以通常放在战斗框外。
- `beam_width` 同时是**判定宽**和白芯宽；外圈辉光用 `glow_color` / `glow_width` 控制，只影响画面，不算判定。
- `extend_speed = 0`：进入 `ACTIVE` 瞬间整条就位。设成 `180` 这类正值，光束头按像素/秒从 `origin` 推进，碰撞矩形每个 tick 跟着变长（`fire_time` 要够它走完 `beam_length`）。
- `linear_velocity`（世界坐标向量，像素/秒，默认 `Vector2.ZERO`）与 `angular_velocity`（弧度/秒，默认 `0`，正数在屏幕坐标里顺时针）控制的是**光头（光束前端）的移动**，不是整条激光节点：发射点 `origin` 和节点 `rotation` 全程固定。两者都为零时仍是普通直线激光；任一非零时 `spawn_th15_laser` 生成 `Th15HeadLaser`（仍是 `Th15Laser` 子类），光头沿 `linear_velocity` 的方向以它的长度前进、并以 `angular_velocity` 转向，扫出圆弧 / 螺旋轨迹。`current_length` 是已扫过的弧长（`|linear_velocity| × 激活时间`，封顶 `beam_length`），只有扫描过的弧段有 `CollisionPolygon2D` 判定，还没走到的弯道、旧直线路径都安全；预警期显示按当前线速度 / 角速度预测的整条轨迹。
- 不传颜色时默认粉红辉光 + 暖白芯；也可以传 `BaseBullet.Type.BLUE / ORANGE / RED`，判定规则直接复用 `HitBox`（持续重叠时按 Soul 自己的 1 秒无敌帧结算，不会每帧扣血）。
- 它刻意没有 `direction` 属性，绿魂护盾只处理带 `direction` 的子弹，所以不会把光束“弹回去”。
- 所有时间由 `Th15Laser` 自己在 `_physics_process` 里按 tick 倒计时，没有 `await`、Tween 或 RNG；颜色流动用 shader 的 `TIME`，只影响外观，回放不受影响。

想看完整编排：`scripts/battle/levels/test/th15_laser_demo.gd`（五排交替缺口 + 三波纵向推进激光雨）。
直接 F6 运行 `tools/Th15LaserDemo.tscn` 就能玩到（运行时临时把 `test.tres` 的第 0 轮换成这个演示，不改正式章节资源）。
自测运行 `tools/Th15LaserTest.tscn`，它验证的不只是节点能创建，还检查预警安全、ACTIVE 命中、无敌帧、辉光不算判定、光束头推进和两次运行逐 tick 一致。

让光头按线速度 / 角速度移动的写法（注意 `linear_velocity`、`angular_velocity` 在 `damage` 之后、`type` 之前）：

```gdscript
# 发射点固定在 (320,150)，光头以 100px/s 向下前进、同时以 1rad/s 顺时针转向，扫出圆弧轨迹。
spawn_th15_laser(
	Vector2(320, 150), PI / 2.0, 240.0, 12.0, 0.6, 2.0, 0.0,
	2.0, Vector2(0.0, 100.0), 1.0,
	BaseBullet.Type.NORMAL, Color(1.0, 0.16, 0.38, 1.0), 14.0
)

# 也可以直接实例化 TH15_HEAD_LASER 后设置属性：
var laser := preload("res://scene/battle/bullets/th15_laser/th15_head_laser.tscn").instantiate() as Th15HeadLaser
laser.position = Vector2(320, 150)          # 固定发射点
laser.rotation = PI / 2.0                   # 仅决定节点本地坐标到世界的朝向
laser.beam_length = 240.0
laser.linear_velocity = Vector2(0.0, 100.0) # 世界坐标，长度 = 前进速度
laser.angular_velocity = 1.0                # rad/s
```

转弯半径 = `linear_velocity.length() / abs(angular_velocity)`（角速度为 0 时直行）；速度太大 / 半径太小会让判定带自交，优先加大线速度或减小角速度。光头激光的 `extend_speed` 只在 `linear_velocity` 为零时作为兜底速度（仍为零则按 1px/s 兜底）。`angular_velocity` 可以在任意时刻直接赋值（WARNING / ACTIVE / FADING，甚至每 tick 改）：预警预览会立即按新值重算；激活后已扫过的轨迹不会变，后续从当前光头位置和朝向按新角速度继续画。脚本里想每 0.1 秒改一次要写 `await wait(0.1)`，否则循环会在一帧内瞬间跑完。`linear_velocity` 的长度参与 `current_length = |v| × 总激活时间`，建议生成前设好。

性能上，`Th15HeadLaser` 的网格只按光头已经扫过的轨迹生成，不再提前铺整条 `beam_length`。判定优化则做在 `Th15CurvedLaser` 基类里，**正弦曲线、自定义点列 / `Curve2D`、头部运动学激光全部共用**：有效弧段按 24px 拆成多个小 `CollisionPolygon2D` 追加，每 tick 只重算末端最多 48px 的 tip 段（原来的 `CollisionPolygon2D` 节点保留作 tip，并与最后两个 chunk 重叠一点）。尾巴收过或透明渐变覆盖的旧段会回收 / 裁剪，已提交的旧段不再每帧重建；静态整条光束也不会每帧重绘端帽。这样同时生成多条长激光、伸长 / 收尾或逐 tick 改角速度时，都不会反复重建整条大网格和大凹多边形。

### 曲线激光（纯狐「纯粹的疯狂」风）

`Th15CurvedLaser`（`scene/battle/bullets/th15_laser/th15_curved_laser.gd`）就是给「纯粹的疯狂」那种拐弯激光用的：

```text
中心线（本地坐标）： P(s) = (s, curve_amplitude × (sin(2πs / curve_wavelength + curve_phase) − sin(curve_phase)))
```

- `curve_amplitude`：往两侧摆多少像素（0 = 退化成直线，正负号翻转摆动方向）。
- `curve_wavelength`：一个完整 S 弯的波长（像素）。数值越小弯得越急。
- `curve_phase`：弧度。每条光线给不同的 `curve_phase`，就能像原符卡那样让每道光的起步弯向不一样；同一圈统一相位则是工整的放射花纹。
- `s` 从 0 到 `beam_length`，`current_length` 就是光束头当前到达的 `s`；屏幕上的 `origin` 永远对应 `s=0`（相位不会把发射点挪走）。
- 视觉：整条曲线一次性生成三角带网格，复用 `th15_laser.gdshader` 的 `ribbon_mode`；两端圆头由 `_draw()` 的光球补齐。
- 判定：沿 `[hit_start, current_length]` 的曲线带 × `beam_width` 生成，按 24px 拆成小段追加（`CollisionPolygon2D` chunk + 末端 tip），曲线推进 / 尾巴收缩时只增删首尾小段；光束头前面的弯道、外圈辉光、预警线都不算判定。
- 头部按运动学扫出圆弧的 `Th15HeadLaser` 继承自 `Th15CurvedLaser`，复用这里的曲线网格 / 多边形判定，只是中心线改为由 `linear_velocity` / `angular_velocity` 逐 tick 生成。
- 计时与回放：和直线型一样只靠 `_physics_process` 的整数物理帧推进，不靠 Tween / `_process` / RNG（要随机相位就自己用 `BattleRNG` 并固定种子）。

```gdscript
func _spawn_wavy_ring() -> void:
	var center := Vector2(320, 198)
	var rays := 14
	var base_angle := -PI * 0.5 + PI / float(rays)   # 正下方两道光之间留缺口
	for i in rays:
		spawn_th15_curved_laser(
			center, base_angle + TAU * float(i) / float(rays), 390.0,
			20.0, 126.0, 0.0,       # 幅度 20px、波长 126px、相位 0
			9.0, 1.3, 2.75, 180.0   # 白芯/判定宽 9、预警 1.3s、光束 2.75s、光头 180px/s
		)
	await wait(1.3 + 2.75 + 0.25 + 0.4)
	end()
```

调参提醒：幅度大、波长短时，曲线波峰处的曲率半径会小于辉光带半宽，粗辉光会在内侧折叠出尖角。演示里用的是幅度 20 / 波长 126 和幅度 22 / 波长 132（总视觉宽 33px）；如果要更疯狂，优先减小 `glow_width` / `beam_width` 或加长波长。

#### 自定义任意曲线

不想被正弦限制，可以直接给中心线，有三种写法：

- 在编辑器 / 资源里把 `Curve2D` 赋给 `Th15CurvedLaser.custom_path`
- 代码里调 `laser.set_custom_points(points, smooth=true)`，从点列自动生成曲线
- 用管理器快捷方法 `spawn_th15_custom_laser(origin, angle, points, beam_length, ...)`

```gdscript
# 一条平滑的拱形：控制点的第一个点自动平移到发射点；整条路径均匀缩放到 420px 弧长。
spawn_th15_custom_laser(
	Vector2(90, 360), 0.0,
	PackedVector2Array([
		Vector2(0, 0), Vector2(120, -90), Vector2(240, -110),
		Vector2(360, -40), Vector2(440, 0),
	]),
	420.0, 10.0, 1.0, 2.4, 180.0, 2.0,
	BaseBullet.Type.NORMAL, Color(0.16, 0.56, 1.0, 1.0), 14.0, true
)
```

- `points` 是本地坐标控制点，第一个点自动成为发射点；整条路径会均匀缩放到 `beam_length` 的弧长。用自定义曲线时，`s` / `current_length` / `extend_speed` 都是沿路径的**弧长**（像素，而不是基础方向 x）。
- `smooth=true` 用 Catmull-Rom 式三次贝塞尔手柄平滑连接；`smooth=false` 是逐段直线的硬折线：硬拐角现在会自动补圆角（见下面「拐弯处有锐利边缘怎么办」），不会再撕出尖刺/断口，但拐角补圆处会有一个圆形光帽。要完全连续的弯带，用 `smooth=true` 或拉顺 `Curve2D` 的手柄。
- 设置 `custom_path` 后，`curve_amplitude` / `curve_wavelength` / `curve_phase` 不再参与计算；`custom_path = null` 会退回正弦模式。
- 预警虚线、光束头切割、网格、判定多边形都跟着同一条自定义路径走。路径别自交，也不要有过急的“发夹弯”，否则判定带左右两边会相互重叠。

![自定义曲线展示](screenshots/custom_curve.png)

上面这张来自 `tools/CustomCurveShowcase.tscn`：平滑拱形、硬折线、回旋三种自定义路径走的都是同一套 `Th15CurvedLaser`。

#### 拐弯处有锐利的边缘 / 尖刺怎么办

先分两种情况：

- **硬折线的尖角 / 断口**：`smooth=true` 会直接用贝塞尔手柄把折点抹成圆滑弯道。`smooth=false` 或 `Curve2D` 的硬拐角则走圆角 join：两段直带在拐角中心各自收尾，中间用一枚半径等于半视觉宽的圆形光球补齐（和圆头端帽同一种画法），不会再出现 miter 那种细长尖刺。判定轮廓用 `Geometry2D.offset_polyline(..., JOIN_ROUND, END_BUTT)` 生成并清洗近重合点，硬拐角也能正常做 `CollisionPolygon2D`，不会再报 `Convex decomposing failed`。
- **平滑曲线在波峰处折叠 / 出现小尖角**：这一带的曲率半径小于视觉半宽 `beam_width / 2 + glow_width`。正弦波峰的最小曲率半径约为 `W² / (4π²A)`（W = `curve_wavelength`，A = `curve_amplitude`）。把波长加长、幅度或 `glow_width` 减小即可；演示用的 20/126、22/132（总视觉宽 33px）是安全值。自定义 `Curve2D` 同理：把控制点手柄拉顺，别做过急的发夹弯；路径自交不在这套圆角处理范围内。

#### 让拖尾随时间变短

直线和曲线激光共用 `tail_retract_speed`（像素/秒）与 `tail_delay`（秒，从进入 ACTIVE 开始算）。延迟结束后，尾端从发射点一侧沿光束向光头追；可见段变成 `[tail_length, current_length]`，所以越收越短。

```gdscript
# 先整条亮 0.35 秒，之后尾端以 180px/s 从发射点一侧收向光头
spawn_th15_curved_laser(
	Vector2(55, 245), 0.0, 500.0,
	32.0, 150.0, 0.0,          # 幅度 / 波长 / 相位
	11.0, 0.3, 4.0, 0.0,       # 判定宽 / 预警 / 最长光束 / extend_speed=0（瞬间铺满）
	2.0, BaseBullet.Type.NORMAL, Color(1.0, 0.12, 0.46, 1.0), 15.0,
	180.0, 0.35, 130.0         # 尾端 180px/s、0.35s 后开始收；最后 130px 透明渐变
)
```

也可以直接改实例属性：`laser.tail_retract_speed = 180.0`、`laser.tail_delay = 0.35`、`laser.tail_fade_length = 130.0`。

- 进入 ACTIVE 后经过 `t` 秒：`head = min(beam_length, extend_speed × t)`（`extend_speed=0` 时一进入 ACTIVE 就是 `beam_length`）；`tail = min(head, max(0, t − tail_delay) × tail_retract_speed)`。可见 / 判定长度 = `head − tail`，`tail_length` 可直接读。
- Shader 切割、两端圆头光球、曲线拐角光球同步按可见段 `[tail_length, current_length]` 裁；尾巴已经扫过的地方是安全的。
- `tail_fade_length`（像素）：尾端不再画实心圆球，而是在 `tail_length` 处 alpha=0，沿光束向光头方向用 smoothstep 渐变为完全不透明；渐变段同时把颜色拉向 `glow_color`，渐变到透明时是彩色余辉而不是发灰。`0` = 关闭（实心圆头）；超过当前有效段会自动夹到 `head−tail`，保证光头始终不透明。曲线路径上落在渐变区的拐角光球也会乘同一个 fade。
- **透明渐变区不参与碰撞**：实际判定起点是 `hit_start = tail + min(tail_fade_length, head−tail)`（`get_collision_start()` 可直接读）。直线矩形和曲线 `CollisionPolygon2D` 都只覆盖 `[hit_start, head]`；`get_hit_segment_global()` 也是从 `hit_start` 返回，而不是 `tail_length`。如果整条可见段都还在渐变里（`hit_start >= head`），`is_dangerous()` 为 `false`、碰撞形状禁用，等不透明段长出来才重新启用。`tail_fade_length=0` 时 `hit_start == tail_length`，行为与之前一致。
- 尾端追上光头的那个 tick 会立刻结束（不等 `fire_time`）；如果 `fire_time` 先到，剩下的那截照常按 `fade_time` 淡出。
- 想让“可见段越来越短”，让 `tail_retract_speed > extend_speed`（并给一点 `tail_delay`），或者 `extend_speed=0` 先整条亮起再只收尾。若 `tail_delay=0` 且尾巴比光头快，它第一 tick 就会追上，光束直接消失；这是公式预期，不是 bug。

![拖尾随时间变短 1](screenshots/laser_tail_1.png)
![拖尾随时间变短 2](screenshots/laser_tail_2.png)
![拖尾随时间变短 3](screenshots/laser_tail_3.png)

上图是 `tools/LaserTailShowcase.tscn` 在 t=1.35 / 2.10 / 2.80 秒的三帧：上面是收尾的曲线激光，下面是同速度收尾的直线激光（可见段是 `[tail, head]`；尾端 130px 透明渐变只用于观感，不参与碰撞）。

想看完整编排：`scripts/battle/levels/test/pure_madness_demo.gd`（两圈相位相反、波长不同的曲线激光 + 一圈直线激光收尾，改编自原符卡，不是逐帧数值复刻）。
直接 F6 运行 `tools/PureMadnessDemo.tscn` 就能玩到；`tools/Th15CurvedLaserTest.tscn` 验曲线公式、命中是否跟着弯道走（同 x 的旧直线路径反而安全）、外圈辉光 / 未扫到的弯道安全、光束头推进和确定性。

## 自测工具

`tools/` 下的 `.tscn` 都能直接跑（编辑器 F6，或命令行 `--headless`）。它们不是单元测试框架，
就是几个会 `print` 结果的临时验收场景，跑完看输出里的「失败 N 项」。

| 场景 | 验什么 |
| --- | --- |
| `DeterminismTest.tscn` | 同种子 + 同输入跑两遍，逐物理帧比对整场战斗和每条弹幕脚本 |
| `ReplayTest.tscn` | 录制 → 存档 → 读档 → 播放，逐 tick 比对状态 |
| `ReplaySegmentTest.tscn` | 回放分段表、跳过当前场景 |
| `RngTest.tscn` | `BattleRNG` 的种子 / 序列性质 |
| `TickTest.tscn` | 子弹、计时器是否真的按物理帧走 |
| `InputTest.tscn` | `BattleClock` / `BattleInput` 的模式、重复输入、方向向量 |
| `BgmStateTest.tscn` | `BGM` 的 play/stop 状态复位、淡出与换歌的竞态、`set_slow` 途中换歌、`enqueue()` 队列续播 |
| `SceneCheck.tscn` | 五个战斗场景能否加载、全局 `TouchInput` 是否就位、场景里有没有旧的 `TouchControls` 叠层、旧节点路径是否还有效 |
| `TouchInputSim.tscn` | 无头合成触摸事件，验全局 `TouchInput`：摇杆四方向 / 四个功能键 / 双指 / 键鼠收起 / 无幽灵输入 |
| `TouchControlsSim.tscn` | 旧 `TouchControls` 类的自测（旧按键贴图已删，当前跑不起来，仅留作参考） |
| `PortraitTest.tscn` | 立绘拆图、`AnimatedTexture` 每实例独立 |
| `TouhouBulletShowcase.tscn` | 所有弹型 × 黑白的展示图 + 判定圈 |
| `Th15LaserTest.tscn` | TH15 激光：生命周期、命中 / 无敌帧、辉光不算判定、`extend_speed` 同步矩形、拖尾收缩 / 透明渐变不算碰撞 / 提前结束、确定性 |
| `Th15CurvedLaserTest.tscn` | 曲线激光：中心线公式、弯道判定、未扫到的远端安全、`CollisionPolygon2D` 随光头生长、分段判定 / 自定义路径旧 chunk 命中、自定义点列 / `Curve2D`、`tail_fade` 透明区无碰撞、整条渐变时禁用碰撞、确定性 |
| `Th15HeadLaserTest.tscn` | 头部运动学激光：发射点固定不动、预警预测圆弧、线速度 / 角速度驱动光头前进与转向、已扫过弧段判定 / 未扫到弯道和旧直线安全、预警 / 激活中任意时刻改角速度（旧轨迹不变、新轨迹按新值续画）、分段判定旧段命中 / 尾巴裁掉旧段安全、确定性 |
| `CustomCurveShowcase.tscn` | 开发展示：平滑拱形、圆角节点硬折线、回旋三种自定义曲线（输出 `screenshots/custom_curve.png` 后退出） |
| `LaserTailShowcase.tscn` | 开发展示：三帧对比拖尾随时间变短（输出 `screenshots/laser_tail_1..3.png` 后退出） |
| `Th15LaserDemo.tscn` | 可玩的 TH15 风激光演示回合（不是自测；F6 直接运行） |
| `PureMadnessDemo.tscn` | 可玩的「纯粹的疯狂」风曲线激光演示回合（不是自测；F6 直接运行） |
| `ReplayListProbe.tscn` | 量 `list_replays()` 和读档耗时（坏档保护） |

```powershell
& "E:\game_program\Godot\Godot_v4.8-stable_win64_console.exe" --headless --path . res://tools/SceneCheck.tscn
```

> 项目开着 `rendering/viewport/hdr_2d`，`get_viewport().get_texture().get_image()` 拿到的是**线性** HDR 图，
> 直接 `save_png()` 会比屏幕上暗、偏色。截图前先 `await RenderingServer.frame_post_draw`，然后
> `image.convert(Image.FORMAT_RGBA8)`、`image.linear_to_srgb()` 再存（`tools/touhou_bullet_showcase.gd` 就是这么做的）。

## 已知问题 / TODO

- **第 2 章没做**：`level2.tscn` 只有战斗骨架和 BGM，没有 `BattleData`。
- **第 0 章教程还在重做**：7 个回合已经能跑，主菜单的 **E** 按钮也能进；但还没有结局，最后一轮结束后会停在最后一轮反复。
  后半段 `scene/battle/levels/level0/level0_s2.tscn` 已经有场景、1 个回合、Warp 3D 背景和前奏 BGM，但还没接进主流程。
- **第 0 章的调试 UI 还开着**：右上角「回合 / 应用」那个 `ScreenLayer/debug`，发布前要隐藏。
- **主菜单的 `Practice` 其实是切难度**：按一次 `Global.difficulty` 循环 +1，只在控制台打印，界面上看不到当前难度。
  `Settings` 是空实现。
- **回放还没有选档界面**：`Replay` 直接播列表里最近的一份；目录为空时只在控制台提示「还没有回放」并返回。
- **MERCY 没有真正的饶恕判定**：按确认只是 `_clear_frame_and_turn()` 进入敌人回合，
  没有「敌人被饶恕」的检查；目前的关卡也没有用它结束战斗。
- **回放校验覆盖得不多**：`checksum` 只算「回合数 / 玩家 HP / 灵魂坐标 / 已播 tick」，
  弹幕状态不在里面；录制中途按 F5 存的档 `checksum=0`，直接跳过校验；`gameplay hash` 还是占位。
- 翻译只做了 zh / en 两份，而且只覆盖了一部分文本；切换语言目前要在 `Global._ready()` 里手动改。
- `docs/`、`UndertaleAssets/`、`UnpackedDDD/`、`scene/UI/fight_selection/`，以及旧教程 `level0_vibe/` 仍被工作区 `.gitignore` 忽略；
  新第 0 章在 `level0/` 下，不受影响。README 的截图另存在 `screenshots/`，不依赖它们。
- 旧回放不保证跨版本可看：改了 `BattleInput.ACTIONS` 位序、伤害公式或弹幕逻辑，旧档就会跑歪。

## 素材与版权

本项目是**非商业同人作品**，仅用于学习和交流：

- *Undertale* © Toby Fox；*Undertale DDD*（原作同人）及其素材版权归原作者所有；
- 音乐为原曲 / 各 Remix 作者的版本（如 SharaX 等），版权归各自作者；
- 东方 Project 弹幕素材、字体（Papyrus / Sans / Determination 等）版权归各自作者；
- `UndertaleAssets/`、`UnpackedDDD/` 是本地解包出来的参考素材，**没有随仓库分发**，请勿二次传播；
- 仓库目前没有附带开源许可证；如果要复用代码，先联系作者。

## 作者

dongo08 · [github.com/dongo08/undertale-ddd](https://github.com/dongo08/undertale-ddd)

> 做的时候踩的坑基本都写在代码注释和 `docs/` 里了，尤其是 `scene/UI/fight_selection/README.md`；
> 旧的黑边填充方案记在 `docs/edge_fill/README.md`。改之前先看一眼，能省不少时间。
