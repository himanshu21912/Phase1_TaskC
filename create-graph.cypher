// =====================================================================
//  Task C — Social network graph: schema + data
//  Neo4j 5.26 (Community), Cypher 5
//
//  Run in Neo4j Browser:
//      paste the whole file and press the ▶ button, OR
//      run one statement at a time (Browser executes the statement the
//      cursor sits in when you press Cmd/Ctrl+Enter).
//
//  Run from the shell:
//      cypher-shell -u neo4j -p <password> -f create-graph.cypher
//
//  The script is idempotent: it wipes the graph first and uses MERGE
//  throughout, so re-running it cannot produce duplicate nodes or
//  parallel FOLLOWS relationships.
// =====================================================================


// ---------------------------------------------------------------------
//  0. Reset
//
//  DETACH DELETE, not plain DELETE: Neo4j refuses to delete a node that
//  still has relationships attached, and DETACH removes those edges
//  first. Fine at this scale; on a large graph you would batch it with
//  CALL { ... } IN TRANSACTIONS instead of holding one big transaction.
// ---------------------------------------------------------------------
MATCH (n) DETACH DELETE n;


// ---------------------------------------------------------------------
//  1. Constraints
//
//  A uniqueness constraint on Person.name is what makes the MERGE
//  statements below safe — it also creates a backing index, so the
//  MATCH ... WHERE p.name = 'Alice' lookups in queries.cypher are
//  index seeks rather than full label scans.
//
//  Neo4j has no fixed schema: nothing stops a Person node from being
//  written without an age. These constraints pin down the little that
//  actually matters here.
// ---------------------------------------------------------------------
CREATE CONSTRAINT person_name_unique IF NOT EXISTS
FOR (p:Person) REQUIRE p.name IS UNIQUE;

CREATE CONSTRAINT post_id_unique IF NOT EXISTS
FOR (post:Post) REQUIRE post.id IS UNIQUE;


// ---------------------------------------------------------------------
//  2. Person nodes  (8 people — brief asks for at least 6)
//
//  Properties: name, age, city.
//
//  Heidi is deliberately followed by nobody: she keeps Query 3 honest.
//  A query that counted the wrong direction of the FOLLOWS arrow would
//  rank her top (she follows 2 people, nobody follows her) instead of
//  leaving her out of the top 3 entirely.
// ---------------------------------------------------------------------
MERGE (alice:Person {name: 'Alice'}) SET alice.age = 30, alice.city = 'Bengaluru'
MERGE (bob:Person   {name: 'Bob'})   SET bob.age   = 27, bob.city   = 'Mumbai'
MERGE (carol:Person {name: 'Carol'}) SET carol.age = 35, carol.city = 'Delhi'
MERGE (david:Person {name: 'David'}) SET david.age = 41, david.city = 'Bengaluru'
MERGE (eve:Person   {name: 'Eve'})   SET eve.age   = 24, eve.city   = 'Pune'
MERGE (frank:Person {name: 'Frank'}) SET frank.age = 33, frank.city = 'Hyderabad'
MERGE (grace:Person {name: 'Grace'}) SET grace.age = 29, grace.city = 'Mumbai'
MERGE (heidi:Person {name: 'Heidi'}) SET heidi.age = 38, heidi.city = 'Chennai';


// ---------------------------------------------------------------------
//  3. FOLLOWS relationships  (18 pairs — brief asks for at least 8)
//
//  FOLLOWS is directed and asymmetric: (a)-[:FOLLOWS]->(b) means a
//  follows b, and says nothing about whether b follows a. Both
//  directions exist in the data on purpose — Alice→Bob is one-way,
//  while Bob→Carol and Carol→Bob together form a mutual follow.
//
//  In-degree (how many people follow you), which is what Query 3 ranks:
//      Alice 5, Bob 4, Carol 3, David 2, Eve 2, Frank 1, Grace 1, Heidi 0
//  No tie at third place, so "top 3" is a single unambiguous answer
//  rather than something LIMIT picks arbitrarily.
// ---------------------------------------------------------------------
MATCH (alice:Person {name: 'Alice'}), (bob:Person   {name: 'Bob'}),
      (carol:Person {name: 'Carol'}), (david:Person {name: 'David'}),
      (eve:Person   {name: 'Eve'}),   (frank:Person {name: 'Frank'}),
      (grace:Person {name: 'Grace'}), (heidi:Person {name: 'Heidi'})

// Alice follows 3 people — the seed set for Queries 1 and 2.
MERGE (alice)-[:FOLLOWS]->(bob)
MERGE (alice)-[:FOLLOWS]->(carol)
MERGE (alice)-[:FOLLOWS]->(david)

// Bob's follows supply two friends-of-friends (Eve, Frank) and one
// person Alice already follows (Carol) — the row Query 2 must exclude.
MERGE (bob)-[:FOLLOWS]->(carol)
MERGE (bob)-[:FOLLOWS]->(eve)
MERGE (bob)-[:FOLLOWS]->(frank)

// Carol re-follows Bob (mutual) and David, both already known to Alice;
// only Grace is new.
MERGE (carol)-[:FOLLOWS]->(bob)
MERGE (carol)-[:FOLLOWS]->(david)
MERGE (carol)-[:FOLLOWS]->(grace)

// David follows Alice back. That edge is why Query 2 needs an explicit
// "fof <> alice" guard: Alice is reachable in two hops from herself.
MERGE (david)-[:FOLLOWS]->(alice)
MERGE (david)-[:FOLLOWS]->(eve)

MERGE (eve)-[:FOLLOWS]->(alice)
MERGE (eve)-[:FOLLOWS]->(carol)

MERGE (frank)-[:FOLLOWS]->(alice)

MERGE (grace)-[:FOLLOWS]->(alice)
MERGE (grace)-[:FOLLOWS]->(bob)

// Heidi follows others but is followed by no one.
MERGE (heidi)-[:FOLLOWS]->(alice)
MERGE (heidi)-[:FOLLOWS]->(bob);


// ---------------------------------------------------------------------
//  4. Post nodes + POSTED relationships  (5 posts — brief asks for 4)
//
//  Properties: content, timestamp.
//
//  timestamp is a real datetime() value, not a string. Neo4j stores it
//  as a temporal type, so ordering and date arithmetic work properly;
//  '2026-07-28T09:15:00' as text would sort lexicographically and only
//  appear to be correct.
//
//  Alice has two posts and Heidi has none, so POSTED is one-to-many and
//  optional — the same shape as the real thing.
// ---------------------------------------------------------------------
MATCH (alice:Person {name: 'Alice'}), (bob:Person {name: 'Bob'}),
      (carol:Person {name: 'Carol'}), (eve:Person {name: 'Eve'})

MERGE (p1:Post {id: 1})
  SET p1.content   = 'Finally got the graph model to click — relationships are the schema.',
      p1.timestamp = datetime('2026-07-28T09:15:00')

MERGE (p2:Post {id: 2})
  SET p2.content   = 'Weekend trail run in Mumbai. 12k, and the humidity won.',
      p2.timestamp = datetime('2026-07-29T18:40:00')

MERGE (p3:Post {id: 3})
  SET p3.content   = 'Cypher tip: MERGE is match-or-create, so re-running a seed script is safe.',
      p3.timestamp = datetime('2026-07-30T11:05:00')

MERGE (p4:Post {id: 4})
  SET p4.content   = 'Six months of Delhi commutes. The metro map is a graph, obviously.',
      p4.timestamp = datetime('2026-07-31T08:20:00')

MERGE (p5:Post {id: 5})
  SET p5.content   = 'Shipped my first recommendation query today. Friends-of-friends works!',
      p5.timestamp = datetime('2026-08-01T20:55:00')

MERGE (alice)-[:POSTED]->(p1)
MERGE (bob)-[:POSTED]->(p2)
MERGE (alice)-[:POSTED]->(p3)
MERGE (carol)-[:POSTED]->(p4)
MERGE (eve)-[:POSTED]->(p5);


// ---------------------------------------------------------------------
//  5. Verification
//
//  Expected: 8 people, 5 posts, 18 FOLLOWS, 5 POSTED.
// ---------------------------------------------------------------------
MATCH (p:Person)             WITH count(p) AS people
MATCH (post:Post)            WITH people, count(post) AS posts
MATCH ()-[f:FOLLOWS]->()     WITH people, posts, count(f) AS follows
MATCH ()-[r:POSTED]->()
RETURN people, posts, follows, count(r) AS posted;
