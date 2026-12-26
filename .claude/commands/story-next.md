---
name: story-next
description: >-
  Lists the user stories that can be built next: ready, not started, not on
  hold, and with every prerequisite done. Read-only. Use when asked what to
  build next, which stories are unblocked, or what a finished story unlocks.
  WHEN NOT: Checking whether one story is ready (use the story-readiness
  skill), writing stories (use /user-story), building the stories of a sprint plan in its order (use /orchestrate), or finding the next task of an SDD
  feature (read its tasks.md or use /sdd:implement).
argument-hint: "[optional: epic, app or discipline]"
---

# Next Stories

## Input

`$ARGUMENTS` — an optional filter: an epic or a part of the application.

## Steps

1. **Find the index.** Use the project's story index; otherwise `requirements/user-stories/INDEX.md`, the one `/user-story` writes. If there is no index, say so and stop.
2. **Read each candidate's own metadata.** When the index and the story file disagree, the file wins; report the difference.
3. **Keep a story when all of these hold:**
   - its status is `Draft` or `Ready`, or the project's equivalent of "spec current, not started"
   - every id under Dependencies is `Done` in its own metadata; `None` passes
   - neither the row nor the notes put it on hold
   - it matches the filter, if one was given
4. **Show them** in index order:

   | Story | Title | Type | Epic | Priority | Points | Dependencies |
   |---|---|---|---|---|---|---|

5. **Show what they unlock:** up to five blocked stories whose only missing prerequisites are in the table, one line each.
6. **Name problems you met:** a dependency on an id that does not exist, or two stories that wait for each other.
7. End with: "Check the one you pick with the `story-readiness` skill, then start it with `/orchestrate <story id>`."

If nothing qualifies, say which prerequisite blocks the most stories.

## Rules

- Read-only. Never change a story, its status or the index.
- Do not rank by your own opinion. Order and priority come from the index.
