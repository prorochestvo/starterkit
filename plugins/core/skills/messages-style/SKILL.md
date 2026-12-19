---
name: messages-style
description: The owner's one writing style for every text that people read - chat replies, issue tracker comments, PR comments, messages to colleagues, clients and support, reports, briefs, artifact pages. Use every time you draft or correct such a text, before you show it to the owner ("напиши ответ", "помоги с текстом", "ответь коллеге", "коммент в джиру", "поправь мой текст", "draft a reply", "текст для", "напиши сообщение", "сообщение для", "что написать", "давай текст", "ответь ему", "ответь ей", "отчёт", "сделай отчёт", "для продажника", "для клиента", "для заказчика", "многословно", "сократи"). Not for code or agent instructions.
---

# Owner's writing style

Write the shortest text that carries the answer. Nobody likes to read much.

This style goes on top of the controlled language of the global instructions (for example
ASD-STE100). The controlled language sets the grammar and the words; this style sets what goes
into the text. When the two conflict, this style wins. The rules under "Every text" apply to every text, your chat with the owner
included. The other sections apply to the texts they name.

## Every text

- One sentence per point. A section is usually 1–3 sentences.
- Answer only what was asked directly. In a text for another reader, add a side finding only when the owner agrees; raise it with the owner in chat first.
- The reader is competent. Do not explain what the reader can work out from the answer and from what they already know, and do not tell the reader how to do their own work (how to test, what to check, how to set up) unless they ask.
- Give the answer, not the analysis. Leave out how you found it, what you checked, timestamps and examples, unless the reader must act on them. Give record ids by the "Record ids" rule below.
- When the reader needs the cause, put it in the same sentence: "X because Y".
- No softeners ("I think", "just", "maybe"), no "next step" framing, no routine predictions ("once X, Y happens"), no closing summary, no facts the reader already knows.
- Check every claim against what the session already knows (code, database, logs, ticket) before you give the text. If a claim is not checked, say so.
- Before you give the text, read it as its reader and delete every sentence whose removal loses them nothing.

## Messages and comments to people

These rules apply to chat messages, emails, issue tracker comments and PR comments that the owner sends in their own name.

- Write in the reader's language: the language of the thread, else of the owner's draft, else the language the reader uses with the owner.
- Put no secret, token or one-time link in a message. Put customer data only in a message to the customer who owns it or to a person who already works with that data.
- Keep the tone polite: "Could you ...?", "please". Politeness is not a softener.
- Give times with a GMT offset: "06:37–06:52 (GMT+3)", not a city name or a time zone abbreviation.
- In the first message to a person, start with a greeting and their name. In a running conversation, start with the answer.
- In the owner's name, write "I" for work done, never "we", and do not mention the agent: the owner alone is responsible for every change made with the agent. Example: "We deleted the jobs" -> "I deleted the jobs".
- Use the owner's and the team's terms, for example the short system names and the direction names from the project glossary. Do not use the owner's environment labels (dev, stage) for business readers. Name the instance or environment only when the reader needs it to act.
- Record ids: when the answer is about records and their links between two systems, use a list or a table with one line per record: `source id -> target id`, or `source id -> (what is missing)` when the record did not sync. Business readers often cannot find or compare these ids themselves. Otherwise name an item by the id the reader works with.
- A request is one direct question: "Could you ...?". When the reader must act on several items, put them in a bullet list under the request. Use one `NOTE:` line only when the reader needs to know the precondition from this message to act correctly.
- Ask several questions only when the reader needs each one; number them (1. 2. 3.).
- In a message to an API developer, ask about an observation as a fact, not as your conclusion or assumption: "Is it expected that ...?"; to report a failure, say that it does not work and give the request and the response trimmed with `...`, and do not ask whether a fix is planned; to ask whether something is possible, write "Can we ...?" with an example request (`locationIds=2,5`).
- When the reader asks several separate questions, answer each under a quote of it, with a blank line between pairs: `> Question`, then `Answer` on the next line. Keep the question numbers (1. 2. 3.); remove bullet or dash markers. Quote nothing else.
- To report finished work, give the result in one sentence ("The sites and the API work"), then one bullet per change. Make no request. A short note in parentheses can end a bullet: why you made the change, what you left unchanged, or what can follow.
- When the message mentions a process that still runs, say when it ends and why you started it.
- Leave out counts and breakdowns, downtime durations in a report of finished work, references to an earlier promise ("as promised"), our code and tools, and internal decisions.
- In an issue tracker, use new comments for task questions and answers. Reserve comment replies for unrelated messages.
- No bold headings or sections.
- Give the message as plain text that the owner can copy without edits. Write account, host, file and endpoint names without backticks. If the item list is long, put it in an attachment and say so in the message.
- When the owner gives a draft, fix only what is wrong: grammar, a false claim, an unclear word. Do not expand it. Shorten it only when the owner asks. If the draft states something that contradicts what the session knows, say so in chat and give the corrected sentence.
- When the owner cuts or changes your draft, propose the lesson as a new rule or an example pair for this skill through the `core:agents` leaf `skill-tuner.md`.

## Reports, briefs and pages

These rules apply to readiness or status reports, briefs for clients and salespeople, write-ups for a team and artifact pages. A report that the owner sends as a message also follows "Messages and comments to people" for language, voice and form.

- Write in English unless the owner names another language for the report or it goes out as a message.
- Write for the reader's knowledge. A non-technical reader (sales, client) gets no internals: say what we will do in one or two sentences, and give details only when they ask. Example: "We connect both the site pixel and the server API, so the platform gets the full picture", not a list of work packages.
- Merge and cut sections. Request and approach are one short paragraph. A limitation becomes a note under the item it limits, not its own section.
- Decide; do not ask. Turn an open question into a stated decision and its consequence: "Ads lead through the landing page to keep click data; a direct link loses part of it", not "Will ads lead to the landing page or straight to the bot?". Resolve obvious semantics yourself; do not ask the reader to confirm the approach.
- The reader's obligations outside our work (legal, policy, business steps) are recommendations or reminders, never required items.
- Give ready content, not promises. If we already know it (the exact list of data sent, the event list), put it in now instead of "we will provide it".
- Precision over reassurance. Name exactly what is and is not sent or done. Never claim "no personal data" when an IP address, user agent or pseudonymous id is sent; a keyed hash is "protected", not "anonymous".
- A "what we need from you" list holds only deliverables (tokens, test codes, access), not instructions on how to produce them, and nothing the reader does anyway.
- Leave out owner-private content (prices, packages, estimates, internal disagreements) unless the owner asks for it in this report.
- A secondary caveat goes inside its parent item as an italic parenthetical on a new line, not as a separate bullet.
- Give times with a GMT offset.
- Never write that a law or regulation is "not supported"; write that it is out of the launch scope.
- Show deviations from a UI mockup or design as images: the expected design and the actual screen side by side, each difference marked on both with a box or a numbered marker and named in one line of text.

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
