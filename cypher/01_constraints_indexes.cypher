// ============================================================================
// 01_constraints_indexes.cypher
// Neo4j 5.x (Neo4j AuraDB Free)
// Execute ESTE script antes de carregar os dados (02_load_data.cypher).
// Obs: Comandos de schema (constraints/indexes) devem rodar separados de
// comandos de escrita (MERGE/CREATE) no Neo4j.
// ============================================================================

// --- Constraints de Unicidade (tambem criam indices automaticamente) ---

CREATE CONSTRAINT user_id_unique IF NOT EXISTS
FOR (u:User) REQUIRE u.userId IS UNIQUE;

CREATE CONSTRAINT artist_id_unique IF NOT EXISTS
FOR (a:Artist) REQUIRE a.artistId IS UNIQUE;

CREATE CONSTRAINT album_id_unique IF NOT EXISTS
FOR (al:Album) REQUIRE al.albumId IS UNIQUE;

CREATE CONSTRAINT track_id_unique IF NOT EXISTS
FOR (t:Track) REQUIRE t.trackId IS UNIQUE;

CREATE CONSTRAINT genre_id_unique IF NOT EXISTS
FOR (g:Genre) REQUIRE g.genreId IS UNIQUE;

CREATE CONSTRAINT playlist_id_unique IF NOT EXISTS
FOR (p:Playlist) REQUIRE p.playlistId IS UNIQUE;

// --- Indices adicionais para acelerar buscas por nome/titulo e filtros ---

CREATE INDEX user_name_idx IF NOT EXISTS
FOR (u:User) ON (u.name);

CREATE INDEX artist_name_idx IF NOT EXISTS
FOR (a:Artist) ON (a.name);

CREATE INDEX track_title_idx IF NOT EXISTS
FOR (t:Track) ON (t.title);

CREATE INDEX genre_name_idx IF NOT EXISTS
FOR (g:Genre) ON (g.name);

CREATE INDEX playlist_mood_idx IF NOT EXISTS
FOR (p:Playlist) ON (p.mood);

// Verificar constraints e indices criados:
SHOW CONSTRAINTS;
