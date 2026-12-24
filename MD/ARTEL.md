# Artel philosophy

The ideological slice of Polyrutina. Not a specification and not an
implementation plan; the document records where the decisions on
synchronization, roles, and transparency come from, so that new participants
and future agents do not lose this context. The old notes this slice refers to
were lost; they are restored here as far as memory and the current code allow.
Related documents: [`SYNC.md`](SYNC.md) and [`SYNC_API.md`](SYNC_API.md) —
server synchronization, [`CONVENTIONS.md`](CONVENTIONS.md) — agreed boundaries,
[`GLOSSARY.md`](GLOSSARY.md) — terms, [`AGENTS.md`](../AGENTS.md) — the working
group, [`../tools/TOOLS.md`](../tools/TOOLS.md) — developer tooling. The
Russian original is [`ARTEL_RU.md`](ARTEL_RU.md).

## What an artel is

An artel is a voluntary association of equals where every member works for the
common result and sees the common result. Not a hierarchy of «boss —
subordinate» and not an anarchy of «everyone for themselves»: there are roles,
but a role is responsibility, not power; there are seniors, but a senior is
one who is trusted more, not one who can forbid more.

The polarity Polyrutina pushes away from: not a corporation (where trust is
replaced by control and signature), not a commune (where roles blur into
indistinguishability), but an artel — master, journeyman, apprentice, and
keeper, each with their own work and their own measure of participation.

## Two principles

- **transparency.** everything is visible: who did what, what changed, why it
  changed, what remains disputed. there is no «back kitchen», no decision
  hidden from the participants. even mistakes and disputed records are visible
  to all; they are not hidden but discussed.
- **bounded editing.** not everything is editable. every participant may see;
  only one who has the role and the right may change. transparency does not
  mean permissiveness; bounded editing does not mean secrecy.

These two principles are in tension: the more transparency, the stronger the
temptation «why can he and I cannot»; the tighter the boundary, the more
reasons to hide. The artel holds this tension through **role as
responsibility** and through **the journal as common memory**: if a decision
is visible, it can be discussed; if a discussion is recorded, it is not lost.

## Roles

- **keeper.** the first who raised the artel; holds the recovery key, admits
  new participants, resolves disputed records. not an «administrator» in the
  sense of «can do anything»: the keeper's role is to keep integrity and
  settle disputes, not to command people. in the server contract `user_id = 0`
  is the keeper; there is one keeper, and the keeper may delegate grants; if
  the keeper is lost, the assignment is manual through server access.
- **master.** leads the work, makes substantive decisions, sets tasks, and is
  responsible for their completion. a master is not a «senior over a
  journeyman»; a master is one who holds the direction.
- **journeyman.** works independently and is responsible for their part; may
  make changes and propose decisions, but may not rewrite someone else's part
  without consent.
- **apprentice.** learns and takes first steps; may see everything, make their
  own records, and ask for review, but may not change what has already been
  accepted.

A role is not a rank but a measure of participation and trust. Moving from
role to role is not a «promotion» but a change of duty. a keeper may be a
master, a master may be an apprentice in a new field; the role is bound to
context, not to a person once and for all.

The internal keys are `keeper`, `master`, `journeyman`, `apprentice`; Russian
labels are in [`ARTEL_RU.md`](ARTEL_RU.md) and [`GLOSSARY.md`](GLOSSARY.md).
The role belongs to the user; a device may act for several users (many-to-many
`device_users`). Role changes are signed journal events (`set_roles`,
`set_grants`) applied by the projection over time; the server merely stores the
roles for reference. The grants live in `roles`: `roles` is a container of
named sets, and each set carries `grants` (atomic rights plus grouped sets).

## Signature and device key

Attribution in the journal rests on three things: `origin_key.seq` — the
origin of the database, `device_id` and `user_id` — who acted, and a
signature — proof of authorship. A device has an Ed25519 key pair: the private
key is kept in OS-protected storage (like the origin: Android Keystore,
Windows Credential Manager), the public key is registered on the server at
`register`. A token is only transport authentication; the signature is
mandatory. A recovery key is a separate entity, for regaining access, not for
signing events.

The signature covers the envelope of the event, not the transfer; a fixed
string v1 is used (fields in a fixed order, length prefixes for variable
fields, `sha256(body)` last), so Dart and Go compute the same bytes. The server
verifies the signature, assigns `global_seq`, and returns it; `global_seq` is
not signed. The server rejects by signature, not by role: the role is checked
by the projection.

## Dispute

When an incoming event conflicts with an existing one (same `origin_key` and
`origin_seq`, different hash or signature), the incoming is muted and disputed:
stored with `global_seq` and `disputable = true`, not applied. The server
writes a `dispute` event (type 8, `action: disputable`), signed with the server
key, with `target` and `conflict` (both `origin_key`, `origin_seq`,
`global_id`) and an optional `reason`. The keeper resolves it (`resolve_dispute`:
`keep_existing` or `dead_letter`). Domain divergences (wrong role or target)
are also muted and disputed at the projection level.

## Transparency and dispute

- everything is visible, including the disputed (`disputable`) and the
  unknown (`noop`); disputed records are neither deleted nor hidden — they
  lie and wait for review.
- settling a dispute is not a secret operation of the keeper but a recorded
  decision: who, when, why. the journal keeps both the disputed row and the
  record of its resolution.
- «everything is visible» does not mean «everything on the open internet»:
  transparency is inside the artel, not for outsiders. but even inside there
  must be no closed lists and hidden rules.

## The journal as common memory

- the journal is not bookkeeping for control but the artel's memory: what
  happened, what was decided, what was not decided.
- deletion is an event too; «nothing disappears» is not a technical
  requirement but a consequence of memory not being erased.
- projections and snapshots are ways to recall quickly, not a replacement for
  memory. the source of truth is events; a projection may lag behind and be
  rebuilt.
- on the server memory is split into two: the **archivist** — append-only
  history from birth; the **herald** — operational projections and snapshots.
  see [`SYNC.md`](SYNC.md).

## Multi-artel operation

A participant or device may belong to several artels; switching between them
is convenient but requires data separation from the very start. An artel is
isolated (`artel_id` in the event envelope; a separate database or schema on
the server; a separate local file/DB on the client); user settings are
per-artel and per-user. It is designed in from the start, not as an overlay
later.

## What the artel rejects

- LWW «whoever is last is right» — because it is not a dispute but the
  suppression of one memory by another.
- CRDT «it will converge by itself» — because it is not a discussion but a
  refusal of discussion.
- the server as a «source of truth» that decides for the participants — in
  the artel the server is the common stream and the common memory, not a boss.
- hidden rules and closed decisions — «everything is visible, not everything
  is editable» applies to rules too: a rule that is not recorded does not
  apply.
- silent moderation and hidden deletion of the disputed.

## Why this is in the documentation

The artel philosophy is needed not as decoration but as a frame for
decisions: when the temptation arises «to do it simply» (LWW, CRDT, a server
administrator, hidden moderation), the frame reminds why we do not do it and
what we lose. It also explains why the roles are named this way and why
disputed records are not hidden.

## Open questions

- the exact rights of each role (what the keeper, the master, the journeyman,
  the apprentice can do) in domain logic;
- how the role is bound to context (artel, field, routine);
- how the role is transferred (who assigns it and how it is recorded);
- how «role» and «recovery key» relate: is the key to the keeper or to the
  artel;
- how the artel shows in the interface (role visibility, dispute review).