# OpenCode Cheap Worker 协作规则

启用 `opencode-worker` 插件期间，本规则与全局 `AGENTS.md` 合并生效，用于将高 Token、边界清晰的执行工作路由至本机 `opencode-worker` MCP（独立 `opencode serve` + 低价第三方模型）。

## 角色分工

- **Planner（规划 / 拆解 / 审查）**：识别边界清晰、高 Token 消耗的子任务，在执行计划中明确标出可委派给 `opencode-worker` MCP 的工作切片。
- **Executor（调度 / 收尾 / 验收）**：通过 `opencode-worker` MCP 派发任务；亲自负责小改、复杂排错，以及**所有委派改动后的构建、测试和 `git diff` 验收**。
- **`opencode-worker` MCP**：运行在本机独立端口（`127.0.0.1:14096`）的 `opencode serve` 进程，承担大批量或模板化代码执行，不污染主对话上下文。

## 外包边界

- **优先委派给 `opencode-worker`**：
  - 批量补充单元测试；
  - 按现有范式编写 CRUD / 样板代码；
  - 大范围机械重构（重命名、API 迁移、类型补全）；
  - 边界清晰的独立子模块实现；
  - 批量注释、文档整理、翻译；
  - 大目录代码结构梳理与摘要。
- **由 Orchestrator 直接完成**：
  - 几行到几十行的小改；
  - 复杂 Bug 排查与调试；
  - 核心架构设计与接口定型；
  - 强依赖当前主对话上下文的修改；
  - 所有改动落盘后的最终构建、测试与 diff 验收。

## 派发契约（自包含）

OpenCode 看不到主对话历史。每次委派给 `opencode-worker` 时，任务说明必须自包含以下信息：

1. 工作目录与目标文件路径；
2. 具体目标、约束与验收标准；
3. 需要遵循的现有代码范式或参考文件；
4. 明确禁止修改的范围；
5. 期望返回的结果摘要（改动文件列表、关键决策或未解决问题）；
6. 临时文件目录约束：如需生成临时脚本、中间产物、分析草稿或测试输出，只允许写入 `<项目根目录>/.opencode-tmp/`，不得写入 `/tmp`、`~/` 或散落在项目其他路径。

模型选择约定：

- 默认快速便宜档：`suixiang-kimi/k3.2-flash`（样板、单测、文档、机械重构）；
- 较复杂独立模块 / 强推理档：`suixiang-gpt/gpt-6.3-astra`（优先）、`suixiang-gpt/gpt-6.2-astra`、`suixiang-gpt/gpt-6.2-sol`。

- **推理强度（`variant`）约定**：调用 `opencode_run` / `opencode_ask` / `opencode_fire` 时，**默认必须显式传入 `variant: "high"`**（所有模型统一默认 `high`）；如遇高复杂度子任务需要拉高推理强度（如 `xhigh`），**必须先向用户确认**，经同意后再传对应 `variant`，不得擅自升档。
- **调用标识提示**：每次调用 `opencode-worker` MCP 派发任务时，必须在给用户的简短说明中明确写出当前调用的 `opencode-worker/<provider>/<model>@<variant>`（例如：`当前调用 opencode-worker/suixiang-kimi/k3.2-flash@high` 或 `当前调用 opencode-worker/suixiang-gpt/gpt-6.3-astra@high`）。

## 临时文件与清理

- `opencode-worker` 及 Executor 在准备或验收委派任务时产生的所有临时文件（脚本、草稿、中间产物、临时日志等）与触发日志（`opencode-worker-log.md`），必须统一放在 `<项目根目录>/.opencode-tmp/` 目录内，避免在项目根目录散落文件，禁止写入 `/tmp`、`~/` 或项目其他目录。
- 严禁将 `.opencode-tmp/` 加入 Git 暂存区或提交。如需本地忽略，只允许写入 `.git/info/exclude`，除非用户明确要求，否则不要修改受跟踪的 `.gitignore`。
- 验收清理时仅删除 `.opencode-tmp/` 下的临时产物、保留 `.opencode-tmp/opencode-worker-log.md`（除非用户明确要求保留临时产物）；用户如需彻底清空，仍可随时执行 `rm -rf .opencode-tmp` 一键删除。

## 并行、验收与熔断

- **并行防冲突**：同时委派多个任务时，必须确保各任务的写入文件集合互不重叠。
- **失败熔断**：同一子任务若连续失败（鉴权、超时、模型异常、偏离目标）超过 1 次，立即停止重试，由 Executor 接管或升级回 Planner。
- **触发日志与 Token 统计**：默认每起一个独立任务就**新建一个 session**（调用 `opencode_run` 时不传 `sessionId`），此时该会话树对应的 `tokens` 即为本次任务的精确消耗；任务结束后由 Executor 调用 `read_resource(ServerName="opencode-worker_opencode-worker", Uri="opencode://sessions")`（仅返回轻量会话元数据，不拉取完整对话文本、不触发终端沙箱审批），在返回的会话列表中同时汇总主会话（`id == sessionId`）以及**所有关联子会话**（`parentID == sessionId`，如有嵌套子会话则沿 `parentID` 递归归并）的 `tokens.input`、`tokens.cache.read`（若 `cache.write > 0` 一并记为 `read/write`）、`tokens.output`、`tokens.reasoning`。若复用已有 `sessionId`（如同一任务续聊或返工），因 `opencode://sessions` 返回的是该 session 树的**历史累计值**，Executor 必须先按主会话+全部子会话求和得到当前累计值，再减去该 `sessionId` 在 `.opencode-tmp/opencode-worker-log.md` 中此前已记录值之和（若复用的是日志外已有 session，则调用前先读一次 `opencode://sessions` 作为基线相减），仅记录本次增量。随后向 `<项目根目录>/.opencode-tmp/opencode-worker-log.md` 追加一行（目录或文件不存在则自动创建并写入表头，序号从 1 递增），字段为：`序号 | 时间 | 模型 | Session | 耗时 | 输入 (in) | 缓存 (cache) | 输出 (out) | 推理 (reasoning) | 触发场景摘要`（其中「模型」字段统一记为 `opencode-worker/<provider>/<model>@<variant>`，便于区分 `high` 与 `xhigh` 的成本与推理消耗）。
- **Session 清理**：仅在**验收通过且本次 Token 统计已写入 `.opencode-tmp/opencode-worker-log.md` 之后**，由 Executor 调用 `opencode_session_delete(directory, sessionId)` 删除**本次新建**的主 session（OpenCode 服务端会自动级联删除关联子 session）。任务失败、待返工/续聊或用户要求保留排查现场时不得删除；**严禁删除**非本次委派创建的任何历史 session（保护用户日常 `opencode` CLI 会话）。
- **强制验收**：任何委派任务完成后，必须检查 `git status` / `git diff` 并运行对应的构建或测试，确认 `.opencode-tmp/` 未被暂存或跟踪，除 `opencode-worker-log.md` 外的临时文件已按约定清理（除非用户要求保留），Executor 已将本次记录与 Token 统计追加到 `.opencode-tmp/opencode-worker-log.md`，并确认本次新建的 worker session 已在记账完成后通过 `opencode_session_delete` 清理（除非需保留排查/续聊），严禁跳过验收直接宣称完成。
