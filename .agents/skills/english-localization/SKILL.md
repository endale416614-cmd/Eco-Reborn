---
name: english-localization
description: Use for English translations, exact source cells, terminology, encoding, table builds or English patch verification.
---

# Localize the current slice

1. Read [review conventions](../../../offline/translations/REVIEW_CONVENTIONS.md) and [translation workflow](../../../offline/translations/README.md). Scope to the current slice's missing labels/lines. Use authorized local text and exact cell IDs/source version, not recollection or generated canon. If unavailable, list the needed source cell or dialogue reference. Never fetch/copy proprietary archives or reconstruct missing dialogue.
2. Keep names consistent with glossary, source meaning, CP932, control codes/placeholder count and order, meaningful line breaks, commands, paths and numeric/config fields. Distinguish original text, working English and new solo feedback. Ambiguous/assembled fragments stay draft/pending until evidence resolves them.
3. Reuse Translation-Catalog.py check and reviewed-batch flow; only reviewed, SHA-pinned inputs may enter the build. Do not bulk retranslate or manually edit client binaries. Run the targeted Python translation tests (see [regression-testing](../regression-testing/SKILL.md)); use synthetic fixtures when the authorized catalog is absent.
4. Source table export/build using the actual client, installation and rendered validation remain **[BLOCKED ON PHASE 0A]** and separate user approval per [AGENTS](../../../AGENTS.md#hard-boundaries). Reuse the source-archive hash checks and staged builder / Install-English.ps1 backup-and-rollback path. Do not regenerate executable trust or alter integrity isolation to install text.
5. For approved native acceptance, check actual glyphs, truncation, layout, displayed values and unchanged original gameplay; confirm rollback. Report untranslatable embedded/baked text as limits.

Done when exact source references, token/encoding checks and batch hashes pass; use source-reviewed, built, installed or rendered status accurately in PROGRESS. Native validation not run is not a finished English UI.
