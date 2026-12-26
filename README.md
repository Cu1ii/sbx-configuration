# sbx-envs

Docker Sandboxes (`sbx`) 分层环境配置仓库：按 **公共底座 + 主环境（`sandbox/`）+ 能力叠加层（`mixin/`）** 组合使用；同时提供宿主机本地扩展方案（`local/`）。

## 目录结构

| 分层 | 路径 | 说明 |
| --- | --- | --- |
| 底座 | `base.sbxenv.yaml` | 必选，挂载宿主机项目目录（`--env-arg project=...`） |
| 主环境（多选一） | `sandbox/agy/agy.sbxenv.yaml` | Antigravity 官方独立镜像 |
| 主环境（多选一） | `sandbox/agy/agy-shell.sbxenv.yaml` | Shell 底座 + Antigravity mixin（推荐用于叠加多个 mixin） |
| 主环境（多选一） | `sandbox/cursor/cursor.sbxenv.yaml` | Cursor 官方镜像 |
| 主环境（多选一） | `sandbox/grok/grok.sbxenv.yaml` | 自定义 Grok 镜像（`cu1ii/sbx-grok`） |
| 能力叠加（可多选） | `mixin/playwright.sbxenv.yaml` | Playwright E2E 浏览器测试 + 放行本地测试端口 |
| 能力叠加（可多选） | `mixin/cheap-llm.sbxenv.yaml` | `opencode-mixin` + 廉价模型子 agent `cheap-worker` + OpenRouter Jev (`jev-decide`) |
| Kit 模板 | `template/<name>/` | 自定义 Sandbox Kit 构建定义（供 GitHub Actions 构建推送） |
| 本地扩展 | `local/opencode-worker/` | 宿主机本地廉价子代理方案（Antigravity Plugin + `opencode-mcp` + 独立端口 `opencode serve`），详见 [`local/opencode-worker/README.md`](local/opencode-worker/README.md) |

## 执行示例

### 1. agy-shell + Playwright

```shell
export SBX_ENV_PATH='/path/to/sbx-envs'

sbx env run \
  "$SBX_ENV_PATH/base.sbxenv.yaml" \
  "$SBX_ENV_PATH/sandbox/agy/agy-shell.sbxenv.yaml" \
  "$SBX_ENV_PATH/mixin/playwright.sbxenv.yaml" \
  --env-arg project="$PWD" \
  --env-arg testPorts="localhost:8080,localhost:5173" \
  --name neocat-agy
```

### 2. agy-shell + 廉价模型子 agent（DeepSeek / Kimi / MiniMax / OpenRouter / SuiXiang）

```shell
# 一次性：在宿主机钥匙串里存 Key（只配你要用的）
sbx secret set deepseek      # 自定义服务若不被识别，见 sbx secret --help
sbx secret set moonshot
sbx secret set minimax
sbx secret set openrouter
sbx secret set suixiang-gpt
sbx secret set suixiang-kimi

sbx env run \
  "$SBX_ENV_PATH/base.sbxenv.yaml" \
  "$SBX_ENV_PATH/sandbox/agy/agy-shell.sbxenv.yaml" \
  "$SBX_ENV_PATH/mixin/cheap-llm.sbxenv.yaml" \
  --env-arg project="$PWD" \
  --env-arg cheapDefaultModel="suixiang-kimi/k3.2-flash" \
  --name neocat-agy-cheap
```

> **安全提示（切勿泄露密钥）**：
> - 创建沙箱时会把宿主机 `~/.config/opencode/opencode.json`（可通过 `--env-arg opencodeConfig=...` 覆盖）单独拷贝进沙箱的 `/home/agent/.config/opencode/opencode.json`，不会带入宿主机该目录下的其他文件，也不会覆盖沙箱原有目录。
> - **不要在 `opencode.json` 里写入明文 API Key / Token**（OpenCode v2 凭据默认在 `~/.local/share/opencode/opencode.db`，不会被拷贝）。
> - 真实密钥统一由宿主机 `sbx secret` 托管；自定义供应商在 `opencode.json` 中使用环境变量引用即可（如 `{env:SUIXIANG_GPT_API_KEY}`、`{env:SUIXIANG_KIMI_API_KEY}`、`{env:DEEPSEEK_API_KEY}`、`{env:MOONSHOT_API_KEY}`、`{env:MINIMAX_API_KEY}`、`{env:OPENROUTER_API_KEY}`），请求出站时由 `sbx` 代理注入真实 Key。
> - 宿主机修改 `opencode.json` 后，重建沙箱会自动同步；若不想重建，也可直接执行 `sbx cp ~/.config/opencode/opencode.json <sandbox-name>:/home/agent/.config/opencode/opencode.json` 手动同步。

沙箱内在 agy 中直接说：`用 cheap-worker 子 agent（model=kimi/kimi-k2-turbo-preview）给 src/utils 补单测`。

OpenRouter TypeSafe Jev 已通过 `jev-decide` CLI + 全局 Skill `jev-decide` 接入（复用 `OPENROUTER_API_KEY`，默认模型 `~typesafe/jev-latest`，可通过 `--env-arg jevDefaultModel=...` 覆盖）。

### 3. 宿主机本地 `opencode-worker`（Antigravity + OpenCode MCP）

如需在宿主机直接将高 Token 工作路由给廉价模型（不依赖 Docker 沙箱，且不影响日常 `opencode` CLI 默认 `4096` 端口），可使用 `local/opencode-worker/`：

- **架构**：通过 Antigravity Plugin（[`plugin/`](local/opencode-worker/plugin/)）+ `opencode-mcp` 连接本机独立端口（`127.0.0.1:14096`，Basic Auth 鉴权）的 `opencode serve`，复用现有 `~/.config/opencode/opencode.json` 与登录态。
- **分工与路由**：在 [`AGENTS.md`](local/opencode-worker/plugin/rules/AGENTS.md) 中约定「设计三段式」与硬触发门槛（≥ 5 文件只读调研、≥ 80 行文档/UI Spec 执笔、业务样板、UI 1 → N 批量落地、批量单测与机械重构默认委派，默认 `suixiang-kimi/k3.2-flash@high`，较复杂子模块用 `suixiang-gpt/gpt-6.3-astra@high`）；核心架构拍板、UI 0 → 1 标杆与最终验收留在 Orchestrator 主模型。
- **产物与清理**：任务临时文件与 Token 统计日志统一写入项目根目录 `.opencode-tmp/`（本仓库已加入 `.gitignore`），验收并记账完成后自动清理临时产物与本次新建的 worker session。

完整的密码生成、macOS `launchd` 后台自启、全局安装 `opencode-mcp` 与插件同步步骤，请见 [`local/opencode-worker/README.md`](local/opencode-worker/README.md)。
