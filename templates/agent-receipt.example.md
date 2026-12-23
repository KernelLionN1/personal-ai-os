---
title: "全局统一 Agent 回执与分支操作简报模板（Unified Agent Receipt）"
template_id: doc.agent-receipt
template_version: 1
model_mode: as_is
source_commit: "{{source_commit}}"
updated: "{{updated}}"
status: active
owner: "{{owner}}"
---

# 全局统一 Agent（智能体）回执与分支操作简报模板（Unified Agent Receipt）

> **单一事实来源声明（SSOT，Single Source of Truth）**：本模板为公开脱敏示例，适用于内部 Subagent（子智能体）、Orca Worker（工作节点）及外部/跨端 Agent（如 Codex、Claude、Cursor），与模板索引 `capabilities/templates/registry.yaml`、契约配置 `harness-contracts.json` 及 `receipt_check.py` 保持严格一致；**统一按 `registry.yaml` 选路，禁止 AI 自造汇报模板或擅自增删必填字段**。

## 1. 通用硬约束（Context Window Guard & Dispatch Binding）

1. **≤20 行极简回执（保护上下文窗口）**：主控（`lead`）聊天框只接收 ≤20 行精简回执；大块终端日志、完整 `git diff` 与排查过程一律先写 `/tmp/<dispatch_id>.report.md`，聊天框仅回传 `Report: /tmp/<dispatch_id>.report.md` 指针，由主控验收后归档至 `~/.orca/dispatches/<project_key>/<YYYYMMDD-topic>/`。
2. **前 3 个非空行强制回显 `dispatch_id`**：`receipt_check.py` 要求前 3 个非空行必须包含 `dispatch_id: <dispatch_id>`；评审类回执首行固定为裁决枚举 `GO | CONDITIONAL_GO | NO_GO`，`dispatch_id` 紧随其后。
3. **精确基线与实证口径**：涉及代码或分支操作的回执必须携带精确分支与 Commit SHA（`Base: <branch>@<short-sha> (clean|dirty)`）、已跑命令与退出码（Exit Code），以及明确区分「已跑」与「未跑/跳过（含原因）」。
4. **双轴评审不跨轴重排（Two-Axis Review）**：`reviewer`（原 `code-reviewer`）与外部评审 Agent 必须将 `[Standards]`（工程规范轴）与 `[Spec]`（需求规格轴）独立分栏输出，严禁合并或跨轴重排；无需求文档时 `[Spec]` 显式写 `no spec available`。

---

## 2. 五类统一回执骨架（Five Canonical Skeletons）

### 2.1 编码实现 / 返修回执（`coder`）

- **校验命令**：`receipt_check.py --role coder --brief-file <brief路径> --no-record`（缺 `[Red]` 失败证据直接打回）

```markdown
# 极简任务回执（≤20 行）
dispatch_id: {{dispatch_id}}
Base: {{branch}}@{{short_sha}} (clean)
Report: /tmp/{{dispatch_id}}.report.md
- **目标**：{{goal_one_line}}
- **文件清单**：`{{changed_files}}`（{{change_summary}}）
- **验证（已跑 / 未跑或跳过）**：已跑 `{{verify_cmd}}`（退出码 `0`，`{{pass_summary}}`）；未跑/跳过 `{{skipped_scope}}`（`{{skip_reason}}`）
- **未决 / 下一棒唯一动作**：未决 `{{blockers_or_none}}`；下一棒 `{{next_action}}`
[Skill] {{skills_used}}
[Red] `{{red_cmd}}` -> FAILED（{{red_error_summary}}）
[Green] `{{green_cmd}}` -> PASS（{{green_pass_summary}}, exit 0；Commit `{{commit_sha}}`）
```

### 2.2 跨端 / 异构评审回执（`reviewer` / Codex / Claude / Cursor）

- **校验命令**：
  - 默认评审：`receipt_check.py --role code-reviewer --brief-file <brief路径> --no-record`
  - 挂载 `code-audit`：`receipt_check.py --role code-reviewer --expect-audit --brief-file <brief路径> --no-record`
  - 挂载 `live-verify-gate`：`receipt_check.py --role code-reviewer --expect-live --brief-file <brief路径> --live-report <json> --repo-root <repo> --head <sha> --expect-run-id <run_id> --expect-smoke <cmd> --no-record`（缺任一绑定参数均会拒收，详见 `live_report_verify.py`）
- **约束**：首行必须为 `GO`、`CONDITIONAL_GO` 或 `NO_GO`；`[Standards]` 与 `[Spec]` 必须独立分栏、附精确 `file:line` 锚点，严禁跨轴重排；`[Gates]` 须附精确 `file:line` 锚点（含已跑门禁命令与脏工作区核验）或合法无问题豁免（如 `无问题`）。

```markdown
{{verdict}}
dispatch_id: {{dispatch_id}}
Base: {{branch}}@{{short_sha}} (clean)
Report: /tmp/{{dispatch_id}}.report.md
- **目标**：{{review_scope_one_line}}
- **验证（已跑 / 未跑或跳过）**：已跑 `{{verify_cmd}}`（退出码 `0`）；未跑/跳过 `{{skipped_scope}}`（`{{skip_reason}}`）
- **未决 / 下一棒唯一动作**：未决 `{{blockers_or_none}}`；下一棒 `{{next_action}}`
[Skill] {{skills_used}}
[Standards] {{standards_findings_or_no_issues_with_file_line}}
[Spec] {{spec_findings_or_no_spec_available}}
[Gates] {{gates_cmd_and_file_line_anchor_or_valid_exemption}}
```

> 若挂载 `--skill code-audit`，按 `receipt_check.py --expect-audit` 紧随 `[Gates]` 追加四段（每段独占行首）：
> `[Metrics]`（量化指标与热点数据） / `[Findings]`（含 `file:line` 缺陷清单） / `[Cage]`（静态/属性/回归门禁路由） / `[Actions]`（可执行整改项）。

### 2.3 只读调研 / 架构审计回执（`readonly-research`，`merge_authority: false`）

- **校验命令**：`receipt_check.py --role readonly-research --brief-file <brief路径> --no-record`
- **必填三段**：`[Sources]`、`[Evidence]`、`[Unverified]`。

```markdown
# 只读调研回执（≤20 行；merge_authority: false）
dispatch_id: {{dispatch_id}}
Base: {{branch}}@{{short_sha}} (clean)
Report: /tmp/{{dispatch_id}}.report.md
- **结论**：{{research_conclusion_one_line}}
- **验证（已跑 / 未跑或跳过）**：已跑 `{{verify_cmd}}`（退出码 `0`）；未跑/跳过 `{{skipped_scope}}`（`{{skip_reason}}`）
- **未决 / 下一棒唯一动作**：未决 `{{open_questions_or_none}}`；下一棒 `{{next_action}}`
[Sources] {{file_paths_commits_or_urls}}
[Evidence] {{commands_rg_outputs_and_file_line_facts}}
[Unverified] {{explicit_unverified_scope_or_none}}
```

### 2.4 知识沉淀回执（`distiller`，权限标识 `vault_distill`）

- **必填五段**：`[Source]`、`[Route]`、`[Outputs]`、`[Validation]`、`[NewMediaAlert]`。

```markdown
# 知识沉淀回执（≤20 行）
dispatch_id: {{dispatch_id}}
Base: {{branch}}@{{short_sha}} (clean)
Report: /tmp/{{dispatch_id}}.report.md
- **验证（已跑 / 未跑或跳过）**：已跑 `{{verify_cmd}}`（退出码 `0`）；未跑/跳过 `{{skipped_scope}}`（`{{skip_reason}}`）
[Source] {{source_file_or_url_and_length}}
[Route] {{matched_skill_and_script}}
[Outputs] {{exact_output_paths_in_vault}}
[Validation] {{l1_gate_and_index_rebuild_result}}
[NewMediaAlert] {{new_media_skill_proposal_or_none}}
```

### 2.5 分支 / Worktree 操作简报（Branch & Worktree Operation Brief）

适用于分支同步（Sync）、合入（Merge）、变基（Rebase）、切分支（Checkout/Worktree）、冲突解决与原子回滚等操作：

```markdown
# 分支 / Worktree 操作简报（≤20 行）
dispatch_id: {{dispatch_id}}
Base: {{source_branch}}@{{base_short_sha}} (clean)
Target: {{target_branch}}@{{head_short_sha}} (clean)
Range: {{base_short_sha}}..{{head_short_sha}}
Operation: {{operation_type}} # sync | merge | rebase | checkout | worktree | conflict-resolve | rollback
Report: /tmp/{{dispatch_id}}.report.md
- **Conflicts/Files**：{{conflicts_resolved_and_key_files}}
- **验证（已跑 / 未跑或跳过）**：已跑 `{{gate_cmd}}`（退出码 `0`，`{{gate_summary}}`）；未跑/跳过 `{{skipped_scope}}`（`{{skip_reason}}`）
- **Remote/HITL（人在回路）**：未执行 `git push`（{{remote_status_and_hitl_note}}）
- **未决 / 下一棒唯一动作**：未决 `{{blockers_or_none}}`；下一棒 `{{next_action}}`
```

---

## 3. 主控多 Agent 聚合汇总规范（Lead Swarm Aggregation）

主控（`lead`）汇总多 Agent / 多 Worker 并行或分批结果时，**严禁粘贴子代理原始终端输出或大段日志**，须严格按以下三段输出：

```markdown
[结论与当前态] {{overall_status_and_current_baseline}}
[切片证据表]
| 票据 / Agent | 角色 / 来源 | 裁决 / 状态 | 基线 / Head SHA | 核心证据摘要（1 句） | 详细报告指针 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `{{ticket_id}}` | `{{role_or_agent}}` | `{{status_or_verdict}}` | `{{branch}}@{{short_sha}}` | {{concise_evidence}} | `{{archived_report_path}}` |
[待拍板项] {{pending_decisions_blockers_or_none}}
```
