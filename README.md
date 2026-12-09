# watermarks-remover

[![CI](https://github.com/rajdeepkumar200/watermarks-remover/actions/workflows/ci.yml/badge.svg)](https://github.com/rajdeepkumar200/watermarks-remover/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/rajdeepkumar200/watermarks-remover)](https://github.com/rajdeepkumar200/watermarks-remover/releases)
[![Stars](https://img.shields.io/github/stars/rajdeepkumar200/watermarks-remover)](https://github.com/rajdeepkumar200/watermarks-remover/stargazers)
[![Forks](https://img.shields.io/github/forks/rajdeepkumar200/watermarks-remover)](https://github.com/rajdeepkumar200/watermarks-remover/forks)

Strip AI provenance marks from your own content — invisible characters in text, statistical watermarks left by token sampling, and C2PA / EXIF / XMP metadata in images, documents, and media. Two agent skills sit on top of a small Python service, so the model that writes the text is never the thing that has to clean it.

## Contents

- [What it does](#what-it-does)
- [Quick start](#quick-start)
- [The two skills](#the-two-skills)
- [Where it runs](#where-it-runs)
- [Hands-free checks](#hands-free-checks)
- [Command line](#command-line)
- [The HTTP API](#the-http-api)
- [How the cleaning works](#how-the-cleaning-works)
- [Formats](#formats)
- [Checking your work](#checking-your-work)
- [Docker and compose](#docker-and-compose)
- [Research backends (optional)](#research-backends-optional)
- [Safety, ethics, and limits](#safety-ethics-and-limits)
- [Related projects](#related-projects)
- [Developing and testing](#developing-and-testing)
- [Release notes](#release-notes)
- [License](#license)
- [Sources and further reading](#sources-and-further-reading)

## What it does

Generative models leave traces in what they produce. Some are characters you cannot see — zero-width spaces, bidirectional controls, tag characters, exotic spaces. Some live in the wording itself — a statistical bias in which tokens the sampler picked. And files carry their own trail: C2PA manifests, EXIF, XMP, document properties, audio and video metadata.

This project removes all three kinds, for content you own or are authorized to process:

- **Invisible characters** are deleted deterministically. A scan counts exactly what it found, so the result is verifiable.
- **Statistical text marks** are attacked by rewriting the text with a different model. This is best-effort by nature — the signal is spread across the wording, so removing it means rewording a substantial part of the text. See [How the cleaning works](#how-the-cleaning-works) for the honest cost.
- **File metadata** is stripped per format — C2PA chunks, EXIF, XMP, document properties, ID3 frames, ISOBMFF boxes — with a structural rebuild for PDFs so the old bytes are actually gone, not just hidden.

Vendors covered at the class level: Claude, Gemini / SynthID-class marks, Mistral / Keyrings + TextOrca, OpenAI provenance surfaces, and open-LLM sampling marks (Kirchenbauer-style green-list and keyed-Gumbel / EXP).

## Quick start

You need two things: the skill installed in your agent host, and the service running. The service is plain Python 3.10+ standard library — no dependencies, no Docker required.

```bash
# 1. Start the service (http://127.0.0.1:8765)
make serve

# 2. Install the full skill into Claude Code
python3 install_skill.py --skill remove-ai-marks --target claude-code
```

Then ask the agent to strip AI watermarks, C2PA, or invisible Unicode from a file, or invoke `/remove-ai-marks` directly. If the service runs somewhere other than the default, set `WATERMARKS_SERVICE_URL` (default `http://127.0.0.1:8765`). If the service requires a key, set `WATERMARKS_SERVER_API_KEY` for the client.

No service at all? Use the text-only skill instead — it carries its own scripts and needs nothing running:

```bash
python3 install_skill.py --skill clean-user-facing-text --target claude-code
```

## The two skills

| Skill | Needs the service? | What it handles |
| --- | --- | --- |
| `remove-ai-marks` | Yes — thin HTTP client over `service/` | Text (Unicode + statistical rewrite) and files (C2PA / EXIF / XMP / containers) |
| `clean-user-facing-text` | No — self-contained | Text only: invisible-Unicode audit plus a prose rewrite that preserves facts, meaning, and the writer's voice |

`remove-ai-marks` is the full tool. `clean-user-facing-text` is for manuscripts, documentation, and web copy where you want a final hygiene pass on prose the user owns, without any service, image, or external-model tooling. Run `--list` on the installer to see both.

## Where it runs

One installer (`install_skill.py`, Python 3.10+ stdlib, no dependencies) covers every supported host. On Windows use `py` in place of `python3`; `install-skill.sh` is a wrapper for macOS/Linux shells.

| Host | Command | Lands in |
| --- | --- | --- |
| Claude Code (personal) | `--target claude-code` | `~/.claude/skills/<skill>` (honors `CLAUDE_CONFIG_DIR`) |
| Claude Code (project) | `--target claude-project --project-dir PATH` | `PATH/.claude/skills/<skill>` |
| Codex (personal) | `--target codex` | `~/.agents/skills/<skill>` |
| Codex (project) | `--target codex-project --project-dir PATH` | `PATH/.agents/skills/<skill>` |
| Cowork, claude.ai, cloud sessions, routines | `--target cowork` | `dist/<skill>.zip` to upload under **Customize → Skills** |
| Cursor | `--target cursor` (default) | `~/.cursor/skills/<skill>` |

```bash
python3 install_skill.py --skill remove-ai-marks --target claude-code
# or: make install-claude-code-skill
python3 install_skill.py --skill remove-ai-marks --target claude-project --project-dir /path/to/project
# or: make install-claude-project-skill PROJECT=/path/to/project
```

Existing installs are preserved unless you pass `--force`; replacement is staged first and the previous install is kept as a uniquely named backup. `--link` symlinks this checkout instead of copying, so edits are picked up live.

Before writing anything, the installer validates the skill against the [Agent Skills](https://agentskills.io) packaging rules that claude.ai uploads and the Skills API enforce: spec-only frontmatter (`name`, `description`, `license`, `compatibility`, `metadata`, `allowed-tools`), a lowercase hyphenated `name` of at most 64 characters matching the directory, and a non-empty `description` of at most 1024 characters. The Cowork bundle also has to fit the 30 MB upload limit, which the packager enforces.

The fastest route in Claude Code is the bundled plugin marketplace — no clone, and it updates in place:

```
/plugin marketplace add rajdeepkumar200/watermarks-remover
/plugin install watermarks-remover@watermarks-remover
```

The skills then load namespaced: `/watermarks-remover:remove-ai-marks` and `/watermarks-remover:clean-user-facing-text` (the bare `/remove-ai-marks` also works when nothing else claims the name). `/plugin marketplace update watermarks-remover` pulls later versions. The same works from the CLI with `claude plugin marketplace add …` / `claude plugin install …`, and from a local checkout by passing a path instead of `owner/repo`.

**Codex.** Install either skill for your user or into a project, then open the project in Codex. In the terminal use `/skills` or type `$` to select a skill; in the desktop app, select or mention the skill in your prompt. Restart Codex if the new skill does not appear. For `remove-ai-marks`, start the service first with `make serve` (or on Windows without `make`, `py service/scripts/server.py --host 127.0.0.1 --port 8765`).

**Cowork and cloud sessions.** These do not read `~/.claude/skills` on your machine — they load the skills enabled for your claude.ai account, synced when the session starts. Upload the bundle instead:

```bash
python3 install_skill.py --skill remove-ai-marks --target cowork
# writes dist/remove-ai-marks.zip   (make package-cowork-skill)
```

Then in the Claude Desktop app open **Customize → Skills → Add** and upload the zip. The bundle is reproducible and contains a single top-level `remove-ai-marks/` directory with `SKILL.md` at its root, which is the layout the upload expects. Reachability matters more here: the skill is a thin HTTP client, so the session must be able to reach `WATERMARKS_SERVICE_URL`. Sessions running locally on your machine reach a local `make serve`; cloud sessions and routines run remotely and need a service URL reachable from there (and `WATERMARKS_SERVER_API_KEY` set on it). If you want a skill with no service at all, upload `clean-user-facing-text` instead.

**Grok.** Symlink the skill into Grok's skills directory:

```bash
# Grok Build / project-local
mkdir -p .grok/skills
ln -sfn "$(pwd)/skills/remove-ai-marks" .grok/skills/remove-ai-marks

# User-global Grok
mkdir -p ~/.grok/skills
ln -sfn "$(pwd)/skills/remove-ai-marks" ~/.grok/skills/remove-ai-marks
```

**Cursor.** Install the skill, and optionally copy the rule for projects that adopt this workflow explicitly:

```bash
mkdir -p /path/to/project/.cursor/rules
cp integrations/cursor/clean-user-facing-text.mdc \
  /path/to/project/.cursor/rules/clean-user-facing-text.mdc
```

For all projects, put the same instruction in Cursor **User Rules** instead. Rules improve consistency but remain model instructions; Cursor does not expose a deterministic pre-send filter for final chat responses.

**Windows (no Docker).** See [docs/windows-autostart.md](docs/windows-autostart.md) for auto-starting the service at Windows login without Docker.

Optional system tools, auto-used when present (preinstalled in the core Docker image):

| Tool | Role |
| --- | --- |
| [`c2patool`](https://github.com/contentauth/c2pa-rs/tree/main/cli) | Inspect C2PA manifests |
| [`exiftool`](https://exiftool.org/) | Residual metadata strip (especially **PDF**) |
| [`qpdf`](https://qpdf.sourceforge.io/) | Structural PDF rebuild — **required** for a real PDF strip (see [Formats](#formats)) |

Core scripts need **Python 3.10+** stdlib only. Layer B model calls are optional.

## Hands-free checks

A skill is an instruction: the model decides whether to invoke it, and the model is the thing producing the marks. A hook is executed by the harness on every matching tool call, cooperation not required. That makes hooks the deterministic half of this workflow — they cover files the agent writes, and a pre-commit gate covers anything on its way into git. Text that only ever exists in the chat transcript still depends on the skill workflow, which is model-instruction-based and therefore best-effort.

### The write hook

The plugin registers a `PostToolUse` hook on `Write|Edit|MultiEdit|NotebookEdit` that runs [`service/scripts/hook_written_file.py`](service/scripts/hook_written_file.py) against the file the agent just wrote. Two modes, matching the pre-commit convention of check-by-default:

| Mode | Behaviour |
| --- | --- |
| `check` (default) | Reports provenance marks, leaves the file alone. Findings go to the model (exit 2), so it can offer to clean them. |
| `clean` | Strips the marks in place, then tells the model the file on disk changed. |

Set the mode from the plugin's settings (**Hook mode** in `/plugin manage`, read by the hook as `CLAUDE_PLUGIN_OPTION_HOOK_MODE`), or with `WATERMARKS_HOOK_MODE=clean` in the environment.

Paths can be excluded from the hook entirely with a comma-separated glob list: set **Hook exclude globs** in `/plugin manage` (read as `CLAUDE_PLUGIN_OPTION_HOOK_EXCLUDE`), or `WATERMARKS_HOOK_EXCLUDE` in the environment, or `--exclude` when wiring the script directly. Patterns match the written file's absolute path, with `~` expansion and either slash style, so `~/.claude/projects/*/memory/*` keeps Claude Code's own memory files out of the guard. Excludes apply in both `check` and `clean` modes. The hook command deliberately does **not** interpolate `${user_config.hook_mode}`: Claude Code refuses to run a hook that references an option the user has never opened `/plugin manage` to set — a declared `default` does not satisfy it — so interpolating it would mean the hook silently never runs on a fresh install. Detection reuses `audit_lib`'s `scan_file` / `is_actionable`, so the hook, the pre-commit gate, and the CI SARIF export agree on what counts as actionable; cleaning shells out to `clean_file.py`, so no cleaning logic is duplicated. `clean` mode writes to a sibling temp file and swaps only on a real difference, so files that were already clean keep their mtime and don't retrigger file watchers.

Without the plugin, wire it in `~/.claude/settings.json` (or a project `.claude/settings.json`) yourself:

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Write|Edit|MultiEdit|NotebookEdit",
        "hooks": [
          {
            "type": "command",
            "command": "python3",
            "args": ["/path/to/watermarks-remover/service/scripts/hook_written_file.py",
                     "--mode", "check"],
            "timeout": 30
          }
        ]
      }
    ]
  }
}
```

On Windows, replace `python3` with `py`.

**What a hook cannot do.** No hook can rewrite the assistant's chat message before you read it. Claude Code's `Stop` hook receives `last_assistant_message` read-only, and there is no pre-send filter for final responses — the same limit already documented for Cursor rules.

### The pre-commit gate

CI gating already exists (`audit_dir.py`'s SARIF export) — the [pre-commit](https://pre-commit.com/) hooks below catch the same class of problem earlier, before a marked file is even committed. Both wrap the existing CLIs (`audit_dir.py` / `clean_file.py`) — no separate detection logic.

```yaml
# .pre-commit-config.yaml
repos:
  - repo: https://github.com/rajdeepkumar200/watermarks-remover
    rev: v0.7.1   # pin to a tag/commit
    hooks:
      - id: watermarks-remover-check   # fails the commit if marks are found
      # - id: watermarks-remover-clean # opt-in: cleans staged files in place instead
```

`watermarks-remover-check` fails the commit and lists findings; `watermarks-remover-clean` is opt-in and rewrites staged files in place (exits 1 so you review the diff and re-stage — the same convention as auto-fixing hooks like `ruff --fix`). When the cleaner cannot process a file at all — it crashed, was killed, or produced no report — `watermarks-remover-clean` names that file and exits 3 instead, so a cleaner that failed is never mistaken for an already-clean file. Run either by hand with `python3 service/scripts/check_staged.py <files...>` / `clean_staged.py <files...>`.

## Command line

```bash
SCRIPTS=service/scripts

# Unified inspect / clean
python3 "$SCRIPTS/inspect_file.py" draft.md
python3 "$SCRIPTS/clean_file.py" draft.md -o draft.cleaned.md
python3 "$SCRIPTS/clean_file.py" photo.png -o photo.cleaned.png
python3 "$SCRIPTS/clean_file.py" notes.docx -o notes.cleaned.docx

# Text Layer A
python3 "$SCRIPTS/inspect_text.py" draft.md
python3 "$SCRIPTS/clean_text.py" draft.md -o draft.cleaned.md --stats

# Layer B rewrite hook (default: print prompt only — no model required)
python3 "$SCRIPTS/rewrite_text.py" draft.md --backend print-prompt --tactic paraphrase
# Optional local Ollama (loopback only by default — remote endpoints require
# WATERMARKS_REWRITE_ALLOW_REMOTE=1 or --allow-remote):
# WATERMARKS_REWRITE_BACKEND=ollama WATERMARKS_REWRITE_MODEL=llama3.2 \
#   python3 "$SCRIPTS/rewrite_text.py" draft.md -o draft.rewritten.md
# API keys are read from WATERMARKS_REWRITE_API_KEY only (never argv).

# Images
python3 "$SCRIPTS/inspect_image.py" shot.png
python3 "$SCRIPTS/clean_image.py" shot.png -o shot.cleaned.png
```

For text input, `clean_file.py --in-place` leaves an already-clean file untouched and creates no `.bak`. When cleaning changes the text, the destination and its `.bak` keep the original file's ordinary permission bits (`0o777`; special mode bits and extended attributes are not preserved).

### Text tools refuse binary input

`inspect_text.py`, `clean_text.py` and `rewrite_text.py` operate on text. Pointed at a `.docx`, `.pdf` or image they used to decode the compressed bytes and report whatever codepoints fell out — noise that tracks the compression, not the content — and `clean_text.py` then wrote those mangled bytes back, destroying the file. They now refuse binary input and name the tool that handles it:

```bash
python3 "$SCRIPTS/inspect_text.py" report.docx
# refusing to treat report.docx as text: it looks like a ZIP container (DOCX, ODT, …).
# Use inspect_file.py / clean_file.py, which route by format,
# or pass --force-text to scan the raw bytes anyway.
```

Detection is by magic number plus a control-byte ratio, so text in encodings other than UTF-8 keeps working. `--force-text` overrides it everywhere.

### Unrecognized formats are never auto-cleaned

`classify()` labels bytes that match no supported text, image or container format as **`unknown`** — it no longer falls back to "text". In auto mode `clean_file.py` refuses such files (exit 2, no output written) instead of decoding them as UTF-8 and writing back mangled bytes; `--as text` or `--force-text` are the explicit opt-ins. `inspect_file.py` reports the file as `unknown` (exit 0), and the HTTP service answers `/inspect` with `kind: "unknown"` but rejects `/clean` of unknown formats (400 — send a filename with a known extension, e.g. `notes.txt`).

## The HTTP API

The same machinery runs as a stdlib HTTP service (`service/scripts/server.py`) — the interface the skill uses and the way any web app can integrate without vendoring:

| Method | Path | Body | Returns |
| --- | --- | --- | --- |
| GET | `/health` | — | `{"ok": true, "version": ...}` |
| GET | `/capabilities` | — | optional tools / backends usable (each tool is version-probed, not just found on `PATH`) |
| GET | `/openapi.json` | — | dynamically generated OpenAPI 3.0.3 spec |
| POST | `/inspect` | `{"file": "<base64>", "name": "notes.md"}` | `{"ok", "kind", "suspicious", "report"}` |
| POST | `/detect` | `{"file": "<base64>", "name": "notes.txt"}` | `{"ok", "kind", "detections": [...]}` |
| POST | `/clean` | `{"file": "<base64>", "name": "notes.md", "options": {...}}` | `{"ok", "kind", "cleaned": "<base64>", "report"}` |
| POST | `/watermark` | `{"text": "...", "keys": [118, 504, ...], "options": {...}}` or `{"file": "<base64>", ...}` | `{"ok", "kind", "watermarked_text", "report": {"scheme_used", ...}}` |
| POST | `/inspect/batch` | `{"files": [{"file": "<base64>", "name": "notes.md"}, ...]}` | `{"ok", "results": [{"name", "ok", "kind", "suspicious", "report"}, ...]}` |
| POST | `/detect/batch` | `{"files": [{"file": "<base64>", "name": "notes.txt"}, ...]}` | `{"ok", "results": [{"name", "ok", "kind", "detections", "report"}, ...]}` |
| POST | `/clean/batch` | `{"files": [{"file": "<base64>", "name": "notes.md", "options": {...}}, ...]}` | `{"ok", "results": [{"name", "ok", "kind", "cleaned", "report"}, ...]}` |
| POST | `/watermark/batch` | `{"files": [{"text": "...", "keys": [...]}, {"file": "<base64>"}, ...]}` | `{"ok", "results": [{"name", "ok", "kind", "watermarked_text", "report": {"scheme_used", ...}}, ...]}` |

Batch endpoints loop the same per-file pipeline as `/inspect`, `/detect`, `/clean`, and `/watermark`, capped at `WATERMARKS_MAX_BATCH_FILES` files per request (default 50). A malformed entry (bad base64, unknown option, unrecognized format) surfaces as that entry's `"ok": false` with an `"error"` string — it never aborts the rest of the batch.

```bash
WM="http://127.0.0.1:8765"
curl -s "$WM/health"                       # {"ok": true, "version": "..."}
curl -s "$WM/openapi.json"                 # machine-readable OpenAPI 3.0.3 contract
curl -s -X POST "$WM/clean" -H 'Content-Type: application/json' \
  -d "{\"file\": \"$(base64 < notes.md | tr -d '\n')\", \"name\": \"notes.md\"}"
```

The service routes by filename extension then magic bytes, so text / image / container are auto-detected. Set `WATERMARKS_SERVER_API_KEY` to require `Authorization: Bearer <key>` on every request. Loopback-only bind by default (`--host` to override); intended for a trusted network.

### Detection, before and after

Detection is a separate step from cleaning — the service never calls vendor APIs:

- **`POST /detect`** runs the configured watermark detectors on a file. Text → configured detectors (`markllm`, `gumbel`) + stylometry; image → SynthID pixel score.
- **`/inspect`** accepts an opt-in `"detect": true` flag that appends detector results to the text report (and can flip `suspicious`).
- **`/clean`** accepts `"detect_before"` / `"detect_after"` options to score the input and the cleaned output, so you can measure what a clean actually changed.
- **`/clean`** runs the Layer B text rewrite after Layer A **by default** (it is a required step for text). A **`"strategy"`** option (an ordered `tactic@intensity` list, e.g. `"paraphrase@0.8,mlm@0.2"`) overrides the default from the strategy config file (see below). When the rewrite backend/model for a step isn't configured, `/clean` returns a 400.

Text detectors (see `/capabilities` → `text_detectors`):

| Detector | Activated by | Notes |
| --- | --- | --- |
| `markllm` | `MARKLLM_DIR` (host checkout) | Research harness (KGW / SynthID schemes), same-config-only — not a vendor oracle. |
| `gumbel` | `WATERMARKS_GUMBEL_KEY` | Model-free same-key replay of the keyed-Gumbel (Aaronson EXP) scheme (see `detect_gumbel.py`), stdlib-only — self-hosted engines such as arbi-serve; same-key-only, not a vendor oracle. |
| `claude-text` | — (placeholder) | Anthropic has announced a watermark detection API; this seam activates when it ships. |

Image scoring: when `WATERMARKS_SYNTHID_SCORER_URL` is set, the service scores images through the `wr-synthid-score` sidecar (heavy profile); with a local `REVERSE_SYNTHID_DIR` it uses the checkout directly. Detection is fail-soft: unconfigured, timed-out, or errored detectors report `{"available": false, "error": ...}` and never block cleaning.

### Generating watermarks for testing

`/watermark` and `/watermark/batch` generate watermarked text for benchmark evaluation and round-trip testing. When `WATERMARKS_SYNTHID_TEXT_URL` is set, the service delegates generation to the `wr-synthid-text` sidecar (harness profile); with a local `MARKLLM_DIR` it uses the checkout directly. Like detection, generation is fail-soft: an unconfigured generator reports `{"ok": false, "error": ...}`.

### Verifying Mistral marks (external)

Since **2 December 2026** Mistral marks its outputs with two independent layers: a statistical **watermark** in text and speech, and **C2PA Content Credentials** on supported files (e.g. PDF, WAV, MP3, FLAC; generated images come from a third-party provider that adds its own marking). Vibe marks eligible outputs always on — the Vibe CLI does not watermark text — while Studio and the API are off by default; the API opts in per request with `"watermarking": true`. The text watermark is **Keyrings**, a distortion-free Gumbel-max scheme (multiple hidden keyrings restore diversity; optional Gaussian-copula mixing), and **TextOrca** is its detector. Mistral reports 91–95% detection at 0.1% FPR on 256-token outputs, with speculative-decoding support.

This is the one public vendor text-watermark check this project can point to. `/detect` does **not** call it — the service never contacts vendor APIs. Check an output directly instead. The [public detection page](https://mistral.ai/verify) accepts a file and returns both verdicts (for text it reads only a PDF); plain text needs the API, which requires a key and is not billed:

```bash
# Plain text — JSON body.
curl -s https://api.mistral.ai/v1/watermarking/detect \
  -H "Authorization: Bearer $MISTRAL_API_KEY" \
  -H 'Content-Type: application/json' \
  -d '{"text": "..."}'

# A file — multipart with exactly one `file` field.
curl -s https://api.mistral.ai/v1/watermarking/detect \
  -H "Authorization: Bearer $MISTRAL_API_KEY" \
  -F file=@notes.pdf
```

The response carries two independent verdicts, each `"true"`, `"false"`, or empty (`null`) when it does not apply — or when the check could not run (for example, a PDF whose text cannot be read). The accompanying `*_reason` says which. The shape is (reasons abbreviated):

```json
{
  "watermarked": "true",
  "watermarked_reason": "<why this verdict was reached>",
  "metadata_valid": null,
  "metadata_reason": "No metadata attached to file"
}
```

Run it before and after a clean to measure what Layer B actually changed. Read the answer conservatively: the watermark is statistical, text under about 200 tokens is too short to detect reliably, and editing or paraphrasing can dilute it — but detection can still succeed. The API checks content generated on Mistral's Serverless and Private Cloud deployments; it cannot check self-hosted output signed with your own keys. Open weights are not excluded by themselves: watermarking is a property of the inference engine (Mistral's implementation lives in vLLM). A negative result is not proof of human authorship, and C2PA tools read metadata only; they cannot detect the watermark.

Sources: [Keyrings and TextOrca](https://mistral.ai/news/keyrings-textorca-watermark/) (method), [content authenticity](https://mistral.ai/news/content-authenticity/) (what is marked), [output-marking docs](https://docs.mistral.ai/resources/ai-act-output-marking) (limits and availability), [API usage](https://docs.mistral.ai/inference/watermarking).

## How the cleaning works

Modern LLM watermarks often hide a signal in **which tokens are chosen** (generative / sampling bias), not only in invisible characters. Edit-based schemes inject Unicode or synonym rules. File schemes attach **C2PA** or generator metadata.

The pipeline runs in order, and each layer does a different job:

- **Layer A — the characters.** Removes edit-based Unicode carriers: zero-width spaces, bidi controls, tag characters, exotic spaces. Deterministic and countable — a scan tells you exactly what was found.
- **Layer B — the wording.** Attacks sampling watermarks by rewriting the text with a different model. This is a required step for text cleaning through `/clean`, driven by a strategy (`paraphrase@0.8,mlm@0.2` by default, from `config/clean_strategy.json`). A strategy step is `tactic@intensity`; the `mlm` step needs `transformers` + `roberta-large`, and any LLM step (`paraphrase`, `humanize`, …) needs the `WATERMARKS_REWRITE_*` config. If the required backend/model isn't configured — or no strategy is available — `/clean` **rejects the request with a 400**. Precedence for the config path: `--strategy-config` CLI flag > `WATERMARKS_CLEAN_STRATEGY_FILE` env var > the default `config/clean_strategy.json`.
- **File cleaners — the containers.** Strip C2PA/XMP/properties from supported formats (see [Formats](#formats)).

Most vendors still do not ship public text-watermark detectors, so **no tool can honestly certify** "this fails the official check" in general. Mistral is the exception: its [detection API](#verifying-mistral-marks-external) is a vendor oracle for Mistral Serverless/Private Cloud output, and this repo does not call it automatically. Reports must separate verifiable vs best-effort work.

Prefer a **non-origin** model for Layer B (do not rewrite Claude text with Claude if you are trying to avoid re-stamping).

### What removing a text watermark costs

Text watermarks live in **the wording itself**: the signal is spread across token choices, so nearly every sentence carries a little of it. Two consequences follow, and they are why Layer B is honestly described as *best-effort* rather than a magic eraser.

1. **Removal means rewording, not restructuring.** Shuffling paragraphs, changing headings, or light touch-ups barely move the signal. Stripping a statistical mark requires rewriting a substantial fraction of the text — sentence by sentence, not section by section.

2. **Rewording degrades the copy.** Any rewrite replaces the original word choices with the rewriting model's, which flattens tone, voice, and precision. On production copy (SEO, marketing, client work) that degradation is real and often visible to the people who care most about the writing. It is like taking text from a top-tier model and asking a less capable model to rewrite it from scratch: the result cannot exceed the rewrite model's ceiling.

Which leads to the honest full-circle question:

> If the plan is to rewrite the text with a cheaper model anyway, why pay for a premium model in the first place? Generating directly with the cheaper model is simpler, cheaper, and produces the same — or better — end result.

Layer B makes sense when you specifically want the premium model's **thinking and drafting** and accept a rewrite pass to satisfy a hygiene or privacy requirement — not as a cheap route to mark-free text.

**When to skip Layer B:**

- **Quality matters more than hygiene:** use the lossless path — Layer A Unicode scrub plus the file metadata cleaners — and keep the original prose.
- **Rewriting anyway:** use a **non-origin** model (rewriting with the origin model can re-stamp the text), and remember residual risk remains — no tool can certify a vendor detector will fail.

| Channel | Claude | Gemini/SynthID | Mistral | OpenAI | Open-LLM |
| --- | --- | --- | --- | --- | --- |
| Unicode / edit-based text | Layer A | Layer A | Layer A | Layer A | Layer A |
| **Statistical sampling text** | Layer B best-effort (Claude seam when Anthropic's detection API ships) | Layer B best-effort (+ MarkLLM same-config harness; Google retired the vendor detector Aug 2026) | Layer B best-effort; Mistral's detection API is a vendor oracle for Serverless/Private Cloud output (Keyrings/TextOrca, ≥ ~200 tokens) | Layer B if present | Layer B best-effort + optional MarkLLM harness |
| C2PA / file metadata | Yes (listed formats) | Yes when present | Yes when present (Vibe always-on; API/Studio opt-in) | Yes when present | Yes when present |
| Pixel image marks | Out of scope | Optional SynthID score + CtrlRegen removal (external); optional MarkDiffusion same-scheme detect + DiffusionPurification removal (external) | Out of scope (image generation uses a third-party provider) | Out of scope | Optional CtrlRegen / MarkDiffusion removal (external) |
| Training backdoors | Out of scope | Out of scope | Out of scope | Out of scope | Out of scope |

Details: [`skills/remove-ai-marks/references/vendor-notes.md`](skills/remove-ai-marks/references/vendor-notes.md), [`mark-classes.md`](skills/remove-ai-marks/references/mark-classes.md).

## Formats

| Format | Inspect | Clean |
| --- | --- | --- |
| PNG / JPEG / WebP | C2PA chunks / APP11 / RIFF `C2PA`, AI XMP hints | Drop metadata segments |
| AVIF / HEIC | ISOBMFF `jumb` / XMP `uuid` boxes | Drop boxes |
| BMP | Trailing non-image bytes (no standardized channel) | Truncate trailing metadata, fix file-size field |
| GIF | Comment / XMP application extensions | Drop comment & XMP, keep `NETSCAPE2.0` loop |
| TIFF (classic + BigTIFF) | IFD tags: XMP, EXIF, GPS, IPTC, MakerNote | Drop tags, zero payloads, keep strips |
| SVG | `<metadata>`, XMP | Strip blocks |
| PDF | Byte/XMP + optional tools | **exiftool** then **qpdf**, then **ghostscript** for metadata inside embedded images; each missing tool degrades a different layer (document strip, structural rewrite, embedded images) |
| DOCX / XLSX / PPTX | docProps / customXml / Office web-extension properties and references | Scrub props, drop customXml and webextensions parts, remove their content-type overrides and dangling relationships; refuse cleaning while an Office owner file is present |
| EPUB | OPF metadata, XHTML meta/JSON-LD, embedded media | Scrub OPF, strip XHTML meta, clean media + Layer A (skips encrypted parts) |
| ODT | meta.xml | Drop generator / AI-ish meta |
| HTML | meta, JSON-LD, data-ai*, `<!-- -->` comments naming an AI tool or marked AI-generated / C2PA / content credential | Strip tags/attrs/comments |
| Markdown | YAML frontmatter AI keys, `<!-- -->` comments naming an AI tool or marked AI-generated / C2PA / content credential (outside code fences) | Drop keys and comments + Layer A body |
| MP4 / MOV / M4A / M4V | ISOBMFF `jumb`/`uuid` boxes (same mechanism as AVIF/HEIC) + `moov/udta` generator tags | Drop boxes |
| WAV | RIFF `C2PA` / `LIST INFO` chunks, embedded `id3\x20` chunk | Drop chunks |
| MP3 | ID3v2 frames (v2.3/v2.4 per-frame; v2.2 whole-tag) | Drop matched frames or whole tag |
| FLAC | C2PA manifest in an ID3v2 `GEOB` frame | Drop the matched frame or whole ID3v2 tag |

FLAC support covers C2PA's standardized ID3v2 carrier. Native FLAC metadata blocks, Vorbis Comments, and waveform-domain watermarks are left untouched.

### Why PDF needs qpdf, not just exiftool

ExifTool writes PDFs **incrementally**. `exiftool -all=` appends a `%BeginExifToolUpdate` block that frees the Info object and drops `/Info` from the trailer — but the original metadata bytes stay in the file verbatim, and exiftool itself can undo the edit with `-PDF-update:all=`. The command exits `0`, viewers show no metadata, and the file gets *larger*, which is the tell.

For a provenance-stripping tool that is a silent leak, so `clean_pdf` follows the exiftool pass with `qpdf --linearize`, which re-serializes the document from its object graph and drops the now-unreferenced objects. Without `qpdf` installed the clean still runs, but it says so:

```
warning: exiftool PDF edits are incremental — the original metadata bytes
remain recoverable; install qpdf for a structural rewrite
```

Docker images already bundle both tools. For a local `make serve` run, install them once with `make pdf-tools` (runs `service/scripts/setup_pdf_tools.sh` — apt on Debian/Ubuntu, Homebrew on macOS); `make serve` warns when either is missing, and `./service/scripts/setup_pdf_tools.sh --check` reports their status.

### Why qpdf is not enough for images inside the PDF

Both passes above work on the document: the Info dictionary, the XMP packet, the object graph. Neither descends into an image XObject, so a scan or a Photoshop export — a page that *is* one big JPEG — keeps whatever the image carries. On a real Photoshop-exported PDF that leaves 27 tags in place after a "successful" clean, `IFD0:Software`, the capture timestamps and a preview thumbnail among them; a C2PA manifest attached to the same image survives it too.

So `clean_pdf` adds a third pass, `deep_images`, driven by Ghostscript's `pdfwrite`. It runs in two rungs and stops as soon as the file is clean:

1. **Lossless.** `pdfwrite` with pass-through rebuilds the document from the object graph while copying the compressed image data byte-for-byte — verified by hashing the streams before and after. This clears everything the PDF wrapped around the image. Pass-through covers the codecs Ghostscript supports for it, JPEG (DCTDecode) and JPEG2000 (JPXDecode); Flate, CCITT and LZW images are decoded and re-encoded, which is lossless in practice for those codecs but not byte-identical. `never` is the option for a document whose streams must survive untouched.
2. **Re-encode, only on evidence.** Anything living in the JPEG's own APPn segments — EXIF in APP1, a C2PA manifest in APP11, Photoshop resources in APP13 — travels with the bytes it is attached to, so pass-through preserves it. Rung 2 runs the same pass with pass-through off, and only when rung 1 demonstrably left something behind: an AI/C2PA marker in any mode, or, under `always`, any surviving APPn metadata. APP0 (JFIF) and APP2 (ICC) are left alone — the first is structural and the second decides how the colours are read. Pixels are spent on evidence, never on suspicion.

`deep_images` takes `auto` (default: rung 1 only when markers survived the document strip, then rung 2 if they survive that), `always` (rung 1 for every PDF, escalating to rung 2 for camera and editor EXIF too), `lossless` (rung 1 only — never recompress, and report whatever survives through the usual `still_has_c2pa` / `post_findings` fields) and `never`. An unrecognised value is rejected rather than quietly treated as `auto`. The report says which rungs ran via `meta.deep_image_pass` and `meta.images_reencoded`, and when the pass is skipped it names the option that would go further:

```text
deep image pass not needed for AI/C2PA markers; pass deep_images="always"
to also clear non-AI EXIF inside images
```

Without Ghostscript installed the clean still runs and says what it could not reach:

```text
warning: metadata inside embedded images left in place; install ghostscript
for the deep image pass
```

Pixel-domain watermark **removal** is now available as an optional external CtrlRegen backend (see [Research backends](#research-backends-optional)); it is a regenerating remover, not a guarantee. **C2PA soft binding** (in-content watermark that can re-link a remote Content Credentials manifest after metadata is stripped) remains **out of scope**. Stripping hard-bound C2PA does **not** clear those channels.

### What can still remain after a clean

This tool reports **verifiable** removals (Unicode counts, metadata actions) and **best-effort** Layer B rewrites. It cannot certify that vendor detectors will fail.

| Channel | What we remove | What may remain | External check (examples) |
| --- | --- | --- | --- |
| Hard-bound C2PA / EXIF / XMP | Yes | Soft-bound / pixel marks | [c2patool](https://github.com/contentauth/c2pa-rs/tree/main/cli), [Content Credentials verify](https://contentcredentials.org/verify) |
| SynthID-class media | Optional pixel removal (external CtrlRegen); local score otherwise | Audio/video watermark; residual pixel watermark after removal | Provider tools (e.g. [Google SynthID](https://deepmind.google/science/synthid/) / Vertex detector where offered); optional local [reverse-SynthID](https://github.com/aloshdenny/reverse-SynthID) scorer |
| Statistical text | Best-effort rewrite | Strong marks after light edit | Mistral's [detection API](https://docs.mistral.ai/inference/watermarking) for Mistral Serverless/Private Cloud output; otherwise no public universal detector |

Industry two-layer context (C2PA + imperceptible watermark): [Institute of AI PM guide](https://www.institutepm.com/knowledge-hub/ai-content-provenance-watermarking).

### Removal options at a glance

| Option | Removes | Notes |
| --- | --- | --- |
| Unicode scrub (Layer A) | ZWSP, bidi, tags, exotic spaces, … | Safe default for text |
| Rewrite (Layer B) | Statistical token marks (best-effort) | Always offered by skill; costs style — see [How the cleaning works](#how-the-cleaning-works) |
| Container/metadata strip | File provenance | See format table above |
| CtrlRegen pixel removal (optional) | Pixel-domain image marks (SynthID-class, StegaStamp, Tree-Ring, StableSignature) | External backend; heavy compute; conservative intensity default |
| DiffusionPurification pixel removal (optional) | Pixel-domain image marks (Tree-Ring-class) | MarkDiffusion backend; blind regeneration (more drift than CtrlRegen); conservative intensity default |
| Open-weight local models | Avoid re-stamping with origin model | Operational alternative |

Matrix: [`skills/remove-ai-marks/references/removal-matrix.md`](skills/remove-ai-marks/references/removal-matrix.md).

## Checking your work

Vendor-provided checkers for verifying whether content carries AI provenance marks:

- **[Claude: Check if a file was made with Claude](https://claude.com/check-content)** — reads C2PA content credentials in images, video, and audio to report whether Claude was involved in producing the file; runs in-browser. Claude's text-watermark detection API is currently in private preview.
- **[Mistral: Verify AI-generated content](https://mistral.ai/verify)** — upload a file to check for a Mistral watermark and Content Credentials; for text it reads only a PDF. Plain text goes through the [detection API](https://docs.mistral.ai/inference/watermarking) (API key required, not billed). See [Keyrings and TextOrca](https://mistral.ai/news/keyrings-textorca-watermark/) for the method.
- **[OpenAI: Verify OpenAI-generated content](https://openai.com/research/verify/)** — upload an image or audio file and check for OpenAI provenance signals (C2PA metadata and SynthID watermarks). A programmatic API is also available.
- **[Google DeepMind: SynthID](https://deepmind.google/models/synthid/)** — Google's watermarking technology for AI-generated images, audio, text, and video, with an overview of how the imperceptible marks are embedded and detected.
- **[Gemini: Verify AI-generated images, videos, and audio](https://support.google.com/gemini/answer/16722517)** — Google's guide to verifying files in the Gemini app using SynthID watermarks and Content Credentials, including upload limits and how to read results.

Use the local detectors in [The HTTP API](#the-http-api) (`/detect`, `detect_before` / `detect_after`) for same-config research checks, and the vendor checkers above for the verdict that actually matters.

## Docker and compose

Published images (GHCR):

| Image tag | Contents | Published? |
| --- | --- | --- |
| `ghcr.io/rajdeepkumar200/watermarks-remover:<tag>` / `:latest` | Core HTTP service + all cleaners + exiftool / qpdf / c2patool | Yes |
| `…:markllm-<tag>` / `:markllm-latest` | MarkLLM text-watermark harness (Apache-2.0 upstream) | Yes |
| `…:markdiffusion-<tag>` / `:markdiffusion-latest` | MarkDiffusion image harness (Apache-2.0 upstream) | Yes |
| `watermarks-remover-ctrlregen:local` | CtrlRegen pixel removal — **never published** (`noai-watermark` ships no LICENSE) | Local build only |
| `watermarks-remover-synthid-scorer:local` | reverse-SynthID scorer — **never published** (non-commercial Research License) | Local build only (CLI scorer + optional `wr-synthid-score` HTTP sidecar under the `heavy` profile) |

Build and run the core service:

```bash
make docker-core-build
docker run --rm -p 127.0.0.1:8765:8765 --read-only --tmpfs /tmp watermarks-remover
# any CLI stays runnable by overriding the command:
docker run --rm -v "$(pwd):/data" watermarks-remover \
  /app/scripts/clean_file.py /data/notes.md -o /data/notes.cleaned.md
```

Whole-infra bring-up:

```bash
docker compose up -d                         # core HTTP service only
docker compose --profile harness up -d       # + markllm / markdiffusion / wr-synthid-text sidecar
docker compose --profile heavy up -d         # + ctrlregen / synthid (local builds)
docker compose --profile harness --profile heavy up -d   # all services
```

The compose stack maps the core service to `127.0.0.1:8765`. Persistent services run as background daemons (`wr-core` and the `wr-synthid-text` sidecar under the harness profile). The remaining harness/heavy services are one-shot CLIs — invoke with `docker compose run --rm <service> …` when you need verification or pixel work.

Validate the running stack (exit code only, no output on success):

```bash
make compose-check        # or: ./compose-check.sh
```

Checks `wr-core` via `GET /health` and runs each harness/heavy service with `--help`, requiring exit `0`.

### Configuration

**Text cleaning requires Layer B configuration** — the Layer B rewrite is a required step for `POST /clean` on text, so the core service needs the rewrite backend set up, or text cleaning returns HTTP 400. Image/container metadata cleaning works out of the box. For text you must configure the Layer B strategy dependencies: `transformers` + `roberta-large` (for the default `mlm` step) and the `WATERMARKS_REWRITE_*` LLM config (for the `paraphrase` step):

```bash
echo "Hello\u200bWorld\u00ad!" > /tmp/sample.txt
curl -s -X POST http://127.0.0.1:8765/clean -H 'Content-Type: application/json' \
  -d "{\"file\": \"$(base64 < /tmp/sample.txt | tr -d '\n')\", \"name\": \"sample.txt\"}"
```

Languages whose typography relies on a non-breaking space (French `« … »`, the space before `; : ! ?`) should pass `"options": {"normalize_spaces": false}`, the HTTP equivalent of `clean_text.py --no-normalize-spaces`. Invisible carriers are still removed; only the space rewrite is skipped.

Everything else is optional and lives in a `.env` file at the repo root. `docker compose` **auto-loads `.env`** and interpolates the `${VAR}` references in `compose.yaml` from it (shell exports win over `.env` if both are set).

```bash
cp .env.example .env       # then edit
docker compose up -d       # picks up .env automatically
```

`.env` is **gitignored** (deny-by-default) — never commit it. For host-side CLI runs (`rewrite_text.py`, the skill), export the same file into the environment:

```bash
set -a; . ./.env; set +a; python3 service/scripts/rewrite_text.py /tmp/x.txt -o /tmp/x.rewritten.txt
```

| Var | Reaches | Purpose |
| --- | --- | --- |
| `WATERMARKS_SERVER_API_KEY` | `wr-core` (via compose `environment`) | Require `Authorization: Bearer <key>` on the HTTP API |
| `WATERMARKS_GEMINI_*` | — | Removed Aug 2026: Google retired SynthID text watermarking on the API (see `vendor-notes.md`) |
| `WATERMARKS_SYNTHID_SCORER_URL` | `wr-core` | Point core at the `wr-synthid-score` sidecar for SynthID image scoring (e.g. `http://wr-synthid-score:8766` under the heavy profile) |
| `WATERMARKS_SYNTHID_SCORER_API_KEY` | `wr-core` + `wr-synthid-score` | Shared bearer token for the scorer sidecar (empty = no auth) |
| `WATERMARKS_SYNTHID_TEXT_URL` | `wr-core` | Point core at the `wr-synthid-text` sidecar for SynthID text watermarking (e.g. `http://wr-synthid-text:8767` under the harness profile) |
| `WATERMARKS_SYNTHID_TEXT_API_KEY` | `wr-core` + `wr-synthid-text` | Shared bearer token for the text watermark sidecar (empty = no auth) |
| `WATERMARKS_SYNTHID_TEXT_TIMEOUT` | `wr-core` | Seconds to wait for the `wr-synthid-text` sidecar (default 120) |
| `WATERMARKS_MARKLLM_SCHEME` | `text_detectors.py` (host) | MarkLLM scheme for `/detect`: `kgw` (default) / `synthid` |
| `HF_TOKEN` | harness/heavy services | Hugging Face token for gated models |
| `WATERMARKS_SERVICE_URL` | client only (skill / curl) | Where to reach the service; default `http://127.0.0.1:8765` |
| `WATERMARKS_REWRITE_BACKEND` | `rewrite_text.py` hook | `print-prompt` (default) / `ollama` / `openai-compatible` |
| `WATERMARKS_REWRITE_MODEL` | `rewrite_text.py` hook | Model name (e.g. `deepseek-v4-flash`) |
| `WATERMARKS_REWRITE_BASE_URL` | `rewrite_text.py` hook | API base (e.g. `https://api.deepseek.com`) |
| `WATERMARKS_REWRITE_API_KEY` | `rewrite_text.py` hook | API key — env only, never on argv |
| `WATERMARKS_REWRITE_ALLOW_REMOTE` | `rewrite_text.py` hook | `1` to allow non-loopback endpoints |
| `WATERMARKS_REWRITE_REASONING_EFFORT` | `rewrite_text.py` hook | `none` (default) / `low` / `medium` / `high` / `off` |
| `WATERMARKS_CLEAN_STRATEGY_FILE` | `server.py` `/clean` | Path to the Layer B strategy config JSON (default `config/clean_strategy.json`) |
| `WATERMARKS_GUMBEL_KEY` | `detect_gumbel.py` / `text_detectors.py` | Secret key for keyed-Gumbel (EXP) same-key replay (e.g. `0x…`); preferred over argv — never logged |

Images publish automatically on `v*` tags via [`.github/workflows/release-images.yml`](.github/workflows/release-images.yml).

## Research backends (optional)

The core service covers Unicode and metadata on its own. Everything in this section is an optional external backend for pixel marks and controlled verification experiments. None of it is bundled: each backend is cloned at a pinned commit (or installed from a pinned PyPI release) into its own venv, and loaded at runtime. License terms decide what can be published — see the image table in [Docker and compose](#docker-and-compose).

### SynthID pixel scoring

`inspect_image.py` and `clean_image.py` can report a pixel-domain SynthID confidence score when an external checkout of [`aloshdenny/reverse-SynthID`](https://github.com/aloshdenny/reverse-SynthID) is available. The scorer is **not bundled**: it is loaded at runtime from your checkout, and its code remains under the upstream project's non-commercial Research License.

```bash
SCRIPTS=service/scripts

# One-command bootstrap (no Docker): clones upstream, creates a venv, installs scorer-only deps.
"$SCRIPTS/setup_synthid.sh"

# Score an image (default checkout: ~/reverse-SynthID).
REVERSE_SYNTHID_DIR=~/reverse-SynthID \
~/reverse-SynthID/.venv/bin/python "$SCRIPTS/score_synthid.py" shot.png

# Or surface the score from inspect / clean (same venv Python).
REVERSE_SYNTHID_DIR=~/reverse-SynthID \
~/reverse-SynthID/.venv/bin/python "$SCRIPTS/inspect_image.py" shot.png
```

`setup_synthid.sh` accepts `--dir PATH`, `--ref REF`, and `--full` (install the full upstream `requirements.txt`, which adds `torch`/`diffusers` for the upstream VAE bypass this project does not use). On Windows use `setup_synthid.ps1` (`-Dir`, `-Ref`, `-Full`), which creates the venv at `.venv\Scripts\` — the layout `image_meta.py` already looks for on `os.name == "nt"`.

Or build it locally as a container (`make docker-synthid-build`, run unprivileged with a read-only rootfs), or run it as an HTTP sidecar (`wr-synthid-score`) under the `heavy` compose profile so the published core service can score images before/after cleaning without bundling the non-commercial upstream code — point `wr-core` at it with `WATERMARKS_SYNTHID_SCORER_URL` (see `.env.example`). Then `POST /clean` with `{"options": {"detect_before": true, "detect_after": true}}` returns `synthid_before` / `synthid_after` in the report, and `POST /detect` on an image returns the SynthID score. Fail-soft: if the sidecar is down or unconfigured, reports carry `{"available": false, "error": ...}` and cleaning still succeeds.

V4 scoring uses `artifacts/spectral_codebook_v4.npz` from the upstream checkout (220 MB). This is **detection/scoring only** — it does not remove pixel watermarks.

### CtrlRegen pixel removal

For **pixel-domain** image watermarks (SynthID-class, StegaStamp, Tree-Ring, StableSignature), an optional external backend runs the CtrlRegen pipeline (ControlNet + DINOv2 IP-Adapter controllable regeneration). The backend is [`mertizci/noai-watermark`](https://github.com/mertizci/noai-watermark), a maintained reimplementation of the ICLR 2025 [CtrlRegen](https://arxiv.org/abs/2410.05470) method with automatic tiling.

The backend is **not bundled** and ships no LICENSE file, so it is treated as all-rights-reserved: it is cloned at a pinned commit and loaded at runtime. Its research-era dependency pins (`requirements-ctrlregen.txt` — e.g. `transformers==4.37.2`, `diffusers==0.27.2`) carry published advisories and are intentionally not current, so they are only ever installed inside the dedicated venv this script creates and never into the main service image; `setup_ctrlregen.sh` also re-verifies the pinned commit on existing checkouts, not just fresh clones.

```bash
SCRIPTS=service/scripts

# Bootstrap: clones upstream (pinned commit), creates a venv, installs torch + deps.
"$SCRIPTS/setup_ctrlregen.sh"

# Standalone removal (default checkout: ~/noai-watermark).
NOAI_WATERMARK_DIR=~/noai-watermark \
~/noai-watermark/.venv/bin/python "$SCRIPTS/clean_ctrlregen.py" shot.png -o shot.ctrlregen.png

# From the normal image pipeline (metadata strip first, then CtrlRegen, then an
# optional reverse-SynthID before/after score when REVERSE_SYNTHID_DIR is also set).
NOAI_WATERMARK_DIR=~/noai-watermark \
~/noai-watermark/.venv/bin/python "$SCRIPTS/clean_image.py" shot.png \
  -o shot.cleaned.png --remove-pixel ctrlregen
```

**Intensity is conservative by default** (`--ctrlregen-intensity 0.25`), because higher intensity removes more watermark but regenerates more of the image. Documented presets: `0.15` minimal / `0.25` default / `0.35` balanced / `0.5` aggressive / `0.7` max (backend default is 0.5). `--ctrlregen-steps` defaults to 50 (effective denoising steps ≈ steps × intensity).

CtrlRegen is a 512×512 Stable Diffusion 1.5 ControlNet. The backend resolves this for arbitrary inputs: ≤512 px is a single pass (center-crop/resize to 512, regenerate, resize back); larger images get automatic overlapping tiling (512 px tiles, 192 px overlap), width/height aligned to multiples of 8, then cosine-blended seams. Either path resizes the output to the original size and color-matches it to the original. Very large images (e.g. 4K) produce many tiles, so runs scale with tile count. Pre-downscale large inputs when practical; tile size and overlap are hardcoded upstream and are not exposed as flags.

Expect ~10 GB of model downloads; a GPU is strongly recommended and CPU runs are slow. Some upstream models are gated, so export `HF_TOKEN` (env only — never argv). `clean_ctrlregen.py` refuses to auto-install dependencies; run `setup_ctrlregen.sh` first. There is no local detector for StegaStamp/Tree-Ring/StableSignature, so the only local signal is the reverse-SynthID score (a surrogate). When available, `clean_image.py --remove-pixel ctrlregen` reports that score before/after; the official Google SynthID check remains the final authority. Docker: `make docker-ctrlregen-build`, then run with `-e HF_TOKEN=…` as an unprivileged user.

### MarkLLM text-watermark verification

For **controlled experiments**, an optional external harness wraps [`THU-BPM/MarkLLM`](https://github.com/THU-BPM/MarkLLM) (Apache-2.0) to watermark test text and re-detect it after a Layer B rewrite — e.g. prove that a KGW (Kirchenbauer) or SynthID-Text mark disappears under your rewrite. It is a **verification harness, not an oracle**: MarkLLM detection is only valid against the *same* scheme config + keys used at generation, and it cannot certify a vendor detector will fail.

The backend is **not bundled**. `setup_markllm.sh` clones upstream at a pinned commit, creates a venv, and installs pinned deps (torch + transformers); the scoring model (default `facebook/opt-1.3b`, Apache-2.0) downloads from Hugging Face on first run.

```bash
SCRIPTS=service/scripts

# Bootstrap (clones upstream, creates ~/MarkLLM/.venv, installs deps).
"$SCRIPTS/setup_markllm.sh"

# Generate watermarked + unwatermarked sample text under the KGW scheme.
MARKLLM_DIR=~/MarkLLM \
  ~/MarkLLM/.venv/bin/python "$SCRIPTS/detect_text_watermark.py" watermark prompt.txt \
    --scheme kgw -o wm.txt -o2 plain.txt

# Detect the scheme mark in a text file.
MARKLLM_DIR=~/MarkLLM \
  ~/MarkLLM/.venv/bin/python "$SCRIPTS/detect_text_watermark.py" detect wm.txt --scheme kgw --json
```

**Verification around a Layer B rewrite:** pass `--markllm-scheme` to `rewrite_text.py` (with `--markllm-dir`), and it records the MarkLLM detection before/after plus a `cleared` flag. **Detection-guided iterative rewriting:** Layer B rewrites iteratively and stops as soon as an attempt passes evaluation. Each evaluation round generates `--candidates` variants (default **1**, `WATERMARKS_REWRITE_CANDIDATES`) and `--max-loops` caps how many rounds run before the best-effort variant is returned (default **1**, `WATERMARKS_REWRITE_LOOPS`). Each variant is one rewrite call plus one evaluation, and a round exits early on the first attempt the evaluator reports as not watermarked. The evaluator is chosen by priority:

1. **MarkLLM** — same-config research detection, when `--markllm-scheme` is passed (with `--markllm-dir`). A vendor-detector slot is reserved above MarkLLM for Google's SynthID-text detector, which Google retired on its API in Aug 2026 — a future vendor endpoint can plug in there.
2. **bigram-Jaccard lexical divergence** — when no detector is configured; no pass/fail verdict, so every attempt is generated and the most lexically diverged one is selected (the original behavior).

`--json-stats` reports the evaluator, attempts made, pass/fail, and per-attempt records (lexical divergence, selection score, detector score vs threshold, and a `markllm.before/after/cleared` block). A detector that is unconfigured, times out, or errors yields an `"available": false` entry with an `error` reason and never fails the rewrite — that attempt simply cannot pass, and the loop falls back to lexical-divergence selection. When the max is exhausted without a pass, the least-watermarked (lowest score) attempt is returned as best-effort with a note. If the backend is unconfigured or its deps are missing, the rewrite proceeds and the report notes verification was unavailable. A GPU is recommended; CPU runs work but are slow, and the model download is a few GB.

Hardening knobs: `--offline` on the adapter (or any MarkLLM run) loads the scoring model from the Hugging Face cache only — zero network egress; fails fast if not cached. Custom remote code is never executed (transformers `trust_remote_code` is never enabled). `WATERMARKS_MARKLLM_RLIMIT_AS=<bytes>` (env, POSIX) applies an address-space limit to the MarkLLM detector subprocess. Config files are capped at 1 MiB; the upstream checkout and the base image are pinned by SHA/digest. Docker: `make docker-markllm-build`.

### Keyed-Gumbel (Aaronson EXP) same-key verification

[ARBI's technical report](https://arbicity.com/news/ai-text-watermarking-for-self-hosted-ai/) describes the keyed-Gumbel ("exponential") text watermark — now shipping in the open-source arbi-serve engine (`ARBI_WATERMARK_KEY`) — where the sampler's noise is derived from a keyed hash of the last 4-token context window. Detection is a **model-free replay**: recompute `u = PRF(Hash(key, window), token)` from the text alone and test the Gamma tail, so it needs no GPU, model, or logits. This repo ships that detector as `detect_gumbel.py` (stdlib-only; the p-value is the exact Poisson-sum identity for an integer Gamma shape):

```bash
# Text mode (deterministic word/run tokenizer) — quick checks and rewrite-loop
# evaluation; exact replay against a real engine needs its tokenizer:
python3 service/scripts/detect_gumbel.py draft.txt --key 0x... --json

# Exact replay: pass the engine's token ids (JSON array or one per line).
python3 service/scripts/detect_gumbel.py ids.json --tokens --key 0x... --json
```

Same honesty caveat as MarkLLM: this is a **same-key replay** — valid only against the same key, tokenizer, and PRF layout used at generation, and a negative result establishes nothing. The HMAC-SHA256 layout here is an auditable instantiation, not bit-compatible with any specific engine kernel (see the module docstring for what to adapt for exact replay).

**Detection-guided rewriting:** pass `--gumbel-key` to `rewrite_text.py` (env: `WATERMARKS_GUMBEL_KEY`, preferred) and the iterative rewrite loop is driven by the same-key Gumbel replay — evaluator priority becomes gumbel > MarkLLM > lexical divergence — with a `gumbel.before/after/cleared` report. The key never appears in stats or logs. Self-hosted operators who hold their engine's key can verify a rewrite cleared a Gumbel mark; everyone else treats Layer B as best-effort only.

### SynthID-text removal benchmark

[`bench_synthid_text.py`](service/scripts/bench_synthid_text.py) measures how effectively a Layer B rewrite clears SynthID-text-class watermarks and at what cost. It generates watermarked + unwatermarked samples with the MarkLLM SynthID scheme (same-config detection, sanity-gated), runs your rewrite variants (tactic × max rewrite attempts; the loop stops early on pass) plus controls (no-removal, Layer-A-only, optional re-stamp check), and writes a shareable `report.md` / `results.json` / `results.csv`. Full guide: [`docs/synthid-text-benchmark.md`](docs/synthid-text-benchmark.md).

Requires a MarkLLM checkout (`setup_markllm.sh` / `MARKLLM_DIR`) and a rewrite backend. **The rewriting model is an LLM you configure** — the same `rewrite_text.py` backend the skill uses. MarkLLM's default `facebook/opt-1.3b` (`--markllm-model`) is only the watermark generator/detector; it never rewrites. Configure the rewrite model via env vars or benchmark flags:

| Env var | Benchmark flag | Default | Meaning |
| --- | --- | --- | --- |
| `WATERMARKS_REWRITE_BACKEND` | `--rewrite-backend` | `ollama` | `ollama` or `openai-compatible` |
| `WATERMARKS_REWRITE_MODEL` | `--rewrite-model` | *(required)* | The LLM that performs the rewrite (e.g. `llama3.2`, `deepseek-v4-flash`) |
| `WATERMARKS_REWRITE_BASE_URL` | `--rewrite-base-url` | `http://127.0.0.1:11434` | Endpoint; the Ollama default is loopback |
| `WATERMARKS_REWRITE_API_KEY` | `--rewrite-api-key` | — | API key (env-only in the child process, never argv) |
| `WATERMARKS_REWRITE_ALLOW_REMOTE=1` | `--rewrite-allow-remote` | off | Required to send content to non-loopback endpoints |

```bash
# Ollama (loopback):
python3 service/scripts/bench_synthid_text.py --markllm-dir ~/MarkLLM \
  --rewrite-backend ollama --rewrite-model llama3.2

# OpenAI-compatible API (remote):
WATERMARKS_REWRITE_API_KEY=<redacted>
  --markllm-dir ~/MarkLLM --rewrite-backend openai-compatible \
  --rewrite-model deepseek-v4-flash --rewrite-base-url https://api.deepseek.com \
  --rewrite-allow-remote
```

Use a **non-origin model** for rewriting (do not rewrite with the same watermarked model that generated the text) or the rewrite can re-stamp the output; `--restamp-control` measures this.

### MarkDiffusion image-watermark harness

For **controlled experiments on images**, an optional external harness wraps [`THU-BPM/MarkDiffusion`](https://github.com/THU-BPM/MarkDiffusion) (Apache-2.0), a *generative watermarking* toolkit for latent diffusion models (it embeds marks — it does not remove them). We use it for three things:

1. **Verification harness** (like MarkLLM, but for images): watermark a test image with a scheme, run removal, and re-detect with the *same* scheme config — e.g. prove a Tree-Ring-class mark clears under your pipeline. It is a **verification harness, not an oracle**: detection requires the generating model (and keys for key-based schemes), so it cannot certify a vendor detector will fail on an arbitrary image.
2. **Optional pixel-removal engine**: its `DiffusionPurification` regeneration attack is exposed as `clean_image.py --remove-pixel diffusion`, an alternative to CtrlRegen. It is **blind** regeneration (no ControlNet conditioning), so it drifts image content more than CtrlRegen — conservative intensity default (`0.3`), treated as a fallback/comparison, never a guarantee.
3. **Local same-scheme detector** for Tree-Ring-class marks, partially filling the "no local detector for StegaStamp/Tree-Ring/StableSignature" gap (it covers Tree-Ring/Ring-ID/Gaussian-Shading etc., not StegaStamp / StableSignature / SynthID-media).

The backend is **not bundled**. `setup_markdiffusion.sh` creates a venv and installs `markdiffusion==1.0.2` from PyPI (pinned), with torch installed from the right platform index; `--checkout` installs an editable clone at a pinned commit instead. The Stable Diffusion model (default `huanzi05/stable-diffusion-2-1-base`) downloads from Hugging Face on first run.

```bash
SCRIPTS=service/scripts

# Bootstrap (PyPI pin default; creates ~/markdiffusion/.venv, installs deps).
"$SCRIPTS/setup_markdiffusion.sh"

# 1. Generate a Tree-Ring watermarked image (+ unwatermarked control).
echo "a red fox in snow" > /tmp/prompt.txt
MARKDIFFUSION_DIR=~/markdiffusion \
  ~/markdiffusion/.venv/bin/python "$SCRIPTS/markdiffusion_harness.py" watermark \
    /tmp/prompt.txt -o wm.png -o2 plain.png --scheme tr --json

# 2. Remove with the DiffusionPurification regeneration attack.
MARKDIFFUSION_DIR=~/markdiffusion \
  ~/markdiffusion/.venv/bin/python "$SCRIPTS/markdiffusion_harness.py" purify \
    wm.png -o wm.purified.png --purification-intensity 0.3 --json

# 3. Re-detect with the SAME scheme config.
MARKDIFFUSION_DIR=~/markdiffusion \
  ~/markdiffusion/.venv/bin/python "$SCRIPTS/markdiffusion_harness.py" detect \
    wm.purified.png --scheme tr --detector-type l1_distance --json
```

Or run purification as part of the normal image pipeline:

```bash
MARKDIFFUSION_DIR=~/markdiffusion \
  ~/markdiffusion/.venv/bin/python "$SCRIPTS/clean_image.py" shot.png \
    -o shot.cleaned.png --remove-pixel diffusion
```

Hardening knobs mirror the MarkLLM harness: `--offline` loads the model from the Hugging Face cache only (zero network egress, no remote code), `HF_TOKEN` is env-only (never argv), algorithm configs are capped at 1 MiB, and the subprocess gets the same higher resource caps as CtrlRegen. Docker: `make docker-markdiffusion-build` (installs a CPU torch; CUDA users should run `setup_markdiffusion.sh` on the host instead). Model downloads still hit the HF hub on first run.

## Safety, ethics, and limits

See [`skills/remove-ai-marks/references/ethics.md`](skills/remove-ai-marks/references/ethics.md). For privacy and research on **your** content — not academic fraud or false "human-written" claims.

**Responsible use:** This project is for content you own or are authorized to process. Users must adhere to local regulations and use it responsibly. The developers disclaim any liability for potential misuse by users.

What this project will not do for you:

- **Certify undetectability.** No tool here can promise a vendor detector will fail. Local checks are same-config research harnesses; the vendor checkers in [Checking your work](#checking-your-work) are the only verdicts that count, and they only cover their own vendors.
- **Clear soft-bound C2PA.** An in-content watermark that re-links a remote Content Credentials manifest after the metadata is stripped is out of scope.
- **Clean audio/video watermarks.** Waveform-domain marks are untouched; only container metadata is stripped.
- **Rewrite chat messages.** Hooks cover files the agent writes; nothing here filters what the model says in chat.

## Related projects

Third-party projects that wrap or complement this repository, listed for discoverability only. **They are not maintained, endorsed, or supported by this project.** This project does not review their code, vouch for their behavior or guarantees, or take responsibility for anything you install or run from this list. Each project is governed by its own license, maintainers, and documentation — read those before using it.

- **[MetaClean](https://github.com/Moresyl/metaclean)** — independent MIT-licensed Rust/Tauri desktop GUI (Windows, macOS, Linux) for drag-and-drop metadata cleaning. Separate codebase; does not call this repo's service.
- **[unmark-web](https://github.com/ivanusto/unmark-web)** — independent MIT-licensed static web client; removes invisible Unicode in the browser and can optionally call this repo's HTTP service for formats it does not handle locally.
- **[DropMarks](https://github.com/Nicktili72/dropmarks)** — independent MIT-licensed macOS SwiftUI app; calls this repo's `inspect_file.py` / `clean_file.py` (and optionally `rewrite_text.py`) via a vendored snapshot.
- **[unmark-checker](https://github.com/Yurakonoplya/unmark-checker)** — independent MIT-licensed measurement harness; plants a SynthID-Text-class mark with your own key and scores what a removal left behind. Ships a runner (`integrations/watermarks-remover/run.py`) that hands a marked sample to this repo through `/clean` or the CLIs and reports the detector score next to how much meaning, facts, and length survived. It only measures; it never removes anything.
- **[Simple Unmark](https://simpleunmark.com)** — privacy-preserving web app for text (no install or server setup), with an optional confidential mode in a trusted execution environment. Independent project with an [open-source core](https://github.com/SimpleUnmark/confidential).
- **[CleanMarks](https://github.com/MobiusIndex/cleanmarks)** — independent MIT-licensed self-hosted Docker web UI embedding this project's image as its engine, with drag-and-drop, batch upload, before/after comparison, and optional Layer B presets.

To register a project here, open a PR adding a short entry — project name, what it wraps or adds, and a link to its own repository. Keep entries brief and factual; do not claim compatibility with, or endorsement by, this project. A listed project should build on or integrate this repository — for example, by calling its service or reusing its detection engine — rather than merely address the same problem independently. Please avoid names that start with or closely resemble `watermarks-remover` — look-alike names make it hard to tell which project is which.

## Developing and testing

```bash
python3 -m venv .venv && .venv/bin/pip install pytest
.venv/bin/python -m pytest          # or: make test
make smoke                          # quick CLI smoke on fixtures
```

Maintainers: `make plugin-validate` runs `claude plugin validate . --strict` against both manifests; `tests/test_plugin_manifest.py` covers the same files without needing the CLI.

## Release notes

### v0.7.1

- **Local PDF tool setup.** `make pdf-tools` installs `qpdf` + `exiftool` (apt on Debian/Ubuntu, Homebrew on macOS) so a local `make serve` run gets the full PDF strip instead of best-effort; `make serve` warns when either tool is missing.
- **Repository links.** All badges, release links, install commands, manifests, and image publishing targets point at this repository.

## License

MIT — see [LICENSE](LICENSE).

## Sources and further reading

- [How Claude marks AI-generated content](https://support.claude.com/en/articles/16266773-how-claude-marks-ai-generated-content) (Anthropic)
- Mistral AI, [*Keyrings and TextOrca*](https://mistral.ai/news/keyrings-textorca-watermark/) and [*Content authenticity and detection tools*](https://mistral.ai/news/content-authenticity/) (output marking, 2 December 2026)
- Dathathri et al., [*Scalable watermarking for identifying large language model outputs*](https://www.nature.com/articles/s41586-024-08025-4) (SynthID-Text, Nature 2024)
- [C2PA](https://c2pa.org/) / [c2patool](https://github.com/contentauth/c2pa-rs/tree/main/cli)
- Kirchenbauer et al., [*A Watermark for Large Language Models*](https://arxiv.org/abs/2301.10226)
- Evseev, D. (Arbitration City), [*Accurate, Costless, and Invisible AI Text Watermarking for Self-Hosted AI Inference*](https://arbicity.com/news/ai-text-watermarking-for-self-hosted-ai/) (keyed-Gumbel watermarking, August 2026)
- [THU-BPM/MarkLLM](https://github.com/THU-BPM/MarkLLM) (unified toolkit for evaluating LLM watermarking algorithms)
- Pan et al., [*MarkDiffusion: An Open-Source Toolkit for Generative Watermarking of Latent Diffusion Models*](https://arxiv.org/abs/2509.10569) — [code](https://github.com/THU-BPM/MarkDiffusion), [docs](https://markdiffusion.readthedocs.io)
- Zhang et al., [*Watermarks in the Sand: Impossibility of Strong Watermarking for Generative Models*](https://arxiv.org/abs/2311.04378v5) (ICML 2024)
- Sander et al., [*Watermarking Makes Language Models Radioactive*](https://arxiv.org/abs/2402.14904)
- [google-deepmind/synthid-text](https://github.com/google-deepmind/synthid-text) (research reference; not used for detection here)
- [aloshdenny/reverse-SynthID](https://github.com/aloshdenny/reverse-SynthID) (research reference)
- Liu et al., [*Image Watermarks are Removable Using Controllable Regeneration from Clean Noise*](https://arxiv.org/abs/2410.05470) (ICLR 2025) — the pixel-regeneration method the optional CtrlRegen backend implements — [code](https://github.com/yepengliu/CtrlRegen)
- [mertizci/noai-watermark](https://github.com/mertizci/noai-watermark) (CLI/Python toolkit for SynthID/StableSignature/TreeRing removal and AI metadata stripping)
- Institute of AI PM, [*AI Content Provenance and Watermarking: The PM's Guide to C2PA and SynthID*](https://www.institutepm.com/knowledge-hub/ai-content-provenance-watermarking)
