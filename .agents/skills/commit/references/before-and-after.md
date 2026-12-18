# Before and after

Referenced from [SKILL.md](SKILL.md) section *Before and After*. Same distinction throughout: the
*before* line names what was edited, the *after* line names what changed for the project and for the
people and agents using it.

The examples are illustrative: they show the shape of a good message in selectrica's subject matter, not
commits that exist in its history or features it has.

## A whole message, from the user's seat

**A failed request did not say what went wrong.** The branch closed an issue that showed the screen, the
error, and why the error was useless to the person holding the phone. The first message was written from the
diff anyway:

```
fix(api): carry the server's message through the request error

A failed request wraps the response in an `ApiError`, so the wrapping must keep the server's reason; the decoding path dropped it for every status but 400.

- `ApiError` keeps the response body for every 4xx status, not only 400
- Errors with no body are reported by their status alone
- A request retried once reports the last attempt's error
- Add `ApiError.fromResponse`, which decodes the body with the error schema
- State the rule in `docs/feat/`, and pin it with unit tests
```

Every sentence is true, and a reader still cannot say what went wrong for whom. The summary is the
mechanism in the abstract; two bullets name internal types; one lists the documents and tests the diff
already shows. Written from what the issue reported:

```
fix(api): show why the server refused a change

Moving an issue to a status the workspace does not allow showed "Request failed" and nothing else. The person could not tell whether to retry, sign in again or pick another status. The cause: the error kept the server's message only for a 400 response.

- A refused change shows the server's own reason, such as "status 'done' is not allowed for this issue", instead of a bare failure
- A refusal with no reason from the server names what was refused, so an empty message is never shown
- A change that failed twice shows the last reason, because the first one may no longer hold
```

The symptom is reproducible from the summary alone, and each bullet is an error a person sees and what it
now says.

## Titles

**One unassigned issue hid the whole issue list.**

| | |
|---|---|
| Before | `refactor(api): make assignee optional in the issue schema` |
| After | `fix(api): stop an unassigned issue failing the whole issue list` |

The first names a schema change, which the diff shows in one line. The second names what the list
stopped doing to everyone whose workspace has an unassigned issue.

**The code rule corpus arrived from an existing setup, deliberately vendored.**

| | |
|---|---|
| Before | `docs(code): copy in 17 code rules` |
| After | `docs(code): give agents the code rules this app is held to` |

Counting files is the diff's job. The second says what the documents are for, which is why copying
rather than writing from scratch was correct.

**The repository gained CI running format, lint, type-check and tests.**

| | |
|---|---|
| Before | `chore(ci): add ci.yml with five jobs` |
| After | `chore(ci): gate every change on the type-check, lint and tests` |

The first describes a file. The second states the new guarantee: the checks are a gate, not a
suggestion written in prose.

**Issue ids stopped being plain strings in the API client.**

| | |
|---|---|
| Before | `refactor(api): replace string with a branded IssueId` |
| After | `refactor(api): stop a workspace id being sent where an issue id belongs` |

The first is a type swap. The second is the mistake the swap made unrepresentable, which is the
part worth protecting from a well-meaning future edit.

**A filter that shows only the issues assigned to you.**

| | |
|---|---|
| Before | `feat(issues): add an assignee filter` |
| After | `feat(issues): show only the issues waiting on you` |

The first describes a control. The second names what a person can now do on their phone.

## Bullets

From the commit that let the issue list load offline.

Before:

```
- Add `IssueCache` to `cache.ts`
- Read the cache before the request
```

After:

```
- Show the issues last loaded when the phone is offline, so the list opens on a train instead of an error
- Mark a cached list with when it was loaded, because a stale list that looks fresh hides changes from the team
```

## Full-message bodies

Keep each summary and bullet on one physical line. Do not hard-wrap the body; there is no body character
limit and GitHub wraps text to fit the display.

```
feat(auth): sign in again without losing the screen you were on

An expired token sent the person back to the sign-in screen, and after signing in they landed on the home screen, so a half-written comment was lost.

- Ask for a new sign-in over the current screen instead of replacing it
- Retry the request that failed once the sign-in succeeds, so the action the person took is not dropped
- Leave a request that failed for another reason failed, so a retry never repeats a change the server refused
```

```
docs(code): let an error-handling task load the error conventions alone

The error conventions lived inside the module-layout code rule, so an agent that needed them also loaded unrelated layout conventions against a fixed context budget.

- Give errors their own code rule, which `/code-rules` loads on its own
- Leave the module document to layout and visibility, so neither answers questions about the other
- Cross-link both, so arriving at either one still leads to the convention actually wanted
```

```
chore(deps): bump effect floor to 4.2.1
```
