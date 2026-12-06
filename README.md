# My Agent Team

个人多 Agent 协作 Skill 仓库，基于 [nagi-studio/skills](https://github.com/nagi-studio/skills) 精简而来，仅保留多 Agent 协作与模型表配置相关的两个核心 Skill（`team` 与 `setup-team`）。

## 项目目标

- 保留上游仓库原有的多 Agent 协作流程、能力评估、打分表与动态任务分配机制。
- 聚焦个人常用的原生 Agent CLI 协作场景，去除与多 Agent 协作无关的 Skill 与资源文件。
- 保持轻量、可维护的 Markdown Skill 结构，便于持续跟踪上游改进与按需定制。

## 包含的 Skills

| Skill | 路径 | 说明 |
| --- | --- | --- |
| `team` | [`skills/rookie/team`](./skills/rookie/team) | 按个人模型表与派活规矩挑人，将查资料、审代码或拆分后的子任务派发给其他 AI CLI 协作完成。 |
| `setup-team` | [`skills/rookie/setup-team`](./skills/rookie/setup-team) | 交互式扫描本机已安装的 Agent CLI，记录订阅、擅长/不适合项、打分与派活规矩，试跑验证后生成模型表设置文件。<br><sub>设计灵感来自 Poteto 的 pstack 中的 [setup-pstack](https://github.com/cursor/plugins/tree/main/pstack/skills/setup-pstack)。</sub> |

## 安装方法

使用 [skills CLI](https://github.com/vercel-labs/skills) 安装到用户全局目录（Windows PowerShell 受限执行策略下可使用 `npx.cmd`）：

```bash
npx skills@latest add white-thirteen/my-agent-team -g
```

安装完成后重启当前 Agent 会话，并在新会话中运行 `/setup-team` 生成个人模型表。

> **成对安装说明**：`team` 与 `setup-team` 必须成对安装到同一父目录下。`setup-team` 通过相对路径 `../team/references/clis.md` 引用 CLI 清单，请勿单独只安装 `setup-team`。

## 更新方法

仓库有新版本时，可单独更新已安装的 Skill：

```bash
npx skills@latest update team -g
npx skills@latest update setup-team -g
```

更新完成后重启当前 Agent 会话使新版本生效。

## 维护与校验

提交修改前运行静态校验脚本，确保目录结构、frontmatter、相对链接、行数上限及隐私检查全部通过：

```bash
python scripts/check.py
```

本地开发链接脚本（默认保护已有普通目录，不静默覆盖）：

- **Windows（PowerShell 5.1，使用 Junction）**：`powershell -ExecutionPolicy Bypass -File scripts/link-skills.ps1`（支持 `-DryRun` 预演、`-Backup` 备份已有普通目录后再替换、`-TargetDirs` 指定目标目录）。
- **Unix / macOS**：`./scripts/link-skills.sh`（支持 `--backup` 备份已有非软链目录后再替换、`--dry-run` 预演）。

更多维护约定见 [AGENTS.md](./AGENTS.md)。

## 来源与许可证

- 上游仓库：[nagi-studio/skills](https://github.com/nagi-studio/skills)
- 本仓库保留原仓库的 [MIT License](./LICENSE)（Copyright (c) 2026 Nagi Studio）。
