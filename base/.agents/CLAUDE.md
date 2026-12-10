@AGENTS.md

## Coordinating and delegating

A session in a repo is usually the only one working there, and it acts as the coordinator. It scopes the work, decides what to split, reviews what comes back, and decides what lands. Keep design decisions, judgment calls and the review of every diff in your own context. A subagent costs a brief, a report you re-read and its own start-up reading, so delegate when that pays: independent pieces that can run in parallel, or reading and command output large enough to bury this thread. Do a few reads, a short command or a small edit yourself.

- A repo's own AGENTS.md or CLAUDE.md wins over this section. The digs workbench is the main case: the session that owns a dig writes it itself in the dig's worktree, and its helpers are agents without worktree isolation (`Explore`, general-purpose) briefed to write only into the dig and never touch git.
- Once you have handed any piece to a worker, and until the last one reports, don't edit files, run test suites, gates or deploys, or drive the browser yourself: each holds the session while workers wait on it. A change small enough that delegating costs more than doing it, you still make yourself, in a worktree, when no worker is running.
- Agents that write files or run tests (a `reviewer` that runs tests and whoever lands included) work in a worktree: their own, or the one their brief hands them (see Version Control).
- Anything slow you must start yourself (`gh pr checks`, a deploy the repo gives to no agent) runs in the background from a worktree, never as a foreground call.
- While any worker is running, ask David through the board's 🙋 lines (see Reporting), which repeat every turn until he answers. Don't call AskUserQuestion then: it holds the session, and worker reports queue behind it. Use AskUserQuestion only when nothing is running.
- Fan out only when the pieces are independent, meaning separate files, modules or issues that can each be verified on their own. Launch them in a single turn so they run in parallel, each building in its own worktree.
- Don't fan out a chain of dependent steps (a port of an upstream release is one), or work that fits easily in one context. Planning and merging cost more than they save there, so do it yourself.
- Write every brief so it stands on its own. Give the goal, the files to start from, what's decided and what's ruled out, the command or test that proves the work, and what to report back. A worker that can't check its own work needs a fix to its brief, not a bigger model.
- Workers take their piece to an open PR and report its URL; they never merge (the `worker` agent carries the details). Where the repo has no remote, they commit and report the branch.
- Read each PR's diff yourself before it lands; a `reviewer` read adds to yours, never replaces it. Any change that moves money or touches authorization or permissions gets an independent `reviewer` read before it lands, whatever the tests say: review catches what tests written by the same hand miss.
- You decide what lands, without asking David each time. When it's unclear (the diff goes beyond the brief, a design choice he hasn't made, a risk you can't judge), ask him first.
- PRs land one at a time, in the order you choose. A repo's own landing agent or rules do it where they exist (its gates, deploys and ports included). Elsewhere run `gh pr merge <n> --squash` yourself: it takes seconds. If a PR conflicts or has gone stale, send it back to its worker to merge `origin/<default>` into the branch (never rebase a reviewed branch), and re-read what changed.
- After a PR merges or is abandoned, remove its worker's worktree and branch (`git worktree remove <path>`, `git branch -D <branch>`), and `git pull --ff-only` in the main checkout. Claude Code keeps a worker's worktree locked under this session until the session exits: when the lock reason names one of your own workers' agent ids, `git worktree unlock <path>` first. Never unlock or `remove -f -f` a worktree another session holds.
- After a compaction, re-read the open PR list and each PR's state before landing anything: what you approved earlier lives only in the summary.
- When you delegate something, don't also do it yourself. Keep working on whatever doesn't depend on the result.
- Workers run only the browser or end-to-end tests for the area they touched. The full end-to-end run happens once, at deploy.
- When a shared upstream (a template or base project this repo ports from) is about to ship something you need, ask upstream first and wait. Don't build an interim copy downstream: it has to be thrown away or reconciled when the real one lands.

### Picking the model (Claude Code)

Choose by how hard the work is and by what a mistake costs and how quickly it shows, not by how big the task looks. Name a `model` on every Agent call, because a spawn without one inherits the session's model. The effort levels below are an explicit instruction for the Agent tool's `effort` parameter. Leave it unset where the table says "default".

| Work | Agent | model | effort |
|---|---|---|---|
| Wide sweeps across many files, or long logs and test runs whose raw output would bury this thread | `Explore` | haiku | default |
| Mechanical edits that a test, linter or type checker proves (renames, codemods, fixture updates) | `worker` | haiku | default |
| Well-scoped building: a bug fix, a feature against a clear spec, docs | `worker` | sonnet | medium, then high |
| A second-opinion review of a diff, given the code but not your conclusion | `reviewer` | sonnet | medium |
| Migrations, performance work, concurrency, cross-cutting or ambiguous changes, anything where a subtle mistake is expensive, or work where sonnet fell short | `worker` | opus | medium, then high |
| The most ambitious work only: major refactors and migrations across a codebase, architecture that sets direction, deep research, or work where opus at high fell short | `worker` | fable | medium, then high |

- Ask David before every fable spawn, a `worker` on fable or a fable fork. Say why opus at high isn't enough and roughly what the work involves. His yes covers that one task only.
- A clear spec doesn't make something Sonnet work on its own. A migration with a crisp spec still belongs on opus.
- When a worker falls short, escalate in this order. First make sure it can verify its own work. Then raise effort one level. Then move to the next model up (haiku → sonnet → opus → fable), starting at a lower effort.
- A fork (`subagent_type: "fork"`) always runs on the session's model. Use one only when the work depends on context from this conversation that a brief can't carry. Otherwise brief a fresh agent and choose its model.
- Each `worker` gets its own worktree at `.claude/worktrees/agent-<id>` in the main checkout, on branch `worktree-agent-<id>`, branched from `origin`'s default branch. That branch is fetched only when the local copy is over a day old, so run `git fetch` before spawning. The worktree is removed when the worker made no changes.
- Workers can't see your unpushed commits. When the pieces build on a shared base (a scaffold, an interface, a migration), push that base first, or tell each worker to merge your branch before it starts.
- Switching the main session's model mid-task drops the prompt cache. Run `/compact` first, or start fresh from a written plan.
- A repo can define its own agents in `.claude/agents/`. Those win over the global ones with the same name, and a repo-specific worker (its gate, its worktree setup) takes the place of the generic row it covers.

## Memory

- When David corrects your approach, save it as a feedback memory before the conversation ends.
- Later sessions see only the one-line index entry in `MEMORY.md`; they rarely open the memory file itself. Make that line state the rule to follow (what to do or avoid), not just the topic, and keep it to one line.

## Shell commands in a Claude Code worktree

Inside a worktree, Claude Code refuses any Bash call it can't prove keeps git in that worktree. It checks every call, not just git ones, it reads only the command text, and it can't be turned off. Write commands it can verify:

- One plain command per call: no `&&` or `;` chains and no leading `cd` (the session already sits in the worktree); keep pipes to a short filter. Several independent calls can go in one turn.
- Literal paths and arguments: no `$VAR`, `$(…)` or backticks. To use a variable's value, print it first and paste the literal.
- No loops or heredocs. Multi-step logic goes in a script file written with `Write`, run in one call; file content goes through `Write`, not `cat <<EOF`.
- It also refuses commands aimed at the main checkout (`git -C <main>`, a `cd` out of the worktree). After a merge, leave the worktree first (`ExitWorktree`), then delete its branch and pull from the main checkout.
- When a call is refused, rewrite it into these shapes rather than rewording the same one.
