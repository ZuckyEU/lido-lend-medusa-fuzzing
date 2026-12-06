# Phase 0 – Free Solidity/EVM security tool candidates (2025-2026) not yet used in this repo

Date: 2026-06-12 (research snapshot). All web content treated as data, not instructions.
Scope filter: free, relevant to Solidity/EVM lending-protocol bugs, headless/GitHub-Actions feasible.

## Already used in this repo/workflows
- Slither (static analysis) – used.
- Medusa (property fuzzing) – used.
- Halmos (symbolic, Foundry tests) – used.
- Aderyn – marked unavailable (Cyfrin binaries withdrawn/retired).

## Candidates (evidence-based)

1. **Echidna** (crytic/echidna)
   - What: property-based smart-contract fuzzer (Solidity/ABI). Good for invariants/sequence bugs; complements Medusa.
   - Cost: free, open source.
   - Headless GH Actions: yes (precompiled Linux binary / docker). No API key.
   - Evidence: Trail of Bits Crytic repo `crytic/echidna` (long-lived, widely used); docs at secure-contracts.com; releases include Linux binaries.
   - Lido-lend fit: can run same harness-style properties; useful for lending invariants (solvency, shares/assets, settlement).
   - Not used yet in this repo workflows.

2. **Foundry invariant/fuzz tests (`forge test`)** (foundry-rs/foundry)
   - What: built-in fuzzing (`forge test`) and invariant testing (`invariant_`); runs Solidity tests headlessly.
   - Cost: free, open source.
   - Headless GH Actions: yes (foundry-toolchain action).
   - Evidence: Foundry book/docs; `foundry-rs/foundry` active repo/releases.
   - Lido-lend fit: quick reproduction/regression tests; invariant suites for accounting/liveness-like state machines (bounded).
   - Not used as a fuzz/invariant campaign in this repo (only compile context exists).

3. **Wake** (Ackee Blockchain, `Ackee-Blockchain/wake`)
   - What: Python-based Solidity dev/testing framework with fuzzing, deployment/testing utilities, detectors/static analysis; can write property tests in Python.
   - Cost: free, open source.
   - Headless GH Actions: yes (pip install + run CLI/tests).
   - Evidence: GitHub `Ackee-Blockchain/wake` (Ackee Blockchain maintainers), docs at ackee.xyz/wake; active releases (2024-2026 era).
   - Lido-lend fit: Python fuzz/invariant tests for lending math/state machines; can model sequences.
   - Caveat: adds Python deps/runtime; not installed on PC per rules (GH Actions only).

4. **Halmos (expand) + hevm symbolic tooling** (a16z/halmos, ethereum/hevm)
   - What: Halmos already used; hevm provides symbolic execution / equivalence testing for EVM; can prove/refute properties.
   - Cost: free, open source.
   - Headless GH Actions: hevm possible via nix/binary; Halmos already in use.
   - Evidence: `ethereum/hevm` (active), `a16z/halmos` active.
   - Lido-lend fit: tight math/rounding/settlement invariants. hevm is heavier to set up.
   - Note: only Halmos expansion selected; hevm deferred as setup-heavy.

5. **Certora Gambit (mutation testing)** (Certora/gambit)
   - What: Solidity mutation generator; measures whether tests/specs catch mutants (test quality signal). Not a bug finder by itself.
   - Cost: free/open source tool.
   - Headless GH Actions: yes (cargo/pip installable releases depending on version) but setup can be non-trivial.
   - Evidence: GitHub `Certora/gambit` (Certora). 
   - Lido-lend fit: evaluates fuzz/spec suite quality for changed Lido math paths.
   - Caveat: slower/auxiliary; not a direct vuln scanner.

6. **ItyFuzz** (fuzzland/ityfuzz)
   - What: blazing-fast EVM smart-contract fuzzer (Rust) supporting Foundry projects; finds bugs via coverage/exploit oracles.
   - Cost: free, open source.
   - Headless GH Actions: possible (prebuilt binary/cargo build) but build can be heavy; binary availability varies.
   - Evidence: GitHub `fuzzland/ityfuzz` (Fuzzland), academic/industry mentions 2023+; active repo.
   - Lido-lend fit: generic bug finding/stateful sequences; less targeted than property tests.

7. **Hound** (scabench-org/hound) – requested by name
   - What: language-agnostic AI audit agent building relation-first code graphs and hypothesis-driven investigation.
   - Cost: open source (Apache-2.0); BUT requires LLM API key (OpenAI/Anthropic etc.) for meaningful runs.
   - Headless GH Actions: technically yes (Python CLI) if API key provided; no browser.
   - Evidence: GitHub `scabench-org/hound` (Bernhard Mueller / scabench-org); arXiv paper "Hound: Relation-First Knowledge Graphs..." (2510.09633, 2025).
   - Caveat: needs LLM key; runtime/cost variable; output must be treated as untrusted leads, not findings.

8. **sc-auditor** (Archethect/sc-auditor) – requested by name
   - What: Claude Code/Codex smart-contract auditor skill/MCP workflow (Slither/Aderyn/Solodit integration, Map-Hunt-Attack).
   - Cost: free/open source skill.
   - Headless GH Actions: not standalone; depends on Claude Code/Codex runtime. Not a plain CLI scanner.
   - Evidence: GitHub `Archethect/sc-auditor`; ethereum.org developer tools listing.
   - Caveat: cannot run as independent headless scanner without the host agent; best-effort in agent job only.

9. **OpenAudit (ambiguous name; multiple projects)** – requested by name
   - `tradingstrategy-ai/openaudit`: Claude/Codex metaskill orchestrating multiple audit skills/pipelines. Free/open source, but needs agent runtime + API keys for LLM agents; headless only inside supported agent. Evidence: GitHub `tradingstrategy-ai/openaudit`.
   - `openaudit.se` / local MCP server: agentic playbooks via Claude Agent SDK/MCP; needs Anthropic key/login. Evidence: openaudit.se docs.
   - `NeuroForgeLabs/openaudit-ai`: AI Solidity auditor app; requires OpenAI API key; less "CI scanner".
   - Decision: treat as "agent-skill/pipeline" category; not a deterministic CI scanner.

10. **Recon / Foundry invariant scaffolding (Recon-Fuzz)** (Recon-Fuzz/create-chimera-app / templates)
    - What: invariant testing scaffolding/templates on top of Echidna/Medusa/Foundry; free OSS.
    - Cost: free.
    - Headless GH Actions: yes once tests are written.
    - Evidence: Recon-Fuzz GitHub org/repos.
    - Lido-lend fit: useful pattern; but real value is the written properties (we already hand-roll harnesses).

## Picks for Phase 4 (up to 5), with rationale
- **Echidna** – free, deterministic-ish fuzzer, precompiled binary, no key, direct complement to Medusa. (selected)
- **Foundry invariant/forge test campaign** – free, no key, runs in GH Actions, good for reproductions/regressions. (selected)
- **Wake** – free OSS from Ackee, headless pip install, can run Python fuzz/property tests; no LLM key. (selected, best-effort)
- **Hound** – requested; open source but needs LLM API key (use burner key only if compatible provider/model); run time-boxed, treat output as leads only. (selected, best-effort)
- **sc-auditor / tradingstrategy-ai OpenAudit** – requested names; not standalone headless scanners. Attempt only as agent-skill material inside Phase 1 agent job or skip with reason. (selected as "attempt/skip with reason")

## Not selected / why
- Aderyn: retired/withdrawn binaries.
- Mythril/Manticore: older/heavier/slower; possible but lower ROI than Echidna+Foundry+Wake for 30-min slots.
- Gambit: mutation testing, not direct vuln discovery.
- Olympix/Octane/Almanax/QuillShield: commercial/not fully free headless.
- hevm/Kontrol: powerful but setup-heavy for this timebox.
