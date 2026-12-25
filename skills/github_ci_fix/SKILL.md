# GitHub CI Fix

## Diagnose before changing

- Read the failing check's log first and quote the first real error line, not the tail summary.

- Classify the failure: code error, test assertion, dependency or version drift, flaky timing, or runner environment. Each class has a different fix; do not guess-edit.

- Reproduce locally when possible with the same command CI ran, and note the exact command and result.

## Fix on the branch

- Push fixes to the pull request's feature branch, never straight to main, and keep each fix commit scoped to one failure cause.

- Treat a flaky test by proving flakiness (rerun passes with no change) before touching it; never delete or skip a test just to go green without the user's explicit approval.

- Stop and report if the failure needs a secret, a billing change, or a workflow permission change; those are the user's to approve, never work around them.

## Verify and report

- Wait for the rerun result and report the check name, the root cause in one sentence, and the commit that fixed it.

- If CI stays red after two fix attempts on the same cause, stop and hand the user the log excerpt and your best hypothesis instead of looping.
