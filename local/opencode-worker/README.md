# 本地 `opencode-worker` 配置与操作指南

本目录用于将廉价子代理方案迁移到本地 macOS 机器：通过 **Antigravity Plugin + `AlaeddineMessadi/opencode-mcp` + 独立端口的 `opencode serve`** 与 Orchestrator 协同工作。

本方案严格遵循 OpenCode 官方承诺的配置与服务端契约：
- **配置加载顺序（官方规则，从低到高）**：`~/.config/opencode/opencode.json` → 祖先目录 `opencode.json` → 当前项目目录 `opencode.json` → `/etc/opencode/opencode.json`。
- **直接复用现有配置**：不额外维护配置副本、不使用未公开的环境变量；`provider` 与模型直接读取你的 `~/.config/opencode/opencode.json`。
- **端口与认证隔离**：固定监听 `127.0.0.1:14096`（避开默认 `4096`），并使用官方服务端文档约定的 `OPENCODE_PASSWORD` 启用 HTTP Basic Auth（默认用户名 `opencode`）。
- **认证复用**：直接复用你本地已有的 `opencode` 登录态（`~/.local/share/opencode/opencode.db`），无需重新配置密钥。

## 目录结构

```text
local/opencode-worker/
├── README.md                                  # 本操作手册
├── plugin/                                    # 复制到 ~/.gemini/config/plugins/opencode-worker/
│   ├── plugin.json                            # 插件清单（UI 一键启停）
│   ├── mcp_config.json                        # opencode-mcp 配置（变量化密码，无明文）
│   └── rules/
│       └── AGENTS.md                          # Orchestrator 路由、契约与验收规则
└── serve/
    ├── start-opencode-serve.sh                # 极简启动脚本（接收 [password-file] [port]）
    └── com.local.opencode-serve.plist.template # macOS launchd 开机自启模板
```

---

## 操作步骤

### 第 1 步：验证本地 `opencode` CLI 与权限护栏

先确认常用模型认证已通：

```bash
opencode run -m suixiang-kimi/k3.2-flash "reply ok"
```

如需给高危 shell 命令加护栏，建议直接按官方规则合入你的 `~/.config/opencode/opencode.json`（或仅放在特定项目根目录的 `opencode.json` 中）：

```json
{
  "permission": {
    "bash": {
      "*": "allow",
      "rm -rf *": "deny",
      "rm -fr *": "deny",
      "sudo *": "deny",
      "git push *": "deny",
      "git reset --hard *": "deny",
      "git clean -fd*": "deny",
      "chmod -R *": "deny",
      "chown -R *": "deny"
    }
  }
}
```

> 说明：具体字段格式以你当前安装的 OpenCode 官方文档为准（例如 2.x 的 `permissions` / `shell` 规则写法）；如果某个仓库自带 `opencode.json`，按官方优先级它会覆盖 `~/.config/opencode/opencode.json` 中的同名配置。

---

### 第 2 步：生成本机 `opencode serve` 专用随机密码

```bash
mkdir -p ~/.config/opencode
openssl rand -base64 24 > ~/.config/opencode/mcp-server.password
chmod 600 ~/.config/opencode/mcp-server.password
```

查看密码（第 5 步需要粘贴到 Antigravity 插件设置页）：

```bash
cat ~/.config/opencode/mcp-server.password
```

---

### 第 3 步：启动独立 `opencode serve`（`127.0.0.1:14096`）

启动脚本只接受两个可选位置参数：`start-opencode-serve.sh [password-file] [port]`，内部使用官方 `OPENCODE_PASSWORD` 环境变量启动：

```bash
OPENCODE_PASSWORD="$PASSWORD" exec "$BIN" serve --hostname 127.0.0.1 --port 14096
```

#### 方式 A：前台测试运行

```bash
# 使用默认参数（~/.config/opencode/mcp-server.password 和 14096）
/Users/fyj/Documents/project-new/sbx-envs/local/opencode-worker/serve/start-opencode-serve.sh

# 或显式传入密码文件路径与端口
/Users/fyj/Documents/project-new/sbx-envs/local/opencode-worker/serve/start-opencode-serve.sh \
  ~/.config/opencode/mcp-server.password 14096
```

#### 方式 B：配置 macOS `launchd` 后台开机自启（推荐验证通过后执行）

> macOS TCC 会阻止 `launchd` 直接拉起的 `/bin/bash` 读取 `~/Documents/` 下的脚本（报错 `Operation not permitted`）。因此这里先把启动脚本复制到 `~/.local/bin/` 再生成 plist。

```bash
REPO_ROOT="$(pwd)"
START_SCRIPT="$HOME/.local/bin/start-opencode-serve.sh"
TEMPLATE="$REPO_ROOT/local/opencode-worker/serve/com.local.opencode-serve.plist.template"
PLIST="$HOME/Library/LaunchAgents/com.local.opencode-serve.plist"

mkdir -p "$HOME/.local/bin" "$HOME/Library/LaunchAgents"
cp "$REPO_ROOT/local/opencode-worker/serve/start-opencode-serve.sh" "$START_SCRIPT"
chmod 700 "$START_SCRIPT"

sed \
  -e "s|{{HOME}}|$HOME|g" \
  -e "s|{{START_SCRIPT_PATH}}|$START_SCRIPT|g" \
  "$TEMPLATE" > "$PLIST"
chmod 600 "$PLIST"
plutil -lint "$PLIST"

launchctl bootout "gui/$(id -u)/com.local.opencode-serve" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl kickstart -k "gui/$(id -u)/com.local.opencode-serve"
```

> **关于 `~/Documents`、`~/Desktop`、`~/Downloads` 的额外说明**：把启动脚本放进 `~/.local/bin/` 只能解决 `launchd` 启动脚本本身的读取权限；后续如果 `opencode-worker` 需要读写上述 TCC 保护目录中的项目且遇到 `Operation not permitted`，可在「系统设置 → 隐私与安全性 → 完全磁盘访问权限」中添加 `/opt/homebrew/bin/opencode`（文件选择框里按 `Cmd+Shift+G` 输入路径）并执行 `launchctl kickstart -k "gui/$(id -u)/com.local.opencode-serve"`，或将工作项目放在不受 TCC 限制的目录（例如 `~/dev/`）。

查看运行状态与日志：

```bash
launchctl print "gui/$(id -u)/com.local.opencode-serve" | head -n 40
tail -n 30 "$HOME/Library/LaunchAgents/opencode-mcp-serve.log" "$HOME/Library/LaunchAgents/opencode-mcp-serve.err.log"
```

停止 / 卸载 `launchd` 服务：

```bash
launchctl bootout "gui/$(id -u)/com.local.opencode-serve"
rm -f "$HOME/Library/LaunchAgents/com.local.opencode-serve.plist"
rm -f "$HOME/Library/LaunchAgents/opencode-mcp-serve.log" "$HOME/Library/LaunchAgents/opencode-mcp-serve.err.log"
rm -f "$HOME/.local/bin/start-opencode-serve.sh"
```

---

### 第 4 步：全局安装锁定版本的 `opencode-mcp` 并安装 Antigravity 插件

直接全局安装一次锁定版本，避免每次启动通过 `npx` 联网检查解析版本（启动秒开、离线可用）：

```bash
npm view opencode-mcp version
npm install -g opencode-mcp@<你查到的版本号>
which opencode-mcp
```

确认输出为 `/opt/homebrew/bin/opencode-mcp`（与 `plugin/mcp_config.json` 中的 `command` 一致；若路径不同，同步更新 `mcp_config.json`）。

> 若不想装进全局 npm，也可改用 `npm install --prefix ~/.local/lib/opencode-mcp opencode-mcp@<你查到的版本号>`，并将 `mcp_config.json` 中的 `command` 改为 `/Users/<你的用户名>/.local/lib/opencode-mcp/node_modules/.bin/opencode-mcp`。

然后将插件目录复制到 Antigravity 全局插件目录：

```bash
mkdir -p ~/.gemini/config/plugins
cp -R local/opencode-worker/plugin ~/.gemini/config/plugins/opencode-worker
```

> 后续若修改了 `local/opencode-worker/plugin/` 下的文件，重新执行 `cp -R local/opencode-worker/plugin/. ~/.gemini/config/plugins/opencode-worker/` 覆盖同步即可（注意源路径末尾的 `/.`，避免在目标目录内多出一层 `plugin/`；或改用 `ln -s` 软链到绝对路径）。

---

### 第 5 步：在 Antigravity 中填写密码并启用插件

因为 `mcp_config.json` 声明了 `variables`（`OPENCODE_SERVER_PASSWORD`，供 `opencode-mcp` 客户端连接服务端使用），新建的插件默认处于**禁用**状态：

1. 打开 Antigravity 的 **Customizations / Plugins** 页面，找到 `opencode-worker`（如果 UI 尚未显示新复制的目录，刷新或重启一次 App）。
2. 在配置表单的 **OpenCode Server Password** 中粘贴第 2 步生成的密码（`cat ~/.config/opencode/mcp-server.password` 的输出）。
3. 打开启用开关。

---

### 第 6 步：端到端验证与日常管理

1. 在 Antigravity 中新开对话，测试：
   > 检查 `opencode-worker` MCP 连通性并列出当前可用的廉价模型
2. 确认能正常调用且**不弹出终端沙箱确认**。
3. 验证日常 `opencode` CLI 不受影响：另开终端直接运行 `opencode` 仍走默认端口 `4096`。
4. **任务临时文件、Session 自动清理与一键清空**：规则已约定所有委派任务产生的临时脚本、草稿与中间产物统一写入目标项目的 `.opencode-tmp/` 目录（禁止写入 `/tmp` 或散落在项目各处），`.opencode-tmp/` 同时存放任务临时文件与触发日志 `opencode-worker-log.md`；验收后默认清理临时产物并保留日志，且不会加入 Git 暂存；同时在验收通过且 Token 记账完成后，Executor 会自动调用 `opencode_session_delete` 删除本次新建的 worker session（级联删除关联子 session），保持你日常 `opencode` CLI 会话列表干净。用户随时可在项目根目录执行 `rm -rf .opencode-tmp` 一键清空。
5. **临时停用 / 恢复**：直接在 Antigravity Plugins 页面开关 `opencode-worker`，启用时路由规则与 MCP 一起生效，关闭时一起卸载，不影响你的全局 `AGENTS.md`。
6. **彻底卸载**：
   - 在 Plugins 页面关闭 `opencode-worker` 并删除 `~/.gemini/config/plugins/opencode-worker`；
   - 按第 3 步卸载 `launchd` 服务；
   - 按需删除 `~/.config/opencode/mcp-server.password`。
