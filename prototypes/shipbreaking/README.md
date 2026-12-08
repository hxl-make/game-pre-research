# 《退潮拆船场》灰盒原型（Godot 4 + GDScript）

> 对应规格：`prototypes/shipbreaking/BRIEF.md`、Issue #2、Issue #3 验收算例。

## 范围说明（严格灰盒）

- **1 艘灰盒船**：侧视船坞整数格（`x=0..6`, `y=0..7`），船体顶梁在 `y=0`，坞底在 `y=7` 下方，失去全部支撑的整块只向下逐格结算。
- **2 张冲突订单**：
  - `整板订单`：完整铜板基础 30 + 完整交货奖 70（折弯铜料 8）。
  - `整套瓷器订单`：整套瓷器基础 36 + 完整交货奖 84（碎瓷 0）。
  - 同一刀不能两全；切换订单只改变验货金额，不改变掉落轨迹。
- **1 张可移动吊网**：默认横跨 `x=2..4, y=5`（开剪前可左右横移，开剪后锁定）；每潮只有 1 次起吊网次，完整托住第一件落网货物后自动起吊离道，余货直落坞底。

## 环境与运行方式（Windows）

- 引擎版本：Godot 4.7.2-stable（Standard / GDScript，GL Compatibility）
- 本地引擎路径（若需）：`F:\claude_env\godot\Godot_v4.7.2-stable_win64.exe`

### 1. 直接启动游玩

```powershell
# 图形界面运行
& "F:\claude_env\godot\Godot_v4.7.2-stable_win64.exe" --path "prototypes/shipbreaking"
```

或在 Godot 4 编辑器中导入 `prototypes/shipbreaking/project.godot` 后按 `F5` 运行。

### 2. 操作方式

- **切换订单**：顶部栏点击 `接单：整板订单 (+70)` 或 `接单：整套瓷器 (+84)`。
- **挪吊网（第一刀前）**：右侧按钮 `← 左移 1 格` / `归位 (x=2..4)` / `右移 1 格 →`，或键盘 `←`/`→`、`A`/`D`。
- **剪断接点**：直接点击船坞画布中的 `[A]`、`[B]`、`[C]`，或点击右侧按钮 / 键盘 `1`/`2`/`3`。每刀逐格结算静止后再执行下一刀。
- **重开**：点击顶部 `重开本潮 (R)`（或按 `R`），或点击 `换单重开`。

### 3. 运行自动化规则验收（无头模式）

```powershell
& "F:\claude_env\godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "prototypes/shipbreaking" --script "res://tests/verify_rules.gd"
```

验收覆盖：
- `A → B → C`（及 `ACB / BAC / CAB`）落点与金额：`100`（整板单）/ `30`（瓷器单）。
- `B → C → A`（及 `CBA`）落点与金额：`128`（瓷器单）/ `44`（整板单），含第 1 刀 `B` 无货下落、网仍空校验。
- 开剪前横移吊网、部分覆盖未接住、开剪后锁定网位校验。

### 4. 自动截取验收截图

```powershell
& "F:\claude_env\godot\Godot_v4.7.2-stable_win64_console.exe" --path "prototypes/shipbreaking" -- --auto-capture "prototypes/shipbreaking/verification_output"
```
