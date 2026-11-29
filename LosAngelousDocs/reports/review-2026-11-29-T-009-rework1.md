## Review Agent 评审报告 — T-009 返工 1（G3 复审）

<!-- report-meta
role: review
gate: G3
cr: CR-001
task: T-009
status: 有条件通过
action: 首轮 P1（作品码 base64url 补位）与 3 项 P2 均经独立探针复现通过；40/40 多长度 round-trip、空 id 回写稳定、非 Object 入参失败信封、§4.3 与实现一致；仅余 3 项 P3（04-tasks 状态表/卡不一致、Steward 基线未同步、写入失败时 doc.id 已提前回写）
commit: 工作区未提交
auth_level: A1c
auth_action: 批准单分支批次 commit（T-004/T-009/T-016 代码 + 文档；工作区当前未提交）
auth_policy: 06-authorization §1.1 A1c（Review 在 G3 后批准）
auth_evidence: D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-009-rework1.md
auth_scope: scripts/persistence/codec.gd、save_manager.gd、progress.gd；scripts/services/share_service.gd、local_share_service.gd；scripts/core/circuit_graph.gd、wire.gd；scripts/editor/component_view.gd、palette.gd；scenes/editor/component_view.tscn、palette.tscn；tests/cases/persistence_test.gd、core_model_test.gd、component_view_test.gd；LosAngelousDocs/03-design.md、04-tasks.md、05-decisions.md、CHANGELOG.md、reports/dev-*.md、reports/review-*.md
auth_expires: 随 CR 结束
auth_key: CR-001:T-004-T-009-T-016:commit:A1c
-->

- 工作日志：LOG-20261129-151615（已追加）
- 范围：T-009 返工 1（工作区未提交，HEAD=`4a96c35`，`rev-list --count` = 2）；代码 3 文件 + 文档 3 文件
- 评审类型：变更复审（G3 第 2 轮）
- 来源 CR：CR-001（已确认；G1 于 2026-11-29 用户确认）
- G1 / DoR：通过（前置 T-002 DONE；返工授权 A1w）
- 结论：**有条件通过**
- 一句话理由：首轮 P1 与 3 项 P2 全部修复且经独立复现成立（40/40 多长度作品码、空 id 二次保存仅 1 条、7 类非 Object 入参无 SCRIPT ERROR、§4.3 签名/键名与实现一致），全量 7/792/0 与冒烟通过；仅余 3 项 P3 文档/副作用问题，均不阻塞 commit。

## 评审基线

- 范围（本批复审对象）：
  - `scripts/persistence/codec.gd`（sha256 `9f250529…`，mtime 14:53:05）
  - `scripts/persistence/save_manager.gd`（`8d1a3358…`，14:53:07）
  - `tests/cases/persistence_test.gd`（`40e5de0c…`，14:53:26）
  - `LosAngelousDocs/03-design.md`（14:53:55）、`CHANGELOG.md`（14:54:02）、`04-tasks.md`（15:09:01，评审期间被并发更新）
- 明确不在范围：
  - T-004 代码/测试（mtime 14:33–14:35）、T-016 代码/测试（14:32–14:34）——返工未再改动，沿用首轮通过结论。
  - `01-requirements.md`（14:45）、`05-decisions.md`（14:45）、`02-architecture.md`（14:23）、`assets/mockups/*`（14:43–14:47）——早于返工，属 Doc/Steward/用户侧变更，不纳入本轮 AC 判定。
  - `STATUS.md`（14:31，未改）、`AUTHORIZATIONS.md`（15:08，内容为用户授权 LosSKILL 路径，非 Dev）、`WORKLOG.md`（14:55，Dev 交付日志）。
  - T-010 UI 接入、T-011 真机、UAT 视觉/重启手工走查。
- 影响面与回归范围：Persistence（codec/save_manager）、Services（仅文档对齐）、持久化测试；无工程配置、无数据迁移、无网络。
- 文档树：`check-docs.sh LosAngelousDocs` → EXIT=0（0 ERROR/0 WARN）；`--gate g3` → EXIT=0。
- 必须满足的契约：03-design §4.1 存档路径、§4.2 作品码格式、§4.3 分享接口、§2.3.8 只读访问；D-011/D-012。
- 越界核查：无新 commit、无暂存、未 push；`STATUS.md`/`AUTHORIZATIONS.md` 非 Dev 改动；T-004/T-016 代码未动。

## AC 判定

| AC | 判定 | 证据 |
|---|---|---|
| AC-004-1（存档 round-trip / 身份稳定） | **满足**（自动化；重启手工待 UAT） | `test_save_load_round_trip`（16）+ `test_empty_id_save_writes_back_and_is_stable`（13）；独立探针：首页生成 `c-1795936131-0163`，回写对象与文件、重载 id 一致、二次保存列表仍 1 条 |
| AC-004-2（作品码 100% 还原） | **满足** | `test_codec_round_trip_multiple_lengths`（247）；独立探针 40 例 `PADDING ok=40/40`，payload mod4 分布 `{0:12, 2:15, 3:13}`，逐例 `to_dict()` 全等；另 400 例边界扫描 0 失败 |
| AC-004-3（损坏码不崩溃、不污染） | **满足** | `test_codec_damaged_rejected`（12）+ 新增非法余数断言；独立探针 `ZW1-A-00000000` → `ok=false`、`作品码损坏或不完整：内容无法解码`，无崩溃 |
| AC-004-4（高版本拒绝） | **满足**（回归） | `test_high_schema_version_save_rejected`（6）、`test_codec_high_version_rejected`（7） |
| AC-004-5（ShareService 接口） | **满足**（接口；UI 接入待 T-010） | `test_local_share_service`（15）；§4.3 与 `share_service.gd:14,19,24`、`local_share_service.gd:17,21,26`、`save_manager.list()` 键逐项一致 |
| AC-004-6（名称/作者限制） | **满足**（回归；UI 提示待 T-010） | `test_name_and_author_limits`（15），拒绝时不写文件 |

## 验证执行

| 命令 / 动作 | 退出码 | 关键输出 |
|---|---|---|
| `"D:/SOFT/Godot/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --quit` | **0** | 仅版本行 |
| `… --headless --path . --script tests/run_tests.gd` | **0** | `用例文件：7，断言：792，失败：0` / `结果：全部通过`；新增用例真实执行：`test_codec_round_trip_multiple_lengths（247 断言）`、`test_empty_id_save_writes_back_and_is_stable（13）`、`test_non_object_inputs_return_failure_envelope（26）` |
| `check-docs.sh LosAngelousDocs` / `--gate g3` | **0 / 0** | 均 `OK（0 ERROR, 0 WARN）` |
| 独立探针 `review_probe_r2.gd`（项目外，179 项检查） | 0 | `PADDING ok=40/40 by_mod={ 2: 15, 0: 12, 3: 13 }`；`ILLEGAL_REMAINDER ok=false`；`EMPTY_ID … list=1`；`NONOBJ values=7 list=0`；`R2_PROBE checks=179 fails=0`；stderr/stdout `SCRIPT ERROR` 计数 **0** |
| 边界探针 `review_probe_r2_edge.gd`（400 例） | 0 | `EDGE … fails=0` |
| 失败路径探针 `review_probe_r2_failpath.gd` | 0 | `FAILPATH ok=false err=无法创建存档目录… doc_id=[c-1795936429-0140]`（P3-3 证据） |

回归测试：

| 受影响区域 | 执行的测试 / 验证 | 结果 |
|---|---|---|
| Persistence / Codec | `persistence_test` 15 用例 + 3 组独立探针 | 全 PASS；覆盖 mod4=0/2/3 与 mod4=1 拒绝 |
| Services / LocalShareService | `test_local_share_service` + 探针 fetch | 全 PASS；签名/键与 §4.3 一致 |
| Core 模型（T-016 未变） | `core_model_test`（13 用例） | 全 PASS |
| Editor 视觉（T-004 未变） | `component_view_test`（7 用例） | 全 PASS |
| 全量套件 | `run_tests.gd` | 7 文件 / 792 断言 / 0 失败 |

无法执行的验证及原因：
- 重启后手工走查（AC-004-1）、真机跨设备导入（AC-004-2）、T-010 UI 提示（AC-004-5/6）：headless 无持久进程/无 UI，待 UAT/T-010/T-011；相应 AC 已标「自动化满足」。

## 影响面覆盖

| 影响维度 | 是否覆盖 | 证据 / 缺口 |
|---|---|---|
| 模块 / 接口 | 是 | codec/save_manager 变更不影响 core/editor；§4.3 与三个实现文件签名/键一致 |
| 数据 / 配置 | 是 | 作品码格式未变（旧码仍可解）；存档 schema_version=1；无工程配置改动 |
| 测试 / 回归 | 是 | 15 用例 + 3 组独立探针 + 全量 792 断言 |
| 文档 | 基本是 | 03-design §1/§2.3.8/§4.3、04-tasks、CHANGELOG 已同步；04-tasks 状态表/卡不一致（P3-1），brain/overview 基线待 G2.5（P3-2） |
| 兼容 / 迁移 / 回滚 | 是 | 无迁移；回滚为还原 3 处代码 + 测试/文档；旧作品码兼容 |
| 并行冲突 | 是 | 返工只碰 T-009 文件；T-004/T-016 文件 mtime 未变 |

## NFR 检查

| 项 | 目标 | 结果 |
|---|---|---|
| 性能 | 编解码在 64KB 上限内可接受 | 满足：补位仅常数开销；未新增每帧逻辑 |
| 安全 | 白名单反序列化、save_id 限制、无网络 | 满足：守卫覆盖任意 Variant；路径校验未变 |
| 隐私 | 不上传 | 满足 |
| 兼容 | schema_version / 旧作品码 | 满足：格式未变，旧码可解 |
| 可观测 | 失败可定位 | 满足：非 Object 入参返回含「需要 CircuitGraph 文档」的 `error`，7 类值实测 0 SCRIPT ERROR |
| 成本 | 无新依赖 | 满足 |

## 维度结论

| # | 维度 | 结论 | 说明 |
|---|---|---|---|
| 1 | 需求覆盖 | 通过 | AC-004-1…6 均有自动化证据；UI/真机项如实留待后续 |
| 2 | 正确性 | 通过 | 补位余数 0/2/3 正确、余数 1 拒绝；id 回写；守卫正确 |
| 3 | 边界与错误处理 | 通过（有 1 项 P3） | 非法余数/非 Object/空 id 均正确处理；写入失败时 doc.id 已提前回写（P3-3） |
| 4 | 安全 | 已检查，未发现问题 | 路径穿越/非法 id 防护未变；解码先限长再处理 |
| 5 | 性能与资源 | 已检查，未发现问题 | 无无界增长、无泄漏 |
| 6 | 并发与一致性 | 已检查，未发现问题 | 单线程；原子写语义未变 |
| 7 | 可维护性 | 通过 | 注释说明修复原因；分层不变 |
| 8 | 测试有效性 | 通过 | 新用例断言数量与覆盖声明一致，含「覆盖 mod4=0/2/3」「不含 mod4=1」正向断言，非假绿 |
| 9 | 文档一致性 | 有问题（P3） | 03-design/CHANGELOG 与实现一致；04-tasks 状态表/卡不一致、brain/overview 基线过期（非阻塞） |
| 10 | 范围与风险 | 合规 | 未 commit/push；未改 T-004/T-016；无调试残留 |
| 11 | 用户注释保护 | 已检查，未发现问题 | 全仓库仅 `DOCS_CONTRACT.md:61` 规则文本，未被改 |
| 12 | 回归与影响面 | 已覆盖 | 见影响面表 |
| 13 | AC ↔ 验证追溯 | 通过 | 04-tasks 矩阵与实施证据一致（含多长度说明） |
| 14 | NFR 目标 | 已核对 | 见 NFR 表 |
| 15 | 文档树与契约 | 通过 | g3 门禁 0 ERROR；报告命名规范；契约未变更 |

## 缺陷清单（按严重度降序）

P0：0；P1：0；P2：0；P3：3。

### [P3] 04-tasks 任务总览与 T-009 任务卡状态不一致（DOING vs DONE）

- 位置：`LosAngelousDocs/04-tasks.md:23`（总览 `T-009 … **DOING**`，负责人 Review）与 `:148`（任务卡 `（状态：DONE）`）；同文件 `:10` 明确要求「本表与下方任务卡必须同步」
- 问题：同一时刻同一任务在两处状态矛盾。
- 触发条件：任何角色按 04-tasks 判断 T-009 状态（派单/总审/提交范围）。
- 影响：G4 或下一位 Agent 可能误判 T-009 是否仍返工；不影响代码与数据。
- 证据：上述两行；04-tasks mtime 15:09:01（评审期间被并发更新，非本返工代码）。
- 建议：Steward 在 G2.5/G3 接受后统一为 DONE（或将任务卡暂改为 DOING 直到接受）。
- 置信度：高。

### [P3] 返工后的验证基线与状态记录未同步（Steward G2.5 项）

- 位置：`LosAngelousDocs/00-overview.md:30`（`506 断言`）、`PROJECT_BRAIN.md:64`（`506 断言`）、`STATUS.md:7`（当前门禁仍「PG-2 待派发」）与 `:14`（进行中 T-004/T-009/T-016）；`WORKLOG.md` 无本轮返工的 G2.5 记录
- 问题：返工后套件为 7 文件 / 792 断言，文档仍写 506；STATUS 停留在派发前状态。
- 触发条件：后续 Agent/用户读取基线或门禁状态。
- 影响：读到过期基线；按流程 G4 会记 G2.5 缺失。不改变代码。
- 证据：本次跑测 `用例文件：7，断言：792`；文件 mtime 均为 14:23–14:31（早于 14:53 返工）。
- 建议：Steward 执行 G2.5：更新 792 断言、STATUS 与 04-tasks 状态，并补 `LOG-*` G2.5 行。
- 置信度：高。

### [P3] `save()` 在写入成功前就回写 `doc.id`，失败路径留下内存副作用

- 位置：`scripts/persistence/save_manager.gd:49-54`（生成 save_id 并立即 `doc.set("id", save_id)`、`data["id"]=save_id`），`:59-61` 之后才 `ensure_directory` 并可能失败
- 问题：写入/建目录失败时返回 `{ok:false}`，但传入文档的 `id` 已被改为生成的 save_id。
- 触发条件：空 id 文档保存到不可创建的目录（如 base_dir 父级是普通文件）或写入失败。
- 影响：调用方看到「保存失败」但对象已有 id；T-010 若在失败后展示 id 或据此判定「已保存」会出现提示不一致。不会写坏数据，重试语义仍正确。
- 证据：独立探针 `FAILPATH ok=false err=无法创建存档目录…（错误 20） doc_id=[c-1795936429-0140]`。
- 建议：先完成目录/写入（文件中用局部 `data["id"]`），仅在整次保存成功后回写 `doc.id`；或失败时还原。
- 置信度：高。

## 已检查且未发现问题的区域

- 补位：payload 未补位长度余数 0/2/3 正确补 `=`、余数 1 直接拒绝；40 例独立复现 40/40，另 400 例边界扫描 0 失败；解码顺序仍为 格式→长度→base64url→CRC→JSON→from_dict。
- 作品码分隔符：`body.rfind("-")` 取最后一个 `-` 作校验和分隔，payload 含 `-`/`_` 时不受影响（逻辑推演 + 400 例无回归）。
- 非 Object：`{}`、`[]`、`"x"`、`7`、`1.5`、`true`、`null` 在 `encode_doc` 与 `save` 均返回含 `ok/error` 的失败信封，`error` 非空，0 处 SCRIPT ERROR，且不产生存档。
- 空 id 身份：保存后 `graph.id` 与存档文件 `id` 一致；新实例重载后再保存沿用同一 id；原对象再保存不新增条目；索引与目录均 1 条。
- §4.3 契约：`publish(doc)` / `fetch(code)` / `list(query={})` 与实现签名一致；列表键 `{save_id,name,author,updated_at}` 与 `SaveManager.list()` 一致，T-010 按文档接入不会出现参数数量错误或读不到 `id`。
- 回归：T-004/T-016 文件未被本轮改动（mtime 早于 14:53），其测试随全量套件通过。
- 越界：无 commit/push/暂存；`STATUS.md` 未被 Dev 改；`AUTHORIZATIONS.md` 的改动为用户授权的 LosSKILL 路径，非 Dev。
- 用户注释：`LosAngelous:`/`LOS:` 仅 `DOCS_CONTRACT.md:61` 规则文本，0 处被改。

## 文档树检查

- `check-docs.sh LosAngelousDocs`：EXIT=0（0 ERROR / 0 WARN）。
- `--gate g3`：EXIT=0（0 ERROR / 0 WARN）。
- 契约变更：无（`DOCS_CONTRACT.md` 未改）。
- 报告命名：`dev-2026-11-29-T-009-rework1.md`、`review-2026-11-29-T-009-rework1.md` 符合 `reports/<角色>-<日期>-<范围>.md`。
- 单一事实来源：需求在 01、任务/矩阵在 04、决策全文在 05、接口在 03，未发现双写（04-tasks 状态不一致见 P3-1）。

## 文档同步检查

- `04-tasks.md`：T-009 关联需求已补 AC-004-4/6；完成证据含 792 断言；AC-004-2 矩阵写明 40 例覆盖 mod4=0/2/3（与实测一致）；**状态表/卡不一致（P3-1）**。
- `CHANGELOG.md`：三条修复条目与实现一致（补位、id 回写、非 Object 信封）。
- `03-design.md`：§4.3 与实现一致；§1 元件资源说明、§2.3.8 只读限制、§2.4 跨桥方向与 AC-002-8 一致。
- `STATUS.md` / `PROJECT_BRAIN.md` / `00-overview.md`：基线过期（P3-2，Steward 项）。

## 用户注释保护检查

- 扫描到 `LosAngelous:` / `LOS:` 注释：1 处（`LosAngelousDocs/DOCS_CONTRACT.md:61`，规则文本本身）。
- 被修改/删除/覆盖/重排：0 处。

## 残留风险

- 写入失败时 `doc.id` 已回写（P3-3）；建议 T-010 接入保存失败 UI 前修掉或明确忽略。
- `_generate_save_id`「unix 秒 + 毫秒 % 10000」同秒同毫秒理论撞 id 未改（首轮已列，非本轮项）。
- 索引损坏后首次 `save()` 只把新条目写回索引，目录中其他存档可能暂不出现在 `list()`（既有行为，非本轮引入；T-010 前可评估）。
- AC-004-1 手动重启、AC-004-2 真机跨设备、AC-004-5/6 UI 提示待 UAT/T-010/T-011。
- 本轮评审期间 `04-tasks.md`（15:09）与 `AUTHORIZATIONS.md`（15:08）被并发更新；代码与 03-design/CHANGELOG 哈希在评审期间稳定。

## 建议（非阻塞）

- [P3] Steward G2.5 同步 04-tasks 状态、STATUS、`PROJECT_BRAIN` §5 与 `00-overview` 基线到 792 断言，并补 G2.5 WORKLOG 行。
- [P3] `save_manager.save()` 将 `doc.id` 回写移到写入成功之后（或失败还原），并补「写入失败不改 id」用例。
- [P3] T-010 接入前用 §4.3 的 `publish(doc)`/`save_id` 直接对接，避免沿用旧签名。

## 授权记录

- 批准的 AUTH：**A1c**（单分支批次 commit，范围见 report-meta `auth_scope`；工作区未提交，commit hash 待提交后回填 `AUTH-*`）。依据：G3 结论为「有条件通过」，P3 不阻塞；代码与文档已在本次工作区实跑复核。
- 建议提交范围：
  - 代码/测试：`scripts/persistence/{codec,save_manager,progress}.gd`、`scripts/services/{share_service,local_share_service}.gd`、`scripts/core/{circuit_graph,wire}.gd`、`scripts/editor/{component_view,palette}.gd`、`scenes/editor/{component_view,palette}.tscn`、`tests/cases/{persistence_test,core_model_test,component_view_test}.gd`
  - 文档：`LosAngelousDocs/{03-design,04-tasks,05-decisions,CHANGELOG}.md`、`LosAngelousDocs/reports/dev-*.md`、`LosAngelousDocs/reports/review-*.md`
  - 待 Steward 同步后再纳入：`LosAngelousDocs/{STATUS,00-overview}.md`、`PROJECT_BRAIN.md`、`01-requirements.md`
  - 建议排除：`assets/mockups/*`（新增/修改的 mockup 未被任何文档引用，且不属本批次）
- 拒绝或升级的请求：无。A2（push/PR/合并）仍由 Steward；本次不批准 push。
- 本轮 G3 结论接受：未接受（Review 不得自批；由 Steward 或用户记 WORKLOG `gate=G3`，不写台账）。

## 上下文增量

- 评审范围：CR-001 / T-009 返工 1，工作区未提交。
- 发现的过期信息：
  - `PROJECT_BRAIN.md:64`、`00-overview.md:30` 仍写 506 断言（当前 792）。
  - `STATUS.md:7,14` 门禁/进行中任务停留在派发前。
  - `04-tasks.md:23` 与 `:148` T-009 状态不一致。
  - `04-tasks.md` 在评审期间（15:09）被并发修改，`AUTHORIZATIONS.md`（15:08）记录用户对 LosSKILL 路径的授权。
  - `assets/mockups/` 新增两张未被引用的图片（`mockup-editor-bridge-fixed.png`、`mockup-editor-interactive.png`），与 DOCS_CONTRACT「assets 仅被引用文件」不符；属 Doc/用户侧，未入 A1c 建议范围。
- review-index 更新：是（Persistence/Services 行补记返工 1 闭环与「失败路径内存副作用」检查点）。

## 下一步交接

- 有条件通过 → **Meta Agent**（G4 前先由 Steward 完成 G2.5 文档同步）

【项目路径】D:/PROJECT/LosandZaiye
【本次范围】T-009 返工 1（CR-001 / R-004）；工作区未提交（基线 `4a96c35`）
【已有材料】review：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/review-2026-11-29-T-009-rework1.md；dev：D:/PROJECT/LosandZaiye/LosAngelousDocs/reports/dev-2026-11-29-T-009-rework1.md；首轮：reports/review-2026-11-29-T-004-T-009-T-016.md
【结论摘要】P0=0、P1=0、P2=0、P3=3；冒烟 EXIT=0、全量 7 文件/792 断言/0 失败；独立探针 179 项 0 失败（40/40 多长度作品码）
【待办】Steward G2.5：同步 04-tasks 状态、STATUS、PROJECT_BRAIN §5/00-overview 基线到 792，补 G2.5 WORKLOG；A1c 已由 Review 批准，commit 后回填 AUTH-*
【文档位置】D:/PROJECT/LosandZaiye/LosAngelousDocs（03-design §4.2/§4.3；04-tasks T-009；05-decisions D-011/D-012）

结论：有条件通过
