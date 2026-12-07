# 工作流

- Router：只按需加载最小 skill 组合，顺序是引擎基础 → 学科概念 → 类型模板 → 工作流；不要一次全读 79 个。
- Godot 4.3 锁定：写代码前先看 `project.godot` 的 `config/features`，不用 4.4+ 才有的 API（类型化字典 4.4+、`@abstract` 4.5+ 等）。
- 原型：`prototype-fast`，BRIEF.md 里写 QUESTION / CORE VERB / KEEP IF / KILL IF / TIMEBOX，灰盒，调试 HUD，找没玩过的人试玩。
- 肉鸽：roguelite，跑局状态和永久解锁分两个存档；一个 run 一个种子，按系统派生子种子。
- 美术：`create-game-assets`，先锁技术框、定 1 张主视觉样板再批量做，每张记来源和授权，Steam AI 申报用。
- 上架：`steam-publish`，商店页和构建并行，Coming Soon 公开后才计时，构建审核只做一次。
