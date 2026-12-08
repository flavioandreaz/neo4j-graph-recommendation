// ============================================================================
// 03_business_queries.cypher
// Queries de Negocio e Motor de Recomendacao Musical (Neo4j 5.x / AuraDB)
// Execute cada bloco separadamente no Neo4j AuraDB Query para visualizar
// resultados em tabela ou grafo.
// ============================================================================


// ----------------------------------------------------------------------------
// Q0. Visualizacao do Schema do Grafo (otimo para exportar imagem do modelo!)
// ----------------------------------------------------------------------------
CALL db.schema.visualization();


// ----------------------------------------------------------------------------
// Q1. Filtragem Colaborativa (User-Based Collaborative Filtering)
// Pergunta: "Quais musicas recomendar para Ana Silva com base em usuarios
// com gosto musical semelhante ao dela?"
// ----------------------------------------------------------------------------
MATCH (u:User {name: 'Ana Silva'})-[:LISTENED]->(t:Track)<-[:LISTENED]-(other:User)
WHERE u <> other
WITH u, other, count(DISTINCT t) AS sharedTracks
WHERE sharedTracks >= 2
MATCH (other)-[r:LISTENED]->(rec:Track)
WHERE NOT (u)-[:LISTENED]->(rec)
MATCH (artist:Artist)-[:PERFORMED]->(rec)
RETURN rec.title AS MusicaRecomendada,
       artist.name AS Artista,
       count(DISTINCT other) AS UsuariosSimilares,
       sum(sharedTracks * r.rating) AS ScoreColaborativo,
       round(avg(r.playCount), 1) AS MediaPlays
ORDER BY ScoreColaborativo DESC, MediaPlays DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q2. Recomendacao Baseada em Conteudo (Content-Based Filtering)
// Pergunta: "Quais musicas ainda nao ouvidas por Ana Silva mais combinam
// com os generos e o perfil sonoro (BPM/energia) das musicas que ela curtiu?"
// ----------------------------------------------------------------------------
MATCH (u:User {name: 'Ana Silva'})-[:LIKED]->(liked:Track)-[:IN_GENRE]->(g:Genre)
WITH u,
     collect(DISTINCT g) AS favGenres,
     avg(liked.bpm) AS avgBpm,
     avg(liked.energy) AS avgEnergy
MATCH (rec:Track)-[:IN_GENRE]->(g:Genre)
WHERE g IN favGenres AND NOT (u)-[:LISTENED]->(rec)
MATCH (artist:Artist)-[:PERFORMED]->(rec)
WITH rec, artist,
     collect(DISTINCT g.name) AS generosEmComum,
     count(DISTINCT g) AS genreMatches,
     abs(rec.bpm - avgBpm) AS bpmDiff,
     abs(rec.energy - avgEnergy) AS energyDiff
RETURN rec.title AS MusicaRecomendada,
       artist.name AS Artista,
       generosEmComum AS GenerosEmComum,
       rec.bpm AS BPM,
       rec.energy AS Energia,
       round((genreMatches * 3.0) - (bpmDiff / 50.0) - (energyDiff * 2.0), 2) AS ScoreConteudo
ORDER BY ScoreConteudo DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q3. Motor de Recomendacao Hibrido (Colaborativo + Conteudo + Rede Social)
// Pergunta: "Qual e o Top 5 definitivo para Ana Silva combinando
// comportamento similar, generos favoritos e musicas curtidas por amigos?"
// ----------------------------------------------------------------------------
MATCH (u:User {name: 'Ana Silva'})
// Candidatas: qualquer musica que Ana ainda nao ouviu
MATCH (rec:Track)<-[:PERFORMED]-(artist:Artist)
WHERE NOT (u)-[:LISTENED]->(rec)

// Sinal 1: Filtragem Colaborativa
OPTIONAL MATCH (u)-[:LISTENED]->(shared:Track)<-[:LISTENED]-(peer:User)-[pr:LISTENED]->(rec)
WHERE u <> peer
WITH u, rec, artist,
     count(DISTINCT peer) AS collabPeers,
     coalesce(sum(pr.rating), 0) AS collabScore

// Sinal 2: Afinidade por Genero
OPTIONAL MATCH (u)-[:LIKED]->(:Track)-[:IN_GENRE]->(g:Genre)<-[:IN_GENRE]-(rec)
WITH u, rec, artist, collabPeers, collabScore,
     count(DISTINCT g) AS sharedGenres

// Sinal 3: Prova Social (amigos que Ana segue e curtiram a musica)
OPTIONAL MATCH (u)-[:FOLLOWS_USER]->(friend:User)-[:LIKED]->(rec)
WITH rec, artist, collabPeers, collabScore, sharedGenres,
     count(DISTINCT friend) AS friendsLiked

WITH rec, artist, collabPeers, sharedGenres, friendsLiked,
     round((collabScore * 0.5) + (sharedGenres * 2.5) + (friendsLiked * 4.0), 2) AS hybridScore
WHERE hybridScore > 0
RETURN rec.title AS MusicaRecomendada,
       artist.name AS Artista,
       collabPeers AS UsuariosSimilares,
       sharedGenres AS GenerosEmComum,
       friendsLiked AS AmigosQueCurtiram,
       hybridScore AS ScoreHibrido
ORDER BY ScoreHibrido DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q4. Descoberta Social ("O que seus amigos estao ouvindo")
// Pergunta: "Quais musicas os amigos que Ana Silva segue mais ouvem e ela
// ainda nao descobriu?"
// ----------------------------------------------------------------------------
MATCH (u:User {name: 'Ana Silva'})-[:FOLLOWS_USER]->(friend:User)-[l:LISTENED]->(rec:Track)
WHERE NOT (u)-[:LISTENED]->(rec)
MATCH (artist:Artist)-[:PERFORMED]->(rec)
RETURN rec.title AS Musica,
       artist.name AS Artista,
       collect(DISTINCT friend.name) AS OuvidoPorAmigos,
       sum(l.playCount) AS TotalPlaysAmigos
ORDER BY size(OuvidoPorAmigos) DESC, TotalPlaysAmigos DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q5. Artistas Similares (Similaridade de Jaccard por Audiencia)
// Pergunta: "Quais artistas tem a base de ouvintes mais parecida com
// Arctic Echoes?"
// ----------------------------------------------------------------------------
MATCH (a1:Artist {name: 'Arctic Echoes'})-[:PERFORMED]->(:Track)<-[:LISTENED]-(u:User)
WITH a1, collect(DISTINCT u) AS audience1
MATCH (a2:Artist)-[:PERFORMED]->(:Track)<-[:LISTENED]-(u2:User)
WHERE a1 <> a2
WITH a1, a2, audience1, collect(DISTINCT u2) AS audience2
WITH a2,
     [x IN audience1 WHERE x IN audience2] AS intersection,
     audience1 + [x IN audience2 WHERE NOT x IN audience1] AS unionSet
WHERE size(intersection) > 0
RETURN a2.name AS ArtistaSimilar,
       size(intersection) AS OuvintesEmComum,
       size(unionSet) AS AudienciaCombinada,
       round(toFloat(size(intersection)) / size(unionSet), 2) AS SimilaridadeJaccard
ORDER BY SimilaridadeJaccard DESC, OuvintesEmComum DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q6. Resolucao de Cold Start (Novo Usuario sem Historico de Plays)
// Pergunta: "Mariana Oliveira acabou de criar a conta e ainda nao ouviu
// nenhuma musica, apenas seguiu 2 artistas no onboarding. O que recomendar?"
// ----------------------------------------------------------------------------
MATCH (u:User {name: 'Mariana Oliveira'})-[:FOLLOWS_ARTIST]->(followed:Artist)
// 1) Top musicas dos artistas seguidos + 2) Musicas de artistas nos mesmos generos
MATCH (followed)-[:PERFORMED]->(t:Track)-[:IN_GENRE]->(g:Genre)
WITH u, collect(DISTINCT followed) AS followedArtists, collect(DISTINCT g) AS onboardingGenres
MATCH (rec:Track)-[:IN_GENRE]->(g:Genre)
WHERE g IN onboardingGenres
MATCH (artist:Artist)-[:PERFORMED]->(rec)
OPTIONAL MATCH (:User)-[l:LISTENED]->(rec)
WITH rec, artist,
     CASE WHEN artist IN followedArtists THEN 'Artista Seguido' ELSE 'Descoberta por Genero' END AS Origem,
     CASE WHEN artist IN followedArtists THEN 2.0 ELSE 1.0 END AS boost,
     coalesce(sum(l.playCount), 0) AS popularidadeGlobal
RETURN rec.title AS MusicaRecomendada,
       artist.name AS Artista,
       Origem,
       popularidadeGlobal AS PlaysNaPlataforma,
       round(popularidadeGlobal * boost, 1) AS ScoreColdStart
ORDER BY ScoreColdStart DESC
LIMIT 6;


// ----------------------------------------------------------------------------
// Q7. Radio Inteligente por Vibe / Mood (Co-ocorrencia em Playlists + BPM)
// Pergunta: "O usuario esta ouvindo 'Less I Know Better'. Qual a proxima
// musica ideal para manter a mesma vibe (playlists em comum e BPM proximo)?"
// ----------------------------------------------------------------------------
MATCH (seed:Track {title: 'Less I Know Better'})
OPTIONAL MATCH (seed)<-[:CONTAINS]-(p:Playlist)-[:CONTAINS]->(cand:Track)
WHERE seed <> cand
WITH seed, cand, count(DISTINCT p) AS playlistsEmComum
MATCH (seed)-[:IN_GENRE]->(g:Genre)<-[:IN_GENRE]-(cand)
MATCH (artist:Artist)-[:PERFORMED]->(cand)
WITH seed, cand, artist, playlistsEmComum,
     collect(DISTINCT g.name) AS generosEmComum,
     abs(cand.bpm - seed.bpm) AS diffBpm,
     abs(cand.energy - seed.energy) AS diffEnergy
RETURN cand.title AS ProximaMusica,
       artist.name AS Artista,
       generosEmComum AS GenerosEmComum,
       playlistsEmComum AS PlaylistsEmComum,
       cand.bpm AS BPM,
       round((playlistsEmComum * 3.0) + (size(generosEmComum) * 2.0) - (diffBpm / 30.0) - (diffEnergy * 2.0), 2) AS ScoreRadio
ORDER BY ScoreRadio DESC
LIMIT 5;


// ----------------------------------------------------------------------------
// Q8. Query Visual para Print no Neo4j AuraDB (Graph View / Explore)
// Retorna o subgrafo da jornada de recomendacao colaborativa da Ana Silva
// para gerar um print visual de alto impacto para o README!
// ----------------------------------------------------------------------------
MATCH path1 = (u:User {name: 'Ana Silva'})-[:LISTENED]->(shared:Track)<-[:LISTENED]-(other:User)-[r:LISTENED]->(rec:Track)
WHERE u <> other AND NOT (u)-[:LISTENED]->(rec) AND r.rating = 5
MATCH path2 = (artist:Artist)-[:PERFORMED]->(rec)
RETURN path1, path2
LIMIT 25;
