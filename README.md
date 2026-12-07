# game-pre-research

新游戏预研：Steam 市场调研、类型选型、原型验证。

- 引擎：Godot 4.3、2D，先做能玩的小 demo 再往 Steam 走
- 目标：Steam 上架（上架费 $100/款，不可退，产品总收入到 $1,000 后的付款里抵回；分成默认 30%；上架要申报 AI 使用，分预生成和实时生成）
- 团队：GPT（总设计、拆任务、核心逻辑、审代码）+ Antigravity（唯一动手写代码、跑游戏、唯一能合 main）+ Muse（管仓库任务单、美术提示词、预告视频和 Steam 资料）
- 不继续《遗钟之下》，做一款新游戏

## 当前状态（2026-12-07）

- 未定方向，等 GPT 调研结果再定
- 候选（仅供 GPT 参考，不是定稿）：《夜市摊主》模拟经营+肉鸽首选、《修修补补》治愈经营+肉鸽、《便利店夜班》夜班经营+肉鸽
- 未建游戏代码，未发 Antigravity 指令

## 流程（按 GitHub skill 学到的）

来源：gamedev-skills/awesome-gamedev-agent-skills（79 skills，Godot 16 个，基线 Godot 4.7.2；本项目锁定 Godot 4.3，避开 4.4+ API）

1. GPT 调研选型（见 `research/gpt-research-brief.md`）
2. `prototype-fast`：先写 `prototypes/<想法>/BRIEF.md`，只问一个问题、只测一个核心动作、灰盒、60 分钟，玩完写 keep / kill / retune
3. keep 了再写一页 GDD（`docs/`，数字和代码对得上）
4. 做 v1 垂直切片
5. `steam-publish`：商店页 + 构建两条线并行，都通过才能发

## 目录

- `research/`：市场调研、GPT 调研任务和结果
- `docs/`：GDD、工作流
- `prototypes/`：灰盒原型（每个原型独立文件夹，主游戏不引用它）
