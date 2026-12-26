# Intake: what `/orchestrate` reads

Three inputs come from the Sprint Planner: the sprint plan, the user stories and the use cases. `.claude/kit/kit stories <sprint plan>` reads all three and checks them; nothing here is left to judgment.

## Sprint plan

One Markdown file, for example `requirements/sprints/sprint-12.md`:

```markdown
# Sprint 12: Order archive

Stories: requirements/user-stories
Use cases: requirements/use-cases

1. US-003
2. US-001 Archive a paid order
3. US-004
```

| Part | Rule |
|---|---|
| Title | The first `# ` heading. Without one, the file name |
| `Stories:` | Folder of the story files. Optional; default `requirements/user-stories` |
| `Use cases:` | Folder of the use case files. Optional; default `requirements/use-cases` |
| Build order | Every list line that starts with a story id, top to bottom. `1.`, `-`, `*` and `- [ ]` all count. Text after the id is ignored |

**The order of the list is the order of building.** The gateway never reorders it. Without a plan file, `/orchestrate US-003 US-001` builds those stories in that order from the default folders.

## User story

One file per story, named `US-<number>-<title>.md`, anywhere under the stories folder. The format is the one `/user-story` writes. The gateway reads these fields:

| Read | From | Used for |
|---|---|---|
| Title | the heading `# US-003: Archive a paid order` | reports |
| `Status` | the field table | `Done` means built already: the story is skipped and may be needed by others |
| `Dependencies` | the field table: story ids, or `None` | the stories this one **needs** |
| `Use Cases` | the field table: use case ids, or `None` | the use cases this one **realises** |
| `Story Points` | the field table | shown at approval |

```markdown
| Field | Value |
|---|---|
| Story ID | US-003 |
| Story Points | 3 |
| Status | Ready |
| Dependencies | US-001 |
| Use Cases | UC-01, UC-02 |
```

The rest of the story (narrative, rules, scenarios) is read by `story-readiness` and by `/sdd:specify`, not by the kit.

## Use case

Use cases in IEEE 830 form live under the use cases folder. An id is found in either place:

- a file whose name starts with the id: `UC-01-archive-order.md`
- a heading that starts with the id, in any Markdown file of that folder: `### UC-02: Restore an archived order`

So one file per use case and one requirements document with many use cases both work. The document `/srs` writes goes in this folder when its use cases are to be traced.

## Checks

`kit stories` exits with 1 and lists every problem when:

| Problem | Meaning |
|---|---|
| `has no story file` / `has N story files` | an id in the plan has no file, or more than one |
| `is listed N times in the sprint plan` | the same story twice |
| `is placed before US-x, which it needs` | the order conflicts with a `Dependencies` link. The plan is not reordered: the Sprint Planner fixes it |
| `needs US-x, which has no story file` | a link to a story that does not exist |
| `needs US-x, which is not in this sprint and not Done` | the needed story is neither built nor planned before this one |
| `realises UC-x, which has no use case` | a link to a use case that does not exist |
| `circle of stories that need each other` | US-a needs US-b needs US-a |
| `the sprint plan lists no stories` | no list line starts with a story id |

While one problem is open, no run starts and no code is written.

## Output

```text
sprint: Sprint 12: Order archive
plan: sound, 3 stories in build order
stories[3]{order,id,title,status,points,needs,use_cases}:
  1,US-003,Create an order,Ready,3,none,UC-01
  2,US-001,Archive a paid order,Ready,3,US-003,UC-01 UC-02
  3,US-004,Restore an order,Draft,2,US-001,UC-02
```
