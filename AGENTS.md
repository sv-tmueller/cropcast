# CropCast

macOS menu bar app that mirrors a 16:9 region of a physical display onto a
virtual display so it can be shared as a "screen" in Teams. Read
`docs/architecture/overview.md` and
`docs/superpowers/specs/2026-10-22-cropcast-design.md` before working.

## Useful commands

- Install: N/A (no third-party dependencies; SwiftPM only)
- Build a package: `swift build --package-path <package-dir>`
- Test a package: `scripts/swift-test.sh <package-dir>` (root package: `scripts/swift-test.sh .`)
- Build the app bundle (once the root package exists): `make app`

Toolchain: Swift 6 with Command Line Tools only. There is no Xcode, so no
`xcodebuild` and no XCTest. Use Swift Testing (`import Testing`), and always
run tests through `scripts/swift-test.sh`. Plain `swift test` cannot find
the framework.

## Conventions

- Each module under `Packages/<Name>` is its own SwiftPM package
  (`swift-tools-version: 6.0`, `platforms: [.macOS(.v14)]`, Swift 6 language
  mode). Modules never import each other.
- Keep pure logic (geometry, coordinate conversion, placement) in plain
  functions/structs with unit tests. Keep AppKit/ScreenCaptureKit glue thin.
- Each module has a `README.md` with a manual verification checklist for what
  unit tests cannot cover (GUI, permissions, Teams).
- Conventional commits. Keep each plan on its own branch and limited to one package.
- Do not edit another package's directory or the root `README.md` in a module plan.

## Sizing

size:S < 1h, size:M 1-3h (sub-plan first), size:L/XL must be split.

In Claude Code invoke `/orchestrai:tm-advisor`. In Codex select
`orchestrai:tm-advisor`. Both hosts use the local flow below. Keep the
project rules, safety gates and checks above. Keep GitHub settings and CI
unchanged.

## Local flow

- Flow: local
- Integration branch: dev
- OrchestrAI workflow: autonomous-v1

Use the installed OrchestrAI workflow for new milestones. Thomas approves
the design once. Run plans in order within each milestone, review and test,
then integrate verified milestones into dev one at a time. Ask Thomas before
releasing the exact pending changes to main through a checked milestone PR
with a merge commit. Never push directly to main. Keep in-flight legacy
plans on their original rules.

Use Superpowers brainstorming, writing-plans and Native executing-plans.
Keep plans to 1 to 3 human hours. Record the starting SHA as `Review base:`.
Commit designs in docs/superpowers/specs/ and plans in docs/superpowers/plans/.
Use the plugin's milestone and plan worktrees.

- Models: the session's model is the higher tier. Dispatch the builder check and the reviewer on it. Dispatch the developer one tier lower (Fable to Opus, Opus to Sonnet). Never dispatch anything on a model above the session's.
- Effort: medium for the session and every sub-agent.
- Developer, reviewer and builder check are general-purpose sub-agents. Never use the agent types named developer or reviewer: they belong to the old flow.
- The developer sub-agent executes the whole plan with superpowers:executing-plans. One developer run per plan, never one per task. More than one developer only for "Parallel groups" that Thomas confirmed in the plan: at most three, disjoint files, one worktree each, merged by the reviewer.
- The developer stops after the last task's ledger line and reports. It does not run the final review, the fix pass, the ledger cleanup or superpowers:finishing-a-development-branch.
- The reviewer may edit. It fixes findings that pass the gate below itself, each with a failing-then-passing test, commits them, and runs the check suite once at the end. It does not refactor, rename, or restyle.
- Wrong direction: if the build does not do what "Done means" asks, or a fix would mean rewriting a task, the reviewer fixes nothing, reports, and stops. Thomas decides.
- The reviewer's report lists every fix with its test, and everything it left alone.
- The final review covers Review base..HEAD only.
- Push the plan branch to origin after each completed task. It is not a shared branch.
- At finish: keep the plan branch and push it. No PR. Do not show the finish menu.
- Before deleting the ledger: append "## Outcome" to the plan file (rulings, deferred minors, not verified) and commit it.
- Read GitHub issues only when Thomas requests inbox triage. Preview, hold uncertain items, and get approval for exact backlog lines before saving. After integration into remote dev, preview eligible numbers and confirm before closing that exact list on a separate request.
- Notes from trying the build live in docs/feedback.md; read it before proposing work.

Read docs/milestones/<id>.md or the legacy docs/milestone.md before
proposing work. Agree whether an idea belongs here, in docs/later.md or
in a new milestone.

Scope rules:

- Every design states "Done means" (a short checklist) and "Not now" (what is left out on purpose).
- Build to "Done means" and stop. Do not improve beyond it.
- Anything noticed on the way that "Done means" does not need goes to docs/later.md as one line and is not worked on in this plan.
- Tests: write the tests "Done means" needs. No tests for cases outside it.
- Docs: write the docs "Done means" needs. Do not correct or extend other docs in this plan; note them in docs/later.md.
- Review Focus in a plan: at most two lines, only for crashes or lost data.
- In the final review, only findings that break "Done means", crash, or lose data enter the fix pass. Everything else goes to docs/later.md. Do not re-grade other findings upward.
- A ruling may narrow the work or keep it the same size. A ruling that would widen it is a stop: report and ask.
- If the same check fails after two fix attempts, stop and report instead of digging.

Commit the design, plan, implementation and
outcome on the plan branch. Run the project's applicable checks. Write
failing tests first for changes to logic. Keep the task ledger local.
If feedback notes do not exist yet, start them with the first trial.
