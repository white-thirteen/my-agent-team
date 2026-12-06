# 编程 Agent 命令行工具清单

2026 年 12 月 4 日按官方文档、安装包源码和 `--help` 核对。参数会随版本变，第一次用某个工具时先跑 `<命令> --help` 对一遍，再试跑一次。

## 怎么读这张表

- **无头**：跑一轮就退出、答案打到标准输出的写法。Unix/macOS 在结尾接 `</dev/null`（Windows PowerShell 5.1 改用 `cmd /c "... < NUL"`，见文末 Windows 适配说明）。很多工具发现标准输入不是终端就会去读它，不关闭 stdin 会卡住，或者把别的内容拼进任务里。
- **只读** 一列分四档：
  - **系统级**：操作系统沙箱拦写入，shell 命令也写不了文件。
  - **工具级**：写文件的工具被关掉或拦下，shell 靠规则或提示词约束，偶尔漏。
  - **不严格**：只靠提示词或权限询问，照样可能改文件。
  - **没有**：这个工具在无头模式下没有只读写法。
- 「不严格」和「没有」的工具，放进单独的 git worktree 里跑，跑完看 `git status`。

## 国内厂商

| 工具 | 命令 | 无头 | 只读写法 | 只读 | 选模型 | 备注 |
|---|---|---|---|---|---|---|
| DeepSeek Harness | `dsh` | `dsh --profile headless "<任务>"`（可简写 `dsh headless`，`-` 读 stdin） | `--permission-mode read-only --approval-policy never` | 系统级（Windows 用 `pwsh-sandbox` + `fs-sandbox`） | 没有参数，在 profile 的 `cordis.patch.yml` 或 `--patch` 中改 `agent-default-model` | 0.2.2-rc.5 核对；内置预设 `read-only` / `workspace-write`（默认）/ `danger-full-access`；`--approval-policy never` 仅关审批弹窗，必须与 `--permission-mode read-only` 合用才只读；支持 `--json`、`--session-id <id>`、`--add-dir <path>`、`--from-default-profile <name>`、`--patch <path>`；Windows 只读沙箱下内部 `pwsh` 可能报 `0xC0000142`，只读活宜派纯文件/代码/文档分析（`read`/`glob`/`grep`）；走账号路由需在 `headless/cordis.patch.yml` 开启 `authorization`、`credentials`、`deepseek-account` |
| Kimi Code | `kimi` | `kimi -p "<任务>"` | 无 | 没有 | `-m` | `-p` 会强制全自动执行，和 `--plan` 同用直接报错 |
| MiniMax Code | `mcode` | `mcode exec "<任务>"` | 无 | 没有 | `--model provider/model` | `--permission off` 是全部放行，不是只读 |
| Qwen Code | `qwen` | `qwen -p "<任务>"` | `--approval-mode plan` | 工具级 | `-m` | `--sandbox` 是容器隔离，不是只读 |
| 阿里 Qoder CLI | `qoder`，旧名 `qodercli` | `qoder -p "<任务>"` | `--permission-mode dont_ask` | 不严格 | `-m` | `-p` 下 `--permission-mode plan` 不生效；settings 里的放行规则仍能放写入 |
| 智谱 ZCode | `zcode` | `zcode --prompt "<任务>" --mode plan` | `--mode plan` | 不严格 | 没有参数，在配置文件里改 | 只能从开源仓库自己构建；不写 `--mode` 时默认全自动 |
| 腾讯 CodeBuddy | `codebuddy` | `codebuddy -p "<任务>"` | `--permission-mode plan` | 不严格 | `--model` | `-p` 下需要询问的操作默认拒绝，但设了放行规则就能改文件 |
| 字节 TRAE CLI | `traecli` | `traecli exec "<任务>"` | `-s read-only` | 系统级 | `-m` | 2.0 里 `-p` 是 `--profile`；加了 `-y` 只读失效 |
| 阶跃 Step Code | `step` | `step -p "<任务>"` | `--tools read,grep,find,ls` | 工具级，写和 shell 工具都不加载 | `--model` | `--plan` 不严格，shell 照常能跑 |
| 小米 MiMo Code | `mimo` | `mimo run "<任务>"` | `--agent plan` | 不严格 | `-m provider/model` | 编辑工具禁用，shell 默认放行 |
| 华为 CodeArts | `codearts` | `codearts run "<任务>"` | `--agent plan` | 不严格 | `-m provider/model` | 需要华为云账号和套餐 |

## 海外与开源

| 工具 | 命令 | 无头 | 只读写法 | 只读 | 选模型 | 备注 |
|---|---|---|---|---|---|---|
| Claude Code | `claude` | `claude -p "<任务>"` | `--permission-mode plan` | 工具级 | `--model` | 只能用 Claude 模型 |
| Codex CLI | `codex`（Windows 受限策略下用 `codex.cmd`） | `codex exec "<任务>" -o "$OUT"`（`-` 读 stdin） | `-s read-only --ignore-rules` | 系统级 | `-m` | 0.144.4 核对；一定写 `-s read-only`，本机配置可能把默认改成可写；`--ignore-rules` 不加载本机放行规则；`-o` 直接写 UTF-8 文件；支持 `-C <DIR>`、`--json`、`--ephemeral`、`codex exec resume [--last \| <ID>]` |
| Grok Build | `grok` | `grok -p "<任务>"` | `--sandbox read-only` | 系统级 | `-m`，`--effort` | 能搜 X；仍可写 `~/.grok` 和临时目录；沙箱套不上时只警告、照常跑 |
| Antigravity | `agy` | `agy -p "<任务>"` | `--mode plan` | 不严格 | `--model` | `-p` 要放最后，紧跟任务：`agy --mode plan -p "<任务>"`，写在别的参数前面会把下一个参数当成任务；`--sandbox` 只管终端命令；个人 Google 账号用它 |
| Gemini CLI | `gemini` | `gemini -p "<任务>"` | `--approval-mode plan` | 工具级 | `-m` | 2026 年 6 月 18 日起不再服务个人 Google 账号 |
| Cursor CLI | `cursor-agent`，也叫 `agent` | `cursor-agent -p "<任务>"` | `--mode ask` | 工具级 | `--model` | 多家模型 |
| GitHub Copilot CLI | `copilot` | `copilot -p "<任务>"` | 无现成参数，用 `--deny-tool` 关掉写工具 | 没有 | `--model` | `--sandbox` 只罩 shell，起不来会退回不沙箱 |
| OpenCode | `opencode` | `opencode run "<任务>"` | `--agent plan` | 不严格 | `-m provider/model` | 多家模型，国产模型大多能从这里调用；npm 包是 `@opencode/cli` |
| Amp | `amp` | `amp -x "<任务>"` | 无 | 没有 | `--model` | 只能在设置里关工具 |
| Factory Droid | `droid` | `droid exec "<任务>"` | 默认就是只读 | 工具级 | `-m` | 加 `--auto` 才能写 |
| Kiro CLI | `kiro-cli` | `kiro-cli chat --no-interactive "<任务>"` | `--trust-tools=read_file,grep_search` | 工具级 | `--model` | 无头下没放行的工具默认拒绝；`--mode spec` 不是只读 |
| Pi | `pi` | `pi -p "<任务>"` | `--tools read,grep,find,ls` | 工具级 | `--model provider/id` | MCP 和扩展工具不受 `--tools` 限制 |
| Cline | `cline` | `cline "<任务>"` | `--plan` | 工具级 | `-m` | 单次运行默认全自动；这里的 `-p` 是 `--plan` |
| Goose | `goose` | `goose run -t "<任务>"` | 无 | 没有 | `--provider`，`--model` | |
| Aider | `aider` | `aider --message "<任务>"` | `--chat-mode ask` | 工具级 | `--model` | `-m` 是 `--message`，不是模型 |
| Crush | `crush` | `crush run "<任务>"` | 无 | 没有 | `-m provider/model` | `crush run` 自动批准所有操作，不适合派只读活 |
| Muse Code | `muse` | `muse exec "<任务>"` | 只能在 settings 里设 read-only profile | 系统级（设了 profile 时） | `--model` | |

## Windows（PowerShell 5.1）适配说明

Windows PowerShell 5.1 与 POSIX Bash 存在以下差异，调用外部 CLI 时按此对照调整：

| Unix / Bash 写法 | Windows PowerShell 5.1 适配写法 | 说明 |
| --- | --- | --- |
| `command -v <cmd>` | `Get-Command <cmd> -ErrorAction SilentlyContinue` | PowerShell 无 `command` 内建命令；受限执行策略禁止 `.ps1` 时，npm 全局 CLI（如 `codex`、`npx`）需显式调用 `.cmd` 后缀（如 `codex.cmd`）。 |
| `</dev/null` | `cmd /c "<命令> < NUL"` | PowerShell 5.1 不支持 `<` 重定向运算符且无 `/dev/null`；`cmd /c "... < NUL"` 可干净关闭 stdin。 |
| `> "$OUT"` | 优先用原生 `-o "$OUT"`；否则 `cmd /c "<命令> < NUL > ""$OUT"""` | PowerShell 5.1 的 `>` 默认写 UTF-16LE 易乱码；原生 `-o` 与 `cmd /c` 重定向均保留 CLI 原生 UTF-8 字节流。 |
| 命令行直接拼多行/含引号提示词 | 写无 BOM UTF-8 临时文件，再用 `- < "$PROMPT_FILE"` | `[IO.File]::WriteAllText($p, $text, [Text.UTF8Encoding]::new($false))` 后传给支持 `-` 读 stdin 的 CLI（如 `codex.cmd exec ... -`、`dsh --profile headless ... -`），彻底规避引号、`&`、换行转义问题。 |
| 后台并行 `cmd &` | 使用宿主 Agent 异步命令工具，或 `Start-Process` / `Start-Job` | PowerShell 5.1 不支持 POSIX 尾部 `&` 后台作业。 |

### Windows PowerShell 5.1 参考模板

```powershell
# 1. Codex 只读（短任务，原生 -o 输出 UTF-8）
cmd /c "codex.cmd exec -C ""$WORKDIR"" -m <模型> -s read-only --ignore-rules -o ""$OUT"" ""<任务>"" < NUL"

# 2. Codex 只读（长任务/含换行引号，UTF-8 临时文件通过 stdin 传入，附加 --json）
[IO.File]::WriteAllText($PROMPT_FILE, $promptText, [Text.UTF8Encoding]::new($false))
cmd /c "codex.cmd exec -C ""$WORKDIR"" -m <模型> -s read-only --ignore-rules --json -o ""$OUT"" - < ""$PROMPT_FILE"" > ""$JSONL_OUT"""

# 3. Codex 动手（建议在独立 git worktree 中执行）
cmd /c "codex.cmd exec -C ""$WORKTREE"" -m <模型> -s workspace-write -o ""$OUT"" - < ""$PROMPT_FILE"""

# 4. DeepSeek-Harness（0.2.2-rc.5）只读（--permission-mode 与 --approval-policy 缺一不可）
cmd /c "dsh --profile headless --permission-mode read-only --approval-policy never - < ""$PROMPT_FILE"" > ""$OUT"""

# 5. DeepSeek-Harness 动手（在独立 git worktree 中可用 --add-dir 放行共享 .git）
cmd /c "dsh --profile headless --permission-mode workspace-write --approval-policy never - < ""$PROMPT_FILE"" > ""$OUT"""
```
