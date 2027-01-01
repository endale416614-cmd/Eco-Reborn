---
name: protocol-evidence
description: Use for packet/opcode changes, native client events, rendering or HUD behavior.
---

# Protocol evidence

1. Pin the relevant client build, service role, direction and single action. Read [design](../../../DESIGN.md), relevant section of [client checklist](../../../docs/PHASE-0A-CHECKLIST.md), current `offline/src/protocol.rs` / `map.rs` tests, and the relevant [debug tool](../../../offline/tools/debug/README.md) command. Read only the needed branch; never fetch a proprietary client or protected data.
2. Record evidence class: existing tested bytes, authorized reference (version/commit and file), synthetic fixture, approved actual client's observed reaction, or unknown. Community opcode names are leads, not confirmation of field widths/order or behavior for 2017. Distinguish domain behavior from packet serialization. Preserve prior proven response sequence and bounds; no speculative opcodes/layouts, crypto changes or bypasses.
3. Before changing a handler, specify one failing regression with the expected request/result and unchanged neighboring behavior. Wire only evidence-supported fields; unknown values stay TODO/blocked rather than synthesized. Use actor and ownership checks already present. If evidence is missing, test the isolated domain action without changing emitted packet bytes.
4. Run the relevant existing source test and loopback scenario (see [regression-testing](../regression-testing/SKILL.md)). Test malformed input or canceled event if relevant, including return to player control. Real-client rendering is separate, **[BLOCKED ON PHASE 0A]** until [AGENTS approval gates](../../../AGENTS.md#hard-boundaries) pass.
5. With separate approved native action only, use the existing private opt-in trace/debug flow. Report only sanitized opcode/role, stage, result and observed reaction; never upload raw traces, credentials, saves or client packets. Keep tracing off outside the approved check.

Done when the exact supported request/response and domain outcome pass regression, every changed field has stated evidence, and PROGRESS distinguishes source/synthetic success from observed native behavior. If blocked, name the one missing native observation and keep the gate closed.
