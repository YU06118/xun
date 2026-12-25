# GitHub Review Comments

## Collect and triage

- List every unresolved review thread with its file, line, and the reviewer's ask in your own words before changing anything.

- Sort threads into: clear fix, question needing the user's decision, and disagreement to discuss. Never silently ignore a thread.

- Ask the user one at a time about threads that change settled design, naming, or numbers; fix the clear ones while waiting.

## Address each thread

- Make the smallest change that satisfies the comment, on the PR's feature branch, and reference the thread in the commit message.

- Reply on the thread with what changed and the commit hash; resolve only threads you actually addressed.

- When you disagree, reply with evidence (test result, spec line, measurement) and leave the thread open for the reviewer, rather than resolving it yourself.

## Close out

- Recheck that no unresolved thread remains unanswered, CI is green, and summarize for the user: fixed, answered, and still waiting on a decision.
