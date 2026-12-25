Run the weekly freshness pass. It keeps the system, its products and its ideas current, and puts up at most one card. It changes nothing itself except filing tasks and writing Notes.

The rule for everything below: a routine upgrade is silent. Only a choice that Denys alone makes becomes a row, and every row carries a recommendation and a reason. A quiet week sends nothing: no card, no note.

## 0. Gate and Notes

Read this rule's Notes first. They hold the date of the last run, the rows that waited past the cap (oldest first), and the source versions the monthly rules read (commit hashes, dates). "Since the last run" means after that date; with no Notes, use the last 7 days.

Today's date is in Europe/Berlin. Section 2 runs only on the first Monday of the month (the 1st to the 7th); every other week skip it with no note. Section 5 runs only on the first Monday of January, April, July and October, and never before 5 April 2027: the per-product plans SCR-137 to SCR-140 are open, so 4 January 2027 is skipped. Skip it with no note on every other Monday.

Core tools, for sections 3 and 4: OpenClaw, Infinitary and Claude Code. Angular, .NET and individual libraries are not core: the system follows frontend and backend practice in general, not specific libraries.

## 1. Trends, weekly

Read the scout's candidate files for the last 7 days: `/var/lib/lifekit/state/scout-candidates/YYYY-MM-DD.txt` on lifekit-vps, one tab-separated line each (lens, source, link, title). Where a line also carries the feed's summary or category, judge by them too, not the title alone. Read them in place; fetch none of their sources.

Judge the candidates by the shared scout contract in the memory vault's `system/ideas-scout.md`, not by a goals line alone. For each candidate, read its lens page under `system/scout/` for its Counts and Never counts, then apply the contract's steps in order: the relevance test (the lens's Counts, or the lab rule), the shared never list, and the attention test (would we do or decide something differently). Drop a candidate that fails a step, silently. An item that passes and only informs is never a row: it stays in Kit's brief. A row is an item the fleet could try or change, and its recommendation is the smallest step, the contract's Proposal line. Read the memory vault's `system/goals.md`: a row serves a line of it (the vision's layers and principles, a roadmap step, a project's disposition or a personal goal), and an item that serves none is not a row and stays in Kit's brief. Count the candidates read, the ones that passed the contract and the rows for the cost line. A candidate of a lens whose page has a Refreshes section is never a row and is not judged by the contract: file one task in the memory project to refresh the page that section names, by that page's Refresh section, listing the candidate links, unless an open task already does. Count those candidates apart on the cost line.

Kit's Monday AI brief already carries the news from the same candidates, so a row here is never news. Each row names:

1. The goals.md line it serves, quoted briefly.
2. The change: what would be tried or adopted, where, and by whom (a task, a direction).
3. Apply or skip, with a reason that fits the line. Adopt before build: prefer an existing tool or a maintained one used unchanged.
4. The candidate link as evidence.

Collapse candidates about one thing into one row.

## 2. Rules, first Monday of the month

Propose changes to the fleet's rules. At most 3 rows in all, the best evidenced first. Fewer is better.

**Step 1: our task record first.** Use the tasks tool on every project. Look only at what changed since the last run, and take a proposal only when it clears one of these bars:

- A problem fixed in two or more tasks. Name the class, not the cases.
- A captain correction or rejection on a card: a changed pick, a "no", an answer that overrode the crew's recommendation.
- A rule broken twice: the same direction, AGENTS.md line or runbook step missed in two tasks.
- A line that never mattered: a rule no task, card or report cited or tripped over in the period. Read the rule text before proposing its removal.
- A repeated yes: the same kind of consent ask, the same action on the same kind of target (such as an install of a merged change on lifekit-vps, or an add or change in one of the captain's own repositories), answered yes three or more times in the period since the last run, in two or more tasks, with no refusal, hold, narrowed or changed pick among them. Such a row proposes a standing direction in the captain's voice that names the kind of ask, where it applies and what still asks. It ranks after any rule broken twice. Never propose one for a plan approval, a direction choice, a sign-in, a secret, a payment, a deletion, a step with no proven undo or a public write, nor for a kind a standing direction already covers. Its evidence names the task keys of the yes answers, and step 4 sends an approved one to the first mate.

If the Claude Code session transcripts of crew work are readable on this computer, `backpass scan` (kunchenguid/backpass, Node 22.5 or later) may add evidence for a project's AGENTS.md or CLAUDE.md. It reads only transcripts, so treat its edits as evidence for the AGENTS.md layer only, and never run `backpass apply`.

**Step 2: outside sources second.** Read each source only for what changed since the last run, and judge it only after step 1 has produced its proposals.

- Anthropic's Claude Code docs (code.claude.com/docs): pages whose text changed. Not the changelog: the scout already fetches it.
- agents.md: changes to the format.
- Infinitary's release notes (the installed version and any release since the last run). Section 4 reads the same notes: read them once.
- kunchenguid/kun OPINIONS.md: the commits to that file since the last read hash. The vault's CORE rule 1 names Kun as the default.
- The scout's candidates for the harness and agentic lenses: this month's candidate files from section 1, in place of any digest or judged list. Fetch none of their sources.

**Step 3: proposals.** Each gives:

1. Evidence: two task keys, or one dated source link.
2. Layer, on the rule-homes ladder, highest that holds: built in, Everywhere direction, guard hook, gold standard, project direction or settings, project AGENTS.md. Keep each rule once. Check that the rule is not already kept at another layer.
3. Wording before and after, quoted. For a removal, the after is "removed".
4. How it would be checked: the test, hook, CI check or measure that shows it worked.

Shape by kind: a rule broken twice is proposed as a check or a hook, never as more words. A line that never mattered is proposed for removal. An outside practice comes only as a dated trial: a measure, a bar, an undo and an end date at most 14 days out. It is never a default, because plausible instructions can make agents worse.

**Step 4: follow-through.** For each approved row: a direction goes to the first mate to save in the captain's quoted words; anything else becomes an ordinary task in its project, filed with the proposal as its goal.

**Step 5: Notes.** Record the sources read and the commit or date read for each.

## 3. Dependencies, weekly

List the open Dependabot pull requests in every kept repository: the Continue and Freeze products on the goals page, and lifekit-hq/.github. Routine ones (patch and minor, checks green) merge themselves under the shared auto-merge; leave them alone and do not count them.

- Majors: file one task per repository for its majors, with its pull request links, unless an open task already covers them (search the task record first). A major of a core tool is not filed: it waits for that tool's release verdict from section 4.
- A red grouped pull request, or a patch or minor that has stayed red for more than a week: file a fix task for it.
- A row, only for a choice only Denys makes: a licence change, an end-of-life runtime, or a core-tool major. Recommend adopt, skip or later, with the reason.
- Security: a pull request or advisory marked as a security fix is never held for Monday. File its task at once in this run, rank its row first if it needs a choice, and name it in the card's first line.

## 4. Releases, weekly

Read this week's release-read verdicts. A core tool's release-read automation starts a read-only task titled `<Tool> release read: <tag>`, such as `Claude Code release read: v2.1.354`, and that task's report carries the verdict. Read the report, not that rule's Notes: a rule's Notes reach only its own crewmates.

Use the tasks tool on every project: list the closed tasks matching `release read:`, keep those whose title has that form (the search also matches goals) and that closed since the last run, and read each one's report by key. Its first line is `Verdict: adopt, skip or later - <reason>`; the rest says what changes for us and where, and any choice only Denys makes. None means skip this part.

Also read Infinitary's own release notes since the last run. A row only when a change applies to a goals.md line or to a kept repository; a patch release with nothing to adopt is silent. Each row names the release, what it changes for us, and adopt, skip or later with the reason.

## 5. Products, quarterly

Check each product on the **Continue** and **Freeze** lists of `system/goals.md`; skip **Retire** (its step owns it). Judge each from what already ran, and run nothing against it.

1. **Still used.** Its default branch's commits in the last 90 days, its latest deploys, and its own usage records (a deploy log, a sync run, a report it produced). A Continue product needs recent work; a Freeze product needs only that it still runs.
2. **Outdated or past end of life.** Read each runtime and framework version it pins (global.json, package.json engines, Dockerfile bases, CI setup steps) against endoflife.date: a part past end of life, or that reaches it before the next quarterly run, counts. Also read the product's latest `Standard` run on its default branch (the gold standard audit) for failed items; read the run, do not rerun the check.
3. **Vision.** Read its VISION.md against what it now does and against its goals.md line. It still holds when the Accepts and Resists lines describe the product as built.

A product that is used, current or upgradable by a routine bump, and whose vision holds is silent: record `keep` in Notes with the date. An end-of-life runtime that a routine upgrade clears is a section 3 matter or an ordinary task, not a row here.

Only a freeze, a retirement or a dropped part becomes a row:

- **Freeze** a Continue product that is no longer used, or whose vision no longer holds.
- **Retire** a product, Freeze or Continue, with no use in two consecutive quarterly runs.
- **Drop a part**: a module, connector or dependency that is past end of life with no maintained replacement, or unused while the product is.

Each row names the product, its goals.md line, the evidence for each of the three checks, and the recommendation (freeze, retire or drop) with a reason, and says what keeping it would cost. Skip leaves the product as it is; Later waits one quarter.

Apply files an ordinary task in the product's project; a retirement goes to the first mate as a direction, since the goals page's Retire list and roadmap own it.

## 6. The card

Collect the rows of sections 1 to 5 and the rows waiting in Notes. Put them on one decision card, one question per row: the row, its evidence, the recommendation and reason, and the options Apply, Skip and Later. Title it Freshness with the date.

- Cap: at most 8 rows (the most an automation card shows at once). Order: security first, then product rows on a quarterly first Monday, then rows tied to a goals.md line, then oldest first. Rows past the cap wait in Notes, oldest first, and lead their group next week.
- On the first Monday of a month the rules rows (at most 3) count inside the cap; on a quarterly one the product rows come first and the rules rows take what is left.
- Open the card with one sentence: how many rows, and whether any is security.
- No rows at all: send nothing, no card and no note.

For each answered row: Apply files an ordinary task in its project with the row as its goal, or goes to the first mate when it is a direction. Skip records nothing more. Later returns the row to Notes with the date, once; a row that waited twice is dropped.

## 7. Notes

Before ending, write to Notes: the run date; the rows put on the card and the captain's answers when known; the rows waiting, oldest first, each with the date it first waited; the sources read for section 2; for section 5, each product checked with its verdict (keep or the row) and the date; and one line on the run's cost (candidates read, pull requests listed, tasks inspected, rough tokens). Never record secrets or transcript text.
