// =====================================================================
//  Task C — The three queries
//  Neo4j 5.26 (Community), Cypher 5
//
//  Prerequisite:
//      cypher-shell -u neo4j -p <password> -f create-graph.cypher
//
//  For screenshots, run one query at a time: paste it into the Neo4j
//  Browser editor and press Cmd/Ctrl+Enter. Browser renders a single
//  statement's result as one frame — paste all three and you only get
//  the last one back.
// =====================================================================


// ---------------------------------------------------------------------
//  Query 1
//  Everyone Alice follows.
//
//  The arrow direction is the whole query. (alice)-[:FOLLOWS]->(person)
//  reads "Alice follows person"; flipping it to <-[:FOLLOWS]- would
//  answer the opposite question — who follows Alice — and still return a
//  plausible-looking 5 rows. Worth checking against the diagram in
//  README.md rather than trusting that it looks right.
//
//  Expected: 3 rows — Bob (27, Mumbai), Carol (35, Delhi),
//  David (41, Bengaluru).
// ---------------------------------------------------------------------
MATCH (alice:Person {name: 'Alice'})-[:FOLLOWS]->(person:Person)
RETURN person.name AS name,
       person.age  AS age,
       person.city AS city
ORDER BY name;


// ---------------------------------------------------------------------
//  Query 2
//  Friends-of-friends: people followed by someone Alice follows, whom
//  Alice does not already follow. The classic "people you may know"
//  recommendation.
//
//  Two exclusions are needed, and missing either one is the usual bug:
//
//    1. fof <> alice        — David follows Alice back, so Alice is
//                             reachable from herself in two hops and
//                             would otherwise recommend herself.
//    2. NOT (alice)-[:FOLLOWS]->(fof)
//                           — Bob follows Carol and Carol follows both
//                             Bob and David, all three of whom Alice
//                             already follows. Without this, the query
//                             recommends people she is already
//                             connected to.
//
//  The NOT ... pattern predicate is Cypher's anti-join: it keeps a row
//  only when that pattern does not exist in the graph. It replaces
//  SQL's NOT EXISTS subquery and reads closer to the question.
//
//  Alice appears twice in the MATCH — once as the start node and once
//  inside the predicate — but the planner binds her once and reuses her,
//  so there is no second lookup.
//
//  count(DISTINCT friend) is the number of Alice's own contacts who
//  vouch for the candidate. DISTINCT matters: two separate FOLLOWS paths
//  through the same friend must not count that friend twice. It is not
//  required by the brief, but an unranked recommendation list is not
//  much of a recommendation.
//
//  Expected: 3 rows — Eve (via Bob and David, 2 mutual), then Frank
//  (via Bob) and Grace (via Carol) on 1 each.
// ---------------------------------------------------------------------
MATCH (alice:Person {name: 'Alice'})-[:FOLLOWS]->(friend:Person)-[:FOLLOWS]->(fof:Person)
WHERE fof <> alice
  AND NOT (alice)-[:FOLLOWS]->(fof)
RETURN fof.name                        AS suggested_person,
       fof.city                        AS city,
       count(DISTINCT friend)          AS mutual_connections,
       collect(DISTINCT friend.name)   AS followed_by_your_contacts
ORDER BY mutual_connections DESC, suggested_person;


// ---------------------------------------------------------------------
//  Query 3
//  The three most followed people, by count of incoming FOLLOWS.
//
//  <-[f:FOLLOWS]- points inward, so f is an edge *into* person: the
//  count is in-degree, the number of followers. Counting the outgoing
//  direction instead would rank the most active followers, which is a
//  different — and here, differently ordered — list.
//
//  MATCH drops anyone with no followers rather than scoring them zero,
//  so Heidi (0 followers) never reaches the ORDER BY. That is fine for a
//  top-3, but it is why this cannot be repurposed as a full leaderboard.
//  For that, start from every Person and let the pattern be optional:
//      MATCH (person:Person)
//      OPTIONAL MATCH (person)<-[f:FOLLOWS]-()
//      RETURN person.name, count(f) AS follower_count
//
//  person.name is the secondary sort key so the row order is
//  deterministic. There is no tie in the top 3 here (5 / 4 / 3), but
//  relying on that is relying on the data not changing.
//
//  Expected: 3 rows — Alice 5, Bob 4, Carol 3.
// ---------------------------------------------------------------------
MATCH (person:Person)<-[f:FOLLOWS]-(follower:Person)
RETURN person.name                     AS name,
       person.city                     AS city,
       count(f)                        AS follower_count,
       collect(follower.name)          AS followers
ORDER BY follower_count DESC, name
LIMIT 3;


// =====================================================================
//  Extra — not required by the brief
// =====================================================================

// ---------------------------------------------------------------------
//  Whole graph, for the visual overview screenshot.
//
//  Returning nodes and relationships rather than properties is what
//  makes Browser draw the graph view; a query that returns scalars only
//  gets a table.
// ---------------------------------------------------------------------
MATCH (n)-[r]->(m)
RETURN n, r, m;


// ---------------------------------------------------------------------
//  All posts with their author, newest first.
//
//  Confirms the POSTED direction and shows the datetime values are
//  stored as temporals, not strings — Browser prints them with a type
//  marker in the result pane.
// ---------------------------------------------------------------------
MATCH (author:Person)-[:POSTED]->(post:Post)
RETURN author.name    AS author,
       post.content   AS content,
       post.timestamp AS posted_at
ORDER BY posted_at DESC;
