> Markdown of https://notation.dev/durable/blood/core/introduction (Durable (Blood) 0.12.0). For TypeScript: https://notation.dev/durable/core/introduction.md. All pages: https://notation.dev/llms.txt

# Introduction

Notation Durable for Blood is a workflow and state library that runs locally or anywhere with SQLite. A workflow is made of steps, and Durable saves the result of each step.

- Yes: Continues after a crash or restart
- Yes: Waits for days, with no thread for the workflow
- Yes: Shares state between workflows and your app
- Yes: Needs no database server or message queue
- Yes: Opens the SQLite file of the TypeScript version, and [continues its executions](https://notation.dev/durable/blood/core/moving-from-typescript.md)

- Status: Not published yet
- Licence: MIT
- Needs: Blood 0.0.23, which is itself pre-alpha

## Workflows

A workflow is a function with `@derive(durable.Workflow)`. Each durable action in the function is a step with a key, such as `durable.Step.run_unit("send-welcome") { .. }?`. Durable records the result of the step before the function goes on to the next line.

This onboarding workflow sends a welcome email, waits three days, and sends a follow-up email:

```blood [onboarding.blood]
const THREE_DAYS: u64 = 3 * 24 * 60 * 60 * 1000

@derive(durable.Activity)
pub service Email {
    fn send(to: str, subject: str)
}

@derive(durable.Workflow)
pub fn onboarding(email: str) needs { Email, durable.Step } fails { durable.WorkflowCancelled, durable.Stopped } {
    durable.Step.run_unit("send-welcome") { Email.send(email, "Welcome to Acme") }?
    durable.Step.delay("wait-three-days", THREE_DAYS)?
    durable.Step.run_unit("send-tips") { Email.send(email, "Tips for your first week") }?
}
```

- `needs` lists the services that the workflow uses. `Email` is a service of the app, and `durable.Step` has the steps.
- `fails` lists the ways in which the function can end early. A step raises `durable.WorkflowCancelled` if the execution was [cancelled](https://notation.dev/durable/blood/core/cancellation.md), and `durable.Stopped` if the workflow has to wait.

Use workflows for:

- **Delayed sequences** – Onboarding emails, trial reminders and follow-ups.
- **Retried calls** – Requests to external services that sometimes fail.
- **Payments** – Charges that [must not happen twice](https://notation.dev/durable/blood/core/external-effects.md) after a crash.
- **Child workflows** – Workflows that start other workflows and wait for them.
- **Concurrent branches** – Independent steps that run at the same time.

## Stores

A store is durable state identified by a name and an ID, and its Blood type says what is in it. Stores live outside any single execution. Workflows read, update and wait on stores as steps, while other code, such as an HTTP handler, reads and changes the same store through the service `durable.Stores`.

This example defines an `approval` store, pauses a workflow until a manager approves an expense, and then emails the employee. Application code records the approval:

```blood [expense.blood]
@derive(durable.Workflow)
pub fn expense(
    @durable.Workflow(name: "expenseId") expense_id: str,
    email: str,
) needs { Email, durable.Step, durable.StoreSteps } fails { durable.WorkflowCancelled, durable.Stopped } {
    let approval = durable.Step.store<Approval>(expense_id)

    approval.when("approved") { state => state.approved }?

    durable.Step.run_unit("send-email") { Email.send(email, "Expense approved") }?
}
```

```blood [approve.blood]
pub fn approve_expense(expense_id: str) needs { durable.Stores } fails { durable.Infrastructure } {
    let approval = durable.Stores.store<Approval>(expense_id)

    approval.update { mut state => state.approved = true }?
}
```

```blood [approval.blood]
@derive(durable.Store, std.Json)
@durable.Store(name: "approval")
pub struct Approval {
    pub approved: bool = false
}
```

Once `approve_expense` sets `approved` to `true`, Durable schedules the waiting workflow to resume and email the employee.

Use stores for:

- **Approvals and callbacks** – Decisions from a person or a webhook.
- **Mailboxes and queues** – Messages that arrive over time, each claimed by one workflow.
- **Shared coordination** – Counters, locks or records that workflows and HTTP handlers share.

## How Durable runs in your app

An execution runs in deliveries. In each delivery, a thread of the worker runs the workflow from the top. Finished steps return their saved results, and new steps run until the workflow finishes or has to wait.

A workflow that waits in `durable.Step.delay`, `durable.Step.poll` or `approval.when` uses no thread. When the time arrives or the store changes, the dispatcher starts a new delivery.

## Checking a workflow

A worker can die between any two steps, and also after a call but before its result is saved. `durable.check` runs a workflow through each of these cases in an ordinary test. The rule in this test is that a finished onboarding has sent both emails:

```blood [introduction_tests.blood]
test "a new customer gets both emails" {
    provide { durable.Checker, Email.Checked } {
        durable.check(.{}, { => onboarding.run("ada@example.com") }, { path, end =>
            if end is .Done(_) && Email.send_count(path) < 2 { .Some("forgot an email") } else { .None }
        })
    }
}
```

[Testing](https://notation.dev/durable/blood/core/testing.md) explains how to write such a rule.

Follow the [Quickstart](https://notation.dev/durable/blood/core/quickstart.md) to run a workflow with SQLite.

Terms on this page:

- **Execution**: A [workflow run](https://notation.dev/durable/blood/core/executions.md) identified by a unique ID. Durable stores its status and step results so it can resume in another process.
- **Delivery**: A pass through workflow code from the first line until the workflow finishes or waits. After a wait, the execution [resumes in a new delivery](https://notation.dev/durable/blood/core/steps.md#deliveries-and-replay).
- **Dispatcher**: Finds executions that are ready to run and starts a delivery for each. It is [the part of your program](https://notation.dev/durable/blood/environments/running-a-program.md#the-worker) that `durable.work` runs on several threads.
