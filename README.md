# Task C — Neo4j Cypher Query Set

> Phase 1 · Task C

A small social-network graph in Neo4j, with the three required queries run
against it and screenshotted from Neo4j Browser.

---

## Contents

```
.
├── create-graph.cypher   schema, constraints and data (idempotent)
├── queries.cypher        the three queries, plus two visual extras
└── outputs/
    ├── query1.png        everyone Alice follows
    ├── query2.png        friends-of-friends recommendations
    ├── query3.png        the three most-followed people
    └── visual.png        the whole graph, rendered
```

---

## Running it

Neo4j 5.26 Community. The quickest route is Docker:

```bash
docker run -d --name taskc-neo4j \
  -p 7474:7474 -p 7687:7687 \
  -e NEO4J_AUTH=neo4j/password123 \
  neo4j:5.26
```

Open **http://localhost:7474** and sign in with `neo4j` / `password123`.

Then load the graph — paste the whole of `create-graph.cypher` into the Browser
editor and press ▶, or from the shell:

```bash
cypher-shell -u neo4j -p password123 -f create-graph.cypher
```

> **For screenshots, run one query at a time.** Neo4j Browser renders a single
> statement's result per frame — paste all three and only the last one comes
> back.

---

## The graph

| | |
| --- | --- |
| **8** `Person` nodes | `name`, `age`, `city` — brief asks for 6 |
| **18** `FOLLOWS` relationships | brief asks for 8 |
| **5** `Post` nodes | `content`, `timestamp` — brief asks for 4 |
| **5** `POSTED` relationships | Alice has two posts; Heidi has none |

The last statement in `create-graph.cypher` is a verification query returning
`people 8, posts 5, follows 18, posted 5`. If those numbers don't match, the
load failed part-way.

### The data is shaped to make the queries provable

A graph where every query returns "everything" demonstrates nothing. This one is
built so each query has a specific way to fail visibly:

- **Heidi follows two people and is followed by nobody.** A Query 3 that counted
  the wrong arrow direction would rank her top; instead she is correctly absent
  from the top 3.
- **In-degree is 5 / 4 / 3 / 2 / 2 / 1 / 1 / 0** — no tie at third place, so
  "top 3" is one unambiguous answer rather than something `LIMIT` picks
  arbitrarily.
- **David follows Alice back**, so Alice is reachable from herself in two hops.
  Query 2 needs an explicit guard or it recommends Alice to Alice.
- **Bob follows Carol, whom Alice already follows.** Without the second
  exclusion, Query 2 recommends people Alice is already connected to.

`create-graph.cypher` is idempotent: it wipes the graph first and uses `MERGE`
throughout, so re-running cannot produce duplicate nodes or parallel
relationships. Uniqueness constraints on `Person.name` and `Post.id` are what
make those `MERGE`s safe, and the backing indexes turn the
`WHERE p.name = 'Alice'` lookups into index seeks rather than label scans.

---

## The three queries

### Query 1 — everyone Alice follows

```cypher
MATCH (alice:Person {name: 'Alice'})-[:FOLLOWS]->(person:Person)
RETURN person.name AS name, person.age AS age, person.city AS city
ORDER BY name;
```

**3 rows** — Bob (27, Mumbai), Carol (35, Delhi), David (41, Bengaluru).

The arrow direction *is* the query. Flipping it to `<-[:FOLLOWS]-` answers the
opposite question — who follows Alice — and returns a plausible-looking 5 rows,
which is exactly why it is worth checking against the diagram rather than
trusting that it looks right.

### Query 2 — friends-of-friends

```cypher
MATCH (alice:Person {name:'Alice'})-[:FOLLOWS]->(friend:Person)-[:FOLLOWS]->(fof:Person)
WHERE fof <> alice
  AND NOT (alice)-[:FOLLOWS]->(fof)
RETURN fof.name, count(DISTINCT friend) AS mutual_connections, …
ORDER BY mutual_connections DESC;
```

**3 rows** — Eve (2 mutuals, via Bob and David), then Frank and Grace on 1 each.

Two exclusions are needed and missing either is the usual bug: `fof <> alice`
stops Alice recommending herself, and the `NOT (…)` pattern predicate — Cypher's
anti-join, replacing SQL's `NOT EXISTS` — stops it recommending people she
already follows.

`count(DISTINCT friend)` ranks by how many of Alice's own contacts vouch for the
candidate. The `DISTINCT` matters: two paths through the same friend must not
count that friend twice.

### Query 3 — the three most-followed people

```cypher
MATCH (person:Person)<-[f:FOLLOWS]-(follower:Person)
RETURN person.name, count(f) AS follower_count, …
ORDER BY follower_count DESC, name
LIMIT 3;
```

**3 rows** — Alice 5, Bob 4, Carol 3.

`<-[f:FOLLOWS]-` points inward, so `f` is an edge *into* the person: the count is
in-degree, i.e. followers. Counting outward instead ranks the most active
followers — a different, and here differently ordered, list.

`MATCH` drops anyone with no followers rather than scoring them zero, so Heidi
never reaches the `ORDER BY`. Fine for a top-3, but it means this cannot be
repurposed as a full leaderboard; `queries.cypher` gives the `OPTIONAL MATCH`
version for that.

---

## Screenshots

| File | Shows |
| --- | --- |
| [outputs/query1.png](outputs/query1.png) | Query 1 and its 3 rows |
| [outputs/query2.png](outputs/query2.png) | Query 2 and its 3 recommendations |
| [outputs/query3.png](outputs/query3.png) | Query 3 and the top-3 ranking |
| [outputs/visual.png](outputs/visual.png) | The whole graph in Browser's graph view |

The graph view comes from returning nodes and relationships rather than
properties:

```cypher
MATCH (n)-[r]->(m) RETURN n, r, m;
```

A query that returns only scalars gets a table, not a diagram.

---

## Notes

- **`timestamp` is a real `datetime()`, not a string.** Neo4j stores it as a
  temporal type, so ordering and date arithmetic behave correctly.
  `'2026-07-28T09:15:00'` as text would sort lexicographically and only *appear*
  to work.
- **`DETACH DELETE`, not `DELETE`,** in the reset step: Neo4j refuses to delete a
  node that still has relationships attached. Fine at this scale; a large graph
  would want `CALL { … } IN TRANSACTIONS` rather than one big transaction.
