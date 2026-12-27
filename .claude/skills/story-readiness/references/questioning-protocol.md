# Questioning Protocol

There is **no limit** on question count. Continue until no unknown remains. Asking twelve questions is correct; guessing once is a failure. A detail that cannot change scope, a scenario, the data, the screen or a security boundary is a stated assumption, not a question.

A command that sets its own limit keeps it: `/sdd:clarify` asks what its file allows. Then ask the highest-impact questions first and list the rest as open.

## Language

Write every question so a 4th grader can read and answer it. The unknown is technical; the person answering may not be. Decide the technical choice yourself, then ask about its real-world effect.

- Short sentences, one idea each.
- Everyday words: "log in", not "authenticate"; "save", not "persist"; "check", not "validate".
- No jargon in the question or the options: no `schema`, `cache`, `endpoint`, `mutation`, `enum`, `nullable`, `webhook`.
- An unavoidable term gets a plain explanation with the real term in brackets: "who is allowed to see this page (we call this access control)".
- The user must not need to look anything up to answer.

## Structure of Every Question

- [ ] A plain question ending in `?`: one question, one decision
- [ ] 2 to 4 concrete options taken from the story and the codebase, no `<placeholders>`
- [ ] A one-line consequence on each option
- [ ] Exactly one option marked `(Recommended)`, the safest one, listed first
- [ ] A one-line reason for the recommendation

## Delivery

**Primary:** the `AskUserQuestion` tool, up to 4 questions per call, with the recommended option first and `(Recommended)` in its label. The user can always type another answer.

**Fallback** (running as a subagent, or the tool is unavailable): list the questions in the report and **end your turn**. Do not continue on assumed answers.

## Examples

```
✗ REJECT: "Should the endpoint enforce idempotency semantics on retry?"

✓ ACCEPT: "If the user taps Send twice by mistake, what should happen?"
   A) Only send once. The second tap does nothing. (Recommended)
      — Safest. The user never gets two messages by accident.
   B) Send twice, one message per tap.
      — The user may pay or be charged twice.
   C) Show an error on the second tap.
      — Clear, but the user may think the first one failed.
   Why A: the story says a user may only have one active code at a time.
```

```
✗ REJECT: "Should deletes be soft or hard?"

✓ ACCEPT: "When someone deletes an item, what should happen?"
   A) Hide it, but we can still get it back later. (Recommended)
      — Nothing is lost by mistake.
   B) Remove it for good. It cannot be brought back.
      — Uses less space, but a mistake is permanent.
   Why A: the story says an admin may need to undo a change.
```

## Must Ask About

| Topic | Why it cannot be guessed |
|---|---|
| Who may see or do each thing, when the story is silent | A wrong guess is a security hole |
| The exact message for each failure scenario, when nothing quotes it | It is a promise to the user |
| What an empty list, a slow load or a failed load shows | Every async view needs all three |
| Where a screen's data comes from: pretend information or the live server | It changes the whole build |
| The live API's address and response shape, when live data is chosen | An invented API fails at integration |
| Fields the data model does not define, and where new data is stored | Changing them later needs a migration |
| Data the story needs that another service owns | It needs that owner's API or events |
| Extend an existing module or create a new one | It changes the structure |
| Two story sections that can be read as disagreeing | Only the author can settle it |
| A pattern the story seems to need that no rule or skill allows | It sets a precedent |

## Must Not Ask About

- Anything the story already answers, including a reading it gives for an open question
- Anything the codebase already establishes
- Anything a skill or project rule decides
- Endpoint paths, methods, response shapes, routes, component names and file paths: these go in the design proposal for the user to confirm

**Asking a settled question again is a protocol violation.**

## On Receiving Answers

1. Restate each decision in exactly one line.
2. Carry the list forward as **Resolved Decisions** to every later phase and agent, so no one asks again.
3. In an SDD feature, record them in the `Clarifications` section of `spec.md` through `/sdd:clarify`.
