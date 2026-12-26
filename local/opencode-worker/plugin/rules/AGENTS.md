# OpenCode Cheap Worker 协作规则

启用 `opencode-worker` 插件期间，本规则与全局 `AGENTS.md` 合并生效，用于将高 Token、边界清晰的检索、文档与执行工作路由至本机 `opencode-worker` MCP（独立 `opencode serve` + 低价第三方模型）。

## 角色分工

- **Planner（规划 / 调研调度 / 架构拍板 / 审查）**：
  - 负责核心架构决策、接口定型与 UI 0 → 1 审美定调；
  - 遇到大范围只读调研（触发下方「检索线」时），按**方式 B**直接调用 `opencode_ask`（强制只读、严禁修改文件）获取结构化摘要，避免把大段源码灌进主对话上下文，并将本次调研新建的 `sessionId`、耗时与场景摘要写入移交计划，供 Executor 统一补记 Token 与清理 session；
  - 识别边界清晰、高 Token 消耗的子任务，在执行计划中明确标出可委派给 `opencode-worker` MCP 的工作切片（含长文档执笔、代码与 UI 1 → N 落地）。
- **Executor（调度 / 记账清理 / 收尾 / 验收）**：
  - 通过 `opencode-worker` MCP 派发文档、代码与 UI 落地任务；
  - 统一对本阶段 worker session 及 Planner 方式 B 移交的只读调研 session 完成 Token 记账与清理；
  - 亲自负责小改、复杂排错、UI 标杆与视觉走查，以及**所有委派改动后的构建、测试和 `git diff` 验收**。
- **`opencode-worker` MCP**：运行在本机独立端口（`127.0.0.1:14096`）的 `opencode serve` 进程，承担大范围只读检索、长文档执笔及大批量/模板化执行，不污染主对话上下文。

## 外包边界

### 设计任务强制拆分原则

严禁因为任务包含“设计”二字就把全流程留在主模型；必须拆为三段：
1. **现状检索 / 盘点** → 外包给 `opencode-worker`（强制只读，仅回传浓缩后的结构化摘要）；
2. **核心拍板 / 定调** → 留在 Orchestrator 主模型（架构取舍、关键接口契约、UI 0 → 1 标杆）；
3. **长文档执笔 / 1 → N 铺量** → 外包给 `opencode-worker`（Planner 只给提纲与已拍板结论/标杆，由 worker 展开落盘）。

### 硬触发门槛（满足任一即默认外包）

- **检索线**：预计需读/搜 **≥ 5 个文件**，或跨模块追踪调用链、依赖关系、UI 资产与配置汇总；
- **文档线**：预计落盘 **≥ 80 行**的文档、规格说明或方案正文；
- **批量 / 复刻线**：已有明确范式或标杆（CRUD、UI 1 → N 页面/组件、批量单测、机械重构）。

### 优先委派给 `opencode-worker`

1. **调研与代码检索（强制只读，仅回传结构化摘要）**：
   - 跨目录或涉及 ≥ 5 个文件的源码盘点、调用链追踪、依赖与数据流梳理；
   - 大目录代码结构梳理与模块职责摘要；
   - 现有 UI 资产盘点（Design Tokens、主题/Tailwind 配置、公共组件与 Props 清单、已有页面布局范式）；
   - API 路由表、数据表 Schema、环境变量与配置项全量汇总。
2. **文档与规范编写（预计落盘 ≥ 80 行默认外包）**：
   - 技术设计文档展开（RFC / ADR / 方案书）：主模型给提纲与拍板结论，worker 补全正文、字段表、Mermaid 架构/时序图、迁移与回滚步骤；
   - UI / 交互规格文档（UI Spec）：主模型定完核心布局与交互方向后，worker 补全状态矩阵（加载/空态/报错/无权限/超长截断）、响应式断点、a11y 检查项、文案与校验规则表；
   - 常规工程文档：README、API 文档、使用指南、Changelog、批量代码注释、文档翻译；
   - 低保真文本草稿：已知字段后的二级页面信息清单、ASCII 线框草稿。
3. **业务代码与模块实现**：
   - 按现有范式编写 CRUD、API Client 封装、DTO / Schema / 类型定义、表单校验等样板代码；
   - 边界清晰且接口已定型的独立子模块实现；
   - 辅助脚本与一次性数据处理脚本（临时脚本限写 `.opencode-tmp/`）。
4. **UI 1 → N 批量落地（前提：主模型已定调并完成标杆）**：
   - Design Tokens、CSS Variables、Tailwind theme 配置与亮暗色映射批量生成；
   - 照标杆页面/基准组件范式批量复刻同类页面（列表/表单/详情/弹窗）、Skeleton 骨架屏、Empty/Error 占位组件；
   - 批量响应式断点补齐、i18n 文案抽取、Mock 数据、Storybook stories。
5. **测试与大范围机械重构**：
   - 批量补充单元测试、组件测试、集成测试与测试夹具（Fixtures / Mocks）；
   - 大范围机械重构（跨文件重命名、旧 API 批量迁移、批量类型补全、批量修同类 Lint/编译报错）。

### 由 Orchestrator（主模型）直接完成

- 核心架构决策、技术选型权衡、关键接口契约定义；
- UI 视觉审美定调、首屏与 **0 → 1 标杆页/基准组件**实现，以及依赖浏览器真实渲染画面的视觉走查与像素微调；
- 高歧义 UX 交互流拍板（强依赖与用户多轮确认）；
- 几行到几十行的小改、强依赖当前主对话上下文的修改；
- 复杂 Bug 根因排查与深度调试；
- 所有委派改动落盘后的最终构建、测试与 `git diff` 验收。

## 派发契约（自包含）

OpenCode 看不到主对话历史。每次委派给 `opencode-worker` 时，任务说明必须自包含以下信息：

1. 工作目录与目标文件路径（或只读检索范围）；
2. 具体目标、约束与验收标准；
3. 需要遵循的现有代码范式、UI 标杆或参考文件（文档执笔需附已拍板的提纲与核心结论）；
4. 明确禁止修改的范围（**方式 B 只读调研调用 `opencode_ask` 时，必须显式声明“只读模式，严禁修改/新建任何文件或执行写操作命令”**）；
5. 期望返回的结果摘要（写任务返回改动文件列表、关键决策或未解决问题；只读调研返回固定结构摘要：涉及文件、关键符号/调用链、约束与风险）；
6. 临时文件目录约束：如需生成临时脚本、中间产物、分析草稿或测试输出，只允许写入 `<项目根目录>/.opencode-tmp/`，不得写入 `/tmp`、`~/` 或散落在项目其他路径。

模型选择约定：

- 默认快速便宜档：`suixiang-kimi/k3.2-flash`（常规只读检索、文档与 UI Spec、样板代码、UI 1 → N 铺量、单测、机械重构）；
- 较复杂独立模块 / 强推理档：`suixiang-gpt/gpt-6.3-astra`（优先）、`suixiang-gpt/gpt-6.2-astra`、`suixiang-gpt/gpt-6.2-sol`（跨多层复杂调用链检索、复杂独立业务模块、复杂交互组件）。

- **推理强度（`variant`）约定**：调用 `opencode_run` / `opencode_ask` / `opencode_fire` 时，**默认必须显式传入 `variant: "high"`**（所有模型统一默认 `high`）；如遇高复杂度子任务需要拉高推理强度（如 `xhigh`），**必须先向用户确认**，经同意后再传对应 `variant`，不得擅自升档。
- **调用标识提示**：每次调用 `opencode-worker` MCP 派发任务时，必须在给用户的简短说明中明确写出当前调用的 `opencode-worker/<provider>/<model>@<variant>`（例如：`当前调用 opencode-worker/suixiang-kimi/k3.2-flash@high` 或 `当前调用 opencode-worker/suixiang-gpt/gpt-6.3-astra@high`）。

## 临时文件与清理

- `opencode-worker` 及 Executor 在准备或验收委派任务时产生的所有临时文件（脚本、草稿、中间产物、临时日志等）与触发日志（`opencode-worker-log.md`），必须统一放在 `<项目根目录>/.opencode-tmp/` 目录内，避免在项目根目录散落文件，禁止写入 `/tmp`、`~/` 或项目其他目录。
- 严禁将 `.opencode-tmp/` 加入 Git 暂存区或提交。如需本地忽略，只允许写入 `.git/info/exclude`，除非用户明确要求，否则不要修改受跟踪的 `.gitignore`。
- 验收清理时仅删除 `.opencode-tmp/` 下的临时产物、保留 `.opencode-tmp/opencode-worker-log.md`（除非用户明确要求保留临时产物）；用户如需彻底清空，仍可随时执行 `rm -rf .opencode-tmp` 一键删除。

## 并行、验收与熔断

- **并行防冲突**：同时委派多个任务时，必须确保各任务的写入文件集合互不重叠。
- **失败熔断**：同一子任务若连续失败（鉴权、超时、模型异常、偏离目标）超过 1 次，立即停止重试，由 Executor 接管或升级回 Planner。
- **触发日志与 Token 统计**：默认每起一个独立任务就**新建一个 session**（调用 `opencode_run` / `opencode_ask` 时不传 `sessionId`），此时该会话树对应的 `tokens` 即为本次任务的精确消耗；任务结束后由 Executor 调用 `read_resource(ServerName="opencode-worker_opencode-worker", Uri="opencode://sessions")`（仅返回轻量会话元数据，不拉取完整对话文本、不触发终端沙箱审批），在返回的会话列表中同时汇总主会话（`id == sessionId`）以及**所有关联子会话**（`parentID == sessionId`，如有嵌套子会话则沿 `parentID` 递归归并）的 `tokens.input`、`tokens.cache.read`（若 `cache.write > 0` 一并记为 `read/write`）、`tokens.output`、`tokens.reasoning`。若复用已有 `sessionId`（如同一任务续聊或返工），因 `opencode://sessions` 返回的是该 session 树的**历史累计值**，Executor 必须先按主会话+全部子会话求和得到当前累计值，再减去该 `sessionId` 在 `.opencode-tmp/opencode-worker-log.md` 中此前已记录值之和（若复用的是日志外已有 session，则调用前先读一次 `opencode://sessions` 作为基线相减），仅记录本次增量。随后向 `<项目根目录>/.opencode-tmp/opencode-worker-log.md` 追加一行（目录或文件不存在则自动创建并写入表头，序号从 1 递增），字段为：`序号 | 时间 | 模型 | Session | 耗时 | 输入 (in) | 缓存 (cache) | 输出 (out) | 推理 (reasoning) | 触发场景摘要`（其中「模型」字段统一记为 `opencode-worker/<provider>/<model>@<variant>`，便于区分 `high` 与 `xhigh` 的成本与推理消耗）。
- **方式 B 延迟补记**：Planner 在 Plan Mode 下直接调用只读 `opencode_ask` 产生的 `sessionId` 因无法写文件，必须在移交给 Executor 的执行计划中附上 `sessionId`、耗时与场景摘要；由 Executor 在本轮执行收尾时通过 `opencode://sessions` 统一补记日志并清理。若整场对话仅停留在只读讨论未进入 Executor，该 session 可暂留，待后续进入执行阶段或用户要求时统一补记再清理（严禁未记账先删除）。
- **Session 清理**：仅在**验收通过且本次 Token 统计已写入 `.opencode-tmp/opencode-worker-log.md` 之后**，由 Executor 调用 `opencode_session_delete(directory, id)` 删除**本次新建**的主 session（OpenCode 服务端会自动级联删除关联子 session）。任务失败、待返工/续聊或用户要求保留排查现场时不得删除；**严禁删除**非本次委派创建的任何历史 session（保护用户日常 `opencode` CLI 会话）。
- **强制验收**：任何委派任务完成后，必须检查 `git status` / `git diff` 并运行对应的构建或测试，确认 `.opencode-tmp/` 未被暂存或跟踪，除 `opencode-worker-log.md` 外的临时文件已按约定清理（除非用户要求保留），Executor 已将本次记录与 Token 统计（含 Planner 方式 B 移交的只读调研 session）追加到 `.opencode-tmp/opencode-worker-log.md`，并确认本次新建的 worker session 已在记账完成后通过 `opencode_session_delete` 清理（除非需保留排查/续聊），严禁跳过验收直接宣称完成。
