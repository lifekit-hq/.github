Run the monthly rules scout. It proposes changes to the fleet's rules and puts up at most one card. It changes nothing itself.

## 0. Gate

A rule can only repeat weekly, so this one fires every Monday. Work only when today's date in Europe/Berlin is the 1st to the 7th (the first Monday of the month). Otherwise end the run with no card, no task and no note.

Read this rule's Notes first. They hold the date of the last run and the source versions it read (commit hashes, dates). "Since the last run" means after that date; with no Notes, use the last 30 days.

## 1. Our task record first

Use the tasks tool on every project. Look only at what changed since the last run, and take a proposal only when it clears one of these bars:

- A problem fixed in two or more tasks. Name the class, not the cases.
- A captain correction or rejection on a card: a changed pick, a "no", an answer that overrode the crew's recommendation.
- A rule broken twice: the same direction, AGENTS.md line or runbook step missed in two tasks.
- A line that never mattered: a rule no task, card or report cited or tripped over in the period. Read the rule text before proposing its removal.

If the Claude Code session transcripts of crew work are readable on this computer, `backpass scan` (kunchenguid/backpass, Node 22.5 or later) may add evidence for a project's AGENTS.md or CLAUDE.md. It reads only transcripts, so it never sees cards or captain answers; treat its edits as evidence for the AGENTS.md layer only, and never run `backpass apply`.

## 2. Outside sources second

Read each source only for what changed since the last run, and judge it only after step 1 has produced its proposals.

- Anthropic's Claude Code docs (code.claude.com/docs): pages whose text changed. Not the changelog: the vault's scout timer already fetches it.
- agents.md: changes to the format.
- Infinitary's release notes (the notes of the installed version and of any release since the last run).
- kunchenguid/kun OPINIONS.md: the commits to that file since the last read hash. The vault's CORE rule 1 names Kun as the default.
- The vault scout's output, not its sources: read ~/fm-vps/data/scout/digest/ and judged.tsv on the VPS for the harness and agentic lenses. The timer already fetches Claude Code's changelog, claude.com articles, OpenAI news, Hacker News, Simon Willison, Reddit and Kun's GitHub activity. Fetch none of them.

## 3. Proposals

Bring at most 3, the best evidenced first. Fewer is better; a quiet period gets no card.

Each proposal gives:

1. Evidence: two task keys, or one dated source link.
2. Layer, on the rule-homes ladder, highest that holds: built in, Everywhere direction, guard hook, gold standard, project direction or settings, project AGENTS.md. Keep each rule once. Check that the rule is not already kept at another layer.
3. Wording before and after, quoted. For a removal, the after is "removed".
4. How it would be checked: the test, hook, CI check or measure that shows it worked.

Shape by kind:

- A rule broken twice is proposed as a check or a hook, never as more words.
- A line that never mattered is proposed for removal.
- An outside practice comes only as a trial: a measure, a bar, an undo and an end date at most 14 days out. It is never a default, because plausible instructions can make agents worse.

## 4. Card, then follow-through

Put all proposals on one decision card: one question per proposal, with its evidence, layer, before and after, and check, plus "Not now". Title it with the month. Nothing changes without the captain's yes on it.

For each approved proposal: a direction goes to the first mate to save in the captain's quoted words; anything else becomes an ordinary task in its project, filed with the proposal as its goal.

## 5. Notes

Before ending, write to Notes: the run date, the commit or date read for each source, the proposals made and the captain's answers when known, and one line on the run's cost (sources read, tasks inspected, rough tokens). Never record secrets or transcript text.
