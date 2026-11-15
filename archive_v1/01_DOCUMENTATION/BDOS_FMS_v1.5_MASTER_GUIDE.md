# BDOS File Management System v1.6.0

| Field | Value |
|---|---|
| Version | v1.6.0 (one-command installer; zone structure unchanged from v1.5.1) |
| Status | Design complete, pending user approval |
| Supersedes | v1.5 initial draft (same working file; no separate archive — v1.5 was never approved/released, so this is a continuation, not a supersession event) |
| Changed in this pass | Agent-output routing clarified; archive-exemption rationale for `750_VAULT`/`800_INBOX` added; document versioning/supersession rule added; `900_ARCHIVE/06_SYSTEM_DOCUMENTS` added for retired system docs; filing-boundary rules added for `100_BUSINESS` vs. `600_FINANCE` and `700_REFERENCE` vs. `750_VAULT`; macOS-level setup (folder redirects, backup/encryption) scoped out explicitly. **v1.6.0 (2026-11-15):** project folders are bare by default, with the standard subfolders optional (`--scaffold`); installer defaults to `~/BDOS`, recreates projects from `BDOS_PROJECTS.txt`, and writes `AGENTS.md` and the naming rules into the root |

## Purpose

BDOS is a predictable home for personal records, business operations, active projects, content, reusable assets, knowledge and AI-agent work. It is designed to be clean from day one after a fresh macOS installation while retaining a safe path to bring over selected material from DDOS.

## Core principles

1. One home for each file. Do not keep active duplicates across zones.
2. `800_INBOX` is the only intentionally unsorted area.
3. Active work stays in its zone; completed work moves to `900_ARCHIVE`.
4. Software repositories live inside a project's `04_DEVELOPMENT` folder and remain Git-managed.
5. AI agents may inspect and draft, but must not delete, overwrite, send, publish, or migrate without explicit approval.
6. A migration is a reviewed operation, never a blind reorganisation.

## Filing boundaries between adjacent zones

Two zone pairs look similar enough on their subfolder names alone that the same document could plausibly go in either one. These rules exist to stop that — if a document doesn't clearly fit the rule, it's a sign the rule itself needs revisiting, not that either zone will do.

**`100_BUSINESS` vs. `600_FINANCE`.** `100_BUSINESS` holds what the business *is* and the standing rules it runs under: legal structure, accounting policy and setup, banking relationships, contracts, brand. `600_FINANCE` holds the actual money moving through it: budgets, invoices, receipts, and each year's tax filing packet. Concretely: your accountant's contact info, your entity's tax elections, and your chart of accounts are `100_BUSINESS/02_TAX_ACCOUNTING`; the literal filed return and its supporting receipts for 2026 are `600_FINANCE/05_TAX_YEAR/2026`. A budget *spreadsheet with live numbers* is `600_FINANCE/02_BUSINESS_BUDGET`; a document about budgeting *process or policy* is `100_BUSINESS/06_OPERATIONS`.

**`700_REFERENCE` vs. `750_VAULT`.** `700_REFERENCE` holds material that came from outside you and that you could, in principle, re-find or re-derive elsewhere — courses, articles, saved research, tool documentation. `750_VAULT` holds material that only exists because you produced it — your decisions, your ideas, your own notes and synthesis, your playbooks, your contacts. A saved course PDF or article is `700_REFERENCE/01_LEARNING`; the notes and takeaways you wrote while going through it are `750_VAULT/03_NOTES`. If you lost the item and the internet still has it, it belongs in `700_REFERENCE`; if losing it means it's gone for good, it belongs in `750_VAULT`.

## Canonical root structure

```text
BDOS/
├── 000_SYSTEM       # System governance, templates, backups, changelog
├── 001_PERSONAL     # Private records and life administration
├── 100_BUSINESS     # Business operations, clients, legal and brand
├── 200_PROJECTS     # Active projects and their repositories
├── 300_CONTENT      # Channels and content-production pipeline
├── 400_ASSETS       # Reusable brand, media, fonts, licences, templates
├── 500_AGENTS       # AI rules, prompts, workflows and agent outputs
├── 600_FINANCE      # Budgets, invoices, receipts and tax material
├── 700_REFERENCE    # Learning, technology, research and reference material
├── 750_VAULT        # Decisions, ideas, notes, playbooks and reusable knowledge
├── 800_INBOX        # Items waiting to be sorted or decided
└── 900_ARCHIVE      # Completed, legacy and migration archives
```

## Standard subfolders

### 000_SYSTEM

```text
01_README/  02_FOLDER_STRUCTURE/  03_NAMING_RULES/  04_SOPS/
05_TEMPLATES/  06_AUTOMATIONS/  07_BACKUPS/  08_SECURITY_PRIVACY/  09_CHANGELOG/
```

### 001_PERSONAL

```text
01_ID_AND_LEGAL/  02_HEALTH/  03_HOME/  04_VEHICLE/  05_EDUCATION/
06_TRAVEL/  07_PERSONAL_FINANCE/  99_ARCHIVE/
```

### 100_BUSINESS

```text
01_COMPANY_LEGAL/  02_TAX_ACCOUNTING/  03_BANKING_INSURANCE/  04_CLIENTS/
05_CONTRACTS/  06_OPERATIONS/  07_BRAND/  99_ARCHIVE/
```

### 200_PROJECTS

Every active project uses a three-digit ID (201-299) and an uppercase descriptive name, such as `201_FINLYFLOW` or `202_THE_HAIR_CODE`. Numbers are assigned in order and never reused.

A project folder has **no required subfolders**: it is created bare and organised freely inside. The list of projects lives in `03_SCRIPTS/BDOS_PROJECTS.txt` in the BDOS FMS project; the installer recreates every folder listed there, `--new-project "Name"` adds the next one, and `--save-projects` records folders made by hand.

The layout below is an optional starting point, created only when a project is added with `--scaffold`:

```text
20X_PROJECT_NAME/
├── 00_PROJECT_CONTROL/  # README, current status, roadmap, decisions
├── 01_STRATEGY/
├── 02_RESEARCH/
├── 03_DESIGN/
├── 04_DEVELOPMENT/      # Git repositories
├── 05_CONTENT/
├── 06_MARKETING/
├── 07_LEGAL_FINANCE/
├── 08_DELIVERABLES/
└── 99_ARCHIVE/
```

### 300_CONTENT

```text
01_CHANNELS/  02_CONTENT_PIPELINE/{IDEAS,RESEARCH,SCRIPTS,PRODUCTION,PUBLISHED,PERFORMANCE}/  99_ARCHIVE/
```

### 400_ASSETS

```text
01_BRAND_ASSETS/  02_IMAGES/  03_VIDEO/  04_AUDIO/  05_FONTS/  06_TEMPLATES/  07_LICENSES/  99_ARCHIVE/
```

### 500_AGENTS

```text
00_AGENT_RULES/  01_PROMPTS/  02_WORKFLOWS/  03_AGENT_OUTPUTS/  04_TOOL_CONFIGS/  05_MEMORY_AND_CONTEXT/  99_ARCHIVE/
```

Agent-output routing has three cases:

1. **Unclassified work product** (drafts, research, reports, code, analysis with no clear home) → `800_INBOX/02_FROM_AGENTS`. This is the default.
2. **Agent-system artifacts** (run logs, generated prompts, workflow exports, evaluation results — about the agent system itself, not a specific task's output) → `500_AGENTS/03_AGENT_OUTPUTS`.
3. **Project-specific deliverables where the destination is explicitly known** (e.g. the user says "put this in FinlyFlow's deliverables folder") → directly into the relevant project's `08_DELIVERABLES` or other named subfolder. Skip the inbox entirely; do not stage a known destination through `800_INBOX` first.

### 600_FINANCE, 700_REFERENCE, 750_VAULT, 800_INBOX and 900_ARCHIVE

```text
600_FINANCE: 01_PERSONAL_BUDGET/ 02_BUSINESS_BUDGET/ 03_INVOICES/ 04_RECEIPTS/ 05_TAX_YEAR/{YYYY}/ 99_ARCHIVE/
700_REFERENCE: 01_LEARNING/ 02_TECHNOLOGY/ 03_BUSINESS/ 04_DESIGN/ 05_MARKET_RESEARCH/ 06_DOCUMENTATION/ 99_ARCHIVE/
750_VAULT: 01_DECISIONS/ 02_IDEAS/ 03_NOTES/ 04_CONTACTS/ 05_PLAYBOOKS/ 06_REUSABLE_RESOURCES/
800_INBOX: 01_TO_SORT/ 02_FROM_AGENTS/ 03_FROM_DOWNLOADS/ 04_NEEDS_DECISION/
900_ARCHIVE: 01_COMPLETED_PROJECTS/ 02_OLD_BUSINESS/ 03_OLD_PERSONAL/ 04_OLD_CONTENT/ 05_MIGRATIONS/ 06_SYSTEM_DOCUMENTS/ 99_DO_NOT_DELETE/
```

`06_SYSTEM_DOCUMENTS` holds superseded versions of BDOS system documents (master guide, policies, templates) — kept separate from `05_MIGRATIONS`, which is reserved for DDOS→BDOS migration archives only.

`750_VAULT` and `800_INBOX` intentionally have no `99_ARCHIVE`. Vault content is durable knowledge that stays live rather than aging out; superseded items are marked or deleted at the user's discretion, not archived in place. Inbox content has no archive state at all — every item is sorted out to an authoritative destination (which may itself be `900_ARCHIVE`), never left or filed in the inbox.

## Naming standard

Use: `YYYY-MM-DD_subject_optional-version.ext`

Examples:

```text
2026-08-08_BDOS_FMS_MASTER_GUIDE_v1.5.md
2026-08-08_finlyflow-homepage-wireframe_v02.fig
2026-08_Receipt_Adobe.pdf
```

Use leading-zero folder numbers, uppercase snake case for permanent system folders and project folders, and clear human-readable filenames. Do not use `final-final`, `new`, or unlabelled copies.

### Superseding a versioned document

BDOS documents are not git-managed, so a version suffix (`_v1.5`) is the only history a file carries. When a document is superseded:

1. Move the outdated version to `900_ARCHIVE/06_SYSTEM_DOCUMENTS` (or the zone's own `99_ARCHIVE` if the document lives inside a project or business zone), unchanged.
2. Never overwrite a versioned file in place. Save the new version under its own incremented, dated filename first (e.g. `2026-08-10_BDOS_FMS_MASTER_GUIDE_v1.5.1.md`), confirm it is correct, then archive the old one.
3. Only one version of a document may exist as the "live" copy in its working folder at a time. If two versions are both present, the higher version number is authoritative and the lower one should already be archived.
4. This rule takes effect once a document has been explicitly approved as the current baseline. Iterating on an unapproved draft in place (as with this repair pass on the still-unapproved v1.5 master guide) does not require archiving each intermediate edit.
5. Once implementation begins (scripts are built in `03_SCRIPTS`), put the BDOS FMS project itself under Git so document history is tracked natively and filename version suffixes become a secondary, human-readable label rather than the only record.

## Daily operating workflow

1. Save uncertain downloads and agent results to `800_INBOX`.
2. Sort them into one authoritative destination at least weekly.
3. Put project decisions in `00_PROJECT_CONTROL` or `750_VAULT/01_DECISIONS`.
4. Archive completed work rather than deleting it.
5. Keep credentials in a password manager, never in BDOS documents or repositories.

## Implementation boundary

BDOS v1.5 is a new clean root. Legacy DDOS material is introduced only through the reviewed migration workflow in the accompanying safety policy.

The installer creates the BDOS folder tree (zones, standard subfolders and the listed project folders) plus a few write-once reference files: the root `README.md` and `AGENTS.md`, `500_AGENTS/00_AGENT_RULES/AGENTS.md`, `000_SYSTEM/02_FOLDER_STRUCTURE/CANONICAL_STRUCTURE.md`, `000_SYSTEM/03_NAMING_RULES/NAMING_RULES.md` and a run log in `000_SYSTEM/09_CHANGELOG`. It never puts files into project folders and never restores content. The following are explicitly out of scope for BDOS FMS and are left to be handled separately, by the user, on the Mac itself:

- Repointing macOS's own Desktop, Downloads, or Documents folder locations.
- Deciding how or when existing files move into BDOS (that's the migration tool's job, not the installer's).
- Backup configuration (Time Machine or equivalent) and disk/file encryption (FileVault or equivalent). BDOS defines where private and financial records live; it does not configure how the disk protects them. Before storing personal, financial, or legal records in `001_PERSONAL` or `600_FINANCE`, confirm the Mac's own backup and encryption settings meet your needs.
