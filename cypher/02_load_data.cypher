// ============================================================================
// 02_load_data.cypher
// Carga completa do Grafo de Recomendacao Musical via LOAD CSV (Neo4j AuraDB)
//
// Pre-requisito:
// 1. Subir a pasta /data para o repositorio publico no GitHub (branch main).
// 2. Executar 01_constraints_indexes.cypher primeiro.
// 3. No Neo4j AuraDB (Query), colar e executar este script.
//
// Todos os comandos usam MERGE para garantir idempotencia (pode rodar mais
// de uma vez sem duplicar nos ou relacionamentos).
// ============================================================================

// 1. Carregar Generos (:Genre)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/genres.csv' AS row
MERGE (g:Genre {genreId: row.genreId})
SET g.name = row.name;

// 2. Carregar Usuarios (:User)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/users.csv' AS row
MERGE (u:User {userId: row.userId})
SET u.name     = row.name,
    u.country  = row.country,
    u.plan     = row.plan,
    u.joinedAt = date(row.joinedAt);

// 3. Carregar Artistas (:Artist)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/artists.csv' AS row
MERGE (a:Artist {artistId: row.artistId})
SET a.name             = row.name,
    a.country          = row.country,
    a.monthlyListeners = toInteger(row.monthlyListeners);

// 4. Carregar Albuns (:Album) e relacionamento (:Artist)-[:RELEASED]->(:Album)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/albums.csv' AS row
MATCH (a:Artist {artistId: row.artistId})
MERGE (al:Album {albumId: row.albumId})
SET al.title       = row.title,
    al.releaseYear = toInteger(row.releaseYear)
MERGE (a)-[:RELEASED]->(al);

// 5. Carregar Musicas (:Track) e relacionamentos com Artist, Album e Genres
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/tracks.csv' AS row
MATCH (a:Artist {artistId: row.artistId})
MATCH (al:Album {albumId: row.albumId})
MERGE (t:Track {trackId: row.trackId})
SET t.title       = row.title,
    t.durationSec = toInteger(row.durationSec),
    t.bpm         = toInteger(row.bpm),
    t.energy      = toFloat(row.energy),
    t.releaseYear = toInteger(row.releaseYear)
MERGE (a)-[:PERFORMED]->(t)
MERGE (t)-[:IN_ALBUM]->(al)
WITH t, split(row.genres, ';') AS genreIds
UNWIND genreIds AS gId
MATCH (g:Genre {genreId: trim(gId)})
MERGE (t)-[:IN_GENRE]->(g);

// 6. Carregar Playlists (:Playlist) e criadores (:User)-[:CREATED]->(:Playlist)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/playlists.csv' AS row
MATCH (u:User {userId: row.creatorId})
MERGE (p:Playlist {playlistId: row.playlistId})
SET p.name = row.name,
    p.mood = row.mood
MERGE (u)-[:CREATED]->(p);

// 7. Carregar Musicas das Playlists (:Playlist)-[:CONTAINS {position}]->(:Track)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/playlist_tracks.csv' AS row
MATCH (p:Playlist {playlistId: row.playlistId})
MATCH (t:Track {trackId: row.trackId})
MERGE (p)-[r:CONTAINS]->(t)
SET r.position = toInteger(row.position);

// 8. Carregar Interacoes de Escuta (:User)-[:LISTENED]->(:Track) e [:LIKED]
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/interactions.csv' AS row
MATCH (u:User {userId: row.userId})
MATCH (t:Track {trackId: row.trackId})
MERGE (u)-[l:LISTENED]->(t)
SET l.playCount    = toInteger(row.playCount),
    l.rating       = toInteger(row.rating),
    l.lastPlayedAt = date(row.lastPlayedAt)
// Cria relacionamento explicito :LIKED apenas quando liked = true
FOREACH (_ IN CASE WHEN toBoolean(row.liked) = true THEN [1] ELSE [] END |
    MERGE (u)-[lk:LIKED]->(t)
    SET lk.rating = toInteger(row.rating)
);

// 9. Carregar Relacionamentos Sociais (:FOLLOWS_ARTIST e :FOLLOWS_USER)
LOAD CSV WITH HEADERS FROM 'https://raw.githubusercontent.com/flavioandreaz/neo4j-graph-recommendation/main/data/follows.csv' AS row
MATCH (follower:User {userId: row.followerId})
FOREACH (_ IN CASE WHEN row.targetType = 'Artist' THEN [1] ELSE [] END |
    MERGE (targetA:Artist {artistId: row.targetId})
    MERGE (follower)-[fa:FOLLOWS_ARTIST]->(targetA)
    SET fa.since = date(row.since)
)
FOREACH (_ IN CASE WHEN row.targetType = 'User' THEN [1] ELSE [] END |
    MERGE (targetU:User {userId: row.targetId})
    MERGE (follower)-[fu:FOLLOWS_USER]->(targetU)
    SET fu.since = date(row.since)
);

// 10. Conferencia rapida da carga (contagem por label)
MATCH (n)
RETURN labels(n)[0] AS Label, count(n) AS Total
ORDER BY Total DESC;
