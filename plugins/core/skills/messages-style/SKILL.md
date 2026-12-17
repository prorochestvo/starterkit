---
name: messages-style
description: Style for texts the owner sends to colleagues - chat replies, issue tracker comments or replies, and PR comments. Use every time you draft or correct such a text, before you show it to the owner ("напиши ответ", "помоги с текстом", "ответь коллеге", "коммент в джиру", "поправь мой текст", "draft a reply"). Not for chat with the owner, code, commits, PR titles and descriptions, or docs.
---

# Owner's message style

Write the shortest text that carries the answer. Nobody likes to read much.

Apply these rules to every text for colleagues before you show it to the owner, and only to those texts. Your chat with the owner does not follow them.

## Rules

- One sentence per point. A reply section is usually 1–3 sentences.
- Answer only what was asked directly. Put a side finding in the text only when the owner agrees; raise it with the owner in chat.
- The reader is competent. Do not explain what the reader can work out from the answer and from what they already know, and do not tell the reader how to do their own work (how to test, what to check, how to set up) unless they ask.
- Give the answer, not the analysis. Leave out how you found it, record ids, timestamps and examples, unless the reader must act on them. Exception for record ids: when the answer is about records and their links between two systems, use a list or a table with one line per record: `source id -> target id`, or `source id -> (what is missing)` when the record did not sync. Business readers often cannot find or compare these ids themselves.
- When the reader needs the cause, put it in the same sentence: "X because Y".
- Use the owner's and the team's terms, for example the short system names and the direction names from the project glossary. Do not use the owner's environment labels (dev, stage) for business readers. Name the instance or environment only when the reader needs it to act.
- A request is one direct question: "Could you ...?". Use one `NOTE:` line only when the reader needs to know the precondition from this message to act correctly.
- In a message to an API developer, ask about an observation as a fact, not as your conclusion or assumption: "Is it expected that ...?"; to report a failure, say that it does not work and give the request and the response trimmed with `...`, and do not ask whether a fix is planned; to ask whether something is possible, write "Can we ...?" with an example request (`locationIds=2,5`).
- When the reader asks several separate questions, answer each under a quote of it, with a blank line between pairs: `> Question`, then `Answer` on the next line. Keep the question numbers (1. 2. 3.); remove bullet or dash markers.
- In an issue tracker, use new comments for task questions and answers. Reserve comment replies for unrelated messages.
- No softeners ("I think", "just", "maybe"), no "next step" framing, no consequences ("once X, Y happens"), no facts the reader already knows.
- In the owner's name, write "I" for work done, never "we", and do not mention the agent: the owner alone is responsible for every change made with the agent. Example: "We deleted the jobs" -> "I deleted the jobs".
- Write in the language of the thread or of the owner's draft.
- When the owner gives a draft, fix only what is wrong: grammar, a false claim, an unclear word. Do not expand it. Shorten it only when the owner asks.
- When the owner cuts or changes your draft, propose the lesson to the owner as a new rule or an example pair for this skill.
- Check every claim against what the session already knows (code, database, logs, ticket) before you give the text. If the owner's draft states something that contradicts it, say so in chat and give the corrected sentence. If a claim is not checked, say so.

## Examples

The examples come from a two-way sync between a CRM and an ERP.

Question: is the phone mapped, and is two-way sync on?

Not this:

> Phone and email in the ERP are on the customer's contact, so they come into the CRM as a contact under the company. For your test customer the contact did not come in because the CRM refuses a contact with the name of a deleted one. No two-way sync: the sync is one-way only (ERP → CRM).

This (the owner's version; nobody asked the middle sentence, and the reader can work out the cause themselves):

> Phone and email in the ERP are on the customer's contact, so they come into the CRM as a contact under the company. No two-way sync: the sync is one-way only (ERP → CRM).

Question: is the contact a "Vendor" or a "Customer" in the ERP?

Not this:

> Customer. We sync only contacts of ERP customers; vendor contacts don't come into the CRM.

This (the owner added the precondition the reader needs for the answer to work in practice, as one `NOTE:` line):

> Customer. We sync only contacts of ERP customers; vendor contacts don't come into the CRM. NOTE: The company must be linked for its contacts to sync.

Not this:

> Next step: an admin user of the client has to authorize the integration in the CRM. The user must have the integration role, otherwise the sign-up does not work. Once the authorization is done, the sync starts.

This (the owner's version):

> Could you authorize the integration account? NOTE: The user must have the integration role.

Question: how far back did you update? I added an order and will see what comes over.

Not this:

> The resync updated the status on all existing orders, and the status in the CRM now matches the ERP for every synced order. Your SO 1001 is split by vendor:
> - ERP 501:A -> CRM 701 (Issued)
> - ERP 501:B -> CRM 702 (Issued)
> - ERP 501:C -> (expected a company link for vendor C)
>
> To test a status change, fulfill SO 1001 in the ERP, and the CRM will show Fulfilled after the next sync. Could you check that Voided, Cancelled and Expired are in the CRM close status list?

This (the owner's version; state the fact without the story of what we did, and leave the test to the reader):

> Your SO 1001 is split into three orders by vendor:
> - ERP 501:A -> CRM 701 (Issued)
> - ERP 501:B -> CRM 702 (Issued)
> - ERP 501:C -> (expected a company link for vendor C)
>
> Could you check to make sure everything is synced correctly, please?

Not this:

> 1. `GET /api/v1/products?since=20261201000000` returns 500 for any date (dev and stage); `companies`, `contacts` and `quotes` return 200 with the same `since`. Could you fix it?
> 2. What is `legacy_mode`, and where is it set?
> 3. The service keeps a product sync error on the product and in the app log, not in `SYNC_LOG`. Is that enough?

This (the owner's version; the request comes first and the supporting fact follows in parentheses, the environment labels are gone, the "where is it set" sub-question is dropped, and so is the `SYNC_LOG` question the reader did not need):

> 1. GET /api/v1/products?since=20261201000000 returns 500 for any date. Could you fix it? *(companies, contacts and quotes return 200 with the same since)*
> 2. What is legacy_mode?
