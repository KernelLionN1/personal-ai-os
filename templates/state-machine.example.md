---
title: "{{entity_name}} 状态机说明（State Machine）"
template_id: doc.state-machine
template_version: 1
model_mode: "{{model_mode}}"
source_commit: "{{source_commit}}"
updated: "{{updated}}"
status: draft
owner: "{{owner}}"
---

# {{entity_name}} 状态机说明（State Machine）

> **摘要（Summary）**：{{one_line_summary}}
> **口径说明**：本文件为公开脱敏示例，依据模板索引 `capabilities/templates/registry.yaml`（`doc.state-machine`）及公用契约片段编写；当前模式为 `{{model_mode}}`（`as_is` 现状实证 / `to_be` 目标态设计），代码基线 `{{source_commit}}`。正式文档发布前须清零所有 `{{...}}` 占位符，由 `doc_drift_probe` 自动校验 `template_id` 合法性与未解析占位符。

## 1. 状态总览（State Inventory）

| 状态 ID | 中文名称 | 语义定义 | 是否终态 | 实现状态 | 源码证据（`commit:path:line`） |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `S_INIT` | 初始态 | {{init_desc}} | 否 | `[已实现]` | `{{source_commit}}:{{code_path}}:{{line_init}}` |
| `S_RUNNING` | 执行中 | {{running_desc}} | 否 | `[已实现]` | `{{source_commit}}:{{code_path}}:{{line_running}}` |
| `S_DONE` | 已完成 | {{done_desc}} | 是 | `[已实现]` | `{{source_commit}}:{{code_path}}:{{line_done}}` |
| `S_FAILED` | 已失败 | {{failed_desc}} | 是 / 可重试 | `[已实现]` | `{{source_commit}}:{{code_path}}:{{line_failed}}` |

## 2. 状态流转图（State Transition Diagram）

```mermaid
stateDiagram-v2
    [*] --> S_INIT: 创建实体
    S_INIT --> S_RUNNING: [触发] 启动执行
    S_RUNNING --> S_DONE: [OK] 校验通过
    S_RUNNING --> S_FAILED: [ERR] 异常或超时
    S_FAILED --> S_RUNNING: [RETRY] 显式重试
    S_DONE --> [*]
```

## 3. 迁移矩阵与守卫条件（Transitions & Guard Conditions）

| 源状态 | 目标状态 | 触发事件（Event） | 守卫条件（Guard Condition） | 副作用与幂等性（Side Effect & Idempotency） | 实现状态 |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `S_INIT` | `S_RUNNING` | `start` | {{guard_start}} | {{effect_start}} | `[已实现]` |
| `S_RUNNING` | `S_DONE` | `complete` | {{guard_complete}} | {{effect_complete}} | `[已实现]` |
| `S_RUNNING` | `S_FAILED` | `fail` / `timeout` | {{guard_fail}} | {{effect_fail}} | `[已实现]` |
| `S_FAILED` | `S_RUNNING` | `retry` | {{guard_retry}} | {{effect_retry}} | `[部分实现]` |

## 4. 异常契约与非法迁移拒绝（Error Contracts & Invalid Transitions）

- **非法迁移**：{{invalid_transition_behavior}}（例如已进入终态 `S_DONE` 后拒绝再次迁移并返回明确错误码）。
- **并发与幂等（Concurrency & Idempotency）**：{{concurrency_contract}}。
- **超时与回滚（Timeout & Rollback）**：{{timeout_contract}}。

## 5. 验证证据与未覆盖项（Verification & Gaps）

- **已验证（Verified）**：`{{verify_command}}`（退出码 `{{exit_code}}`，关键输出：`{{verify_summary}}`）。
- **未验证项（Unverified）**：{{unverified_items}}。
