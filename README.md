# 🎵 Sistema de Recomendação Musical com Grafos (Neo4j AuraDB)

[![Neo4j](https://img.shields.io/badge/Neo4j-AuraDB%20Free-008CC1?style=for-the-badge&logo=neo4j&logoColor=white)](https://console.neo4j.io/)
[![Cypher](https://img.shields.io/badge/Query-Cypher%205.x-4581C3?style=for-the-badge)](https://neo4j.com/docs/cypher-manual/current/)
[![DIO](https://img.shields.io/badge/Desafio-DIO%20%2B%20Neo4j-E94D5F?style=for-the-badge)](https://www.dio.me/)

Projeto prático de **Sistema de Recomendação Musical** (estilo Spotify) construído com **Neo4j AuraDB Free** e **Cypher**, desenvolvido para o Desafio de Projeto da **DIO** em parceria com a **Neo4j**.

O motor de recomendação combina **filtragem colaborativa**, **afinidade baseada em conteúdo (gênero, BPM e energia)**, **descoberta social (amigos)**, **similaridade de Jaccard entre artistas** e **estratégia de Cold Start** para novos usuários.

---

## 📌 Índice

1. [Contexto do Problema](#-contexto-do-problema)
2. [Por que Banco de Dados em Grafos?](#-por-que-banco-de-dados-em-grafos)
3. [Modelo do Grafo](#-modelo-do-grafo)
4. [Estrutura do Repositório](#-estrutura-do-repositório)
5. [Como Executar Online no Neo4j AuraDB Free](#-como-executar-online-no-neo4j-auradb-free)
6. [Perguntas de Negócio & Queries Cypher](#-perguntas-de-negócio--queries-cypher)
7. [Evidências Visuais (Neo4j AuraDB)](#-evidências-visuais-neo4j-auradb)
8. [Troubleshooting & Cicatrizes de Projeto](#-troubleshooting--cicatrizes-de-projeto)
9. [Referências](#-referências)

---

## 🎯 Contexto do Problema

Plataformas de streaming de música precisam responder em milissegundos a perguntas altamente conectadas:

- *Quais músicas recomendar para um usuário com base em pessoas com gosto parecido?*
- *Como combinar preferências de gênero, ritmo (BPM), energia sonora e o que amigos estão ouvindo?*
- *Como recomendar músicas para um usuário recém-cadastrado que ainda não tem histórico de reprodução (problema de **Cold Start**)?*
- *Qual a próxima faixa ideal para uma rádio automática mantendo a mesma "vibe"?*

---

## 🧠 Por que Banco de Dados em Grafos?

Em bancos relacionais (SQL), uma recomendação híbrida envolvendo `Users -> Listens -> Tracks -> Genres -> Artists -> Friends` exige múltiplos `JOIN`s custosos em tabelas associativas, cuja performance degrada rapidamente conforme o volume de conexões cresce.

No **Neo4j**:
- **Relacionamentos são cidadãos de primeira classe** (*index-free adjacency*): percorrer 3 ou 4 saltos no grafo tem custo proporcional apenas à vizinhança local, não ao tamanho total do banco.
- **Modelagem intuitiva**: o diagrama desenhado no quadro branco é exatamente o schema salvo no banco.
- **Cypher expressivo**: consultas de filtragem colaborativa, Jaccard e caminhos sociais ficam curtas, legíveis e fáceis de evoluir.

---

## 🕸️ Modelo do Grafo

![Modelo do Grafo Musical](docs/graph-model.svg)

> 💡 O arquivo editável compatível com o [Arrows.app](https://arrows.app/) está disponível em [`docs/graph-model.json`](docs/graph-model.json). Você também pode validar o esquema diretamente no Neo4j executando `CALL db.schema.visualization()`.

### Labels de Nós (6)

| Label | Quantidade | Propriedades Principais | Constraint / Índice |
| :--- | :---: | :--- | :--- |
| `:User` | 12 | `userId`, `name`, `country`, `plan`, `joinedAt` | `userId` UNIQUE, `name` INDEX |
| `:Track` | 30 | `trackId`, `title`, `durationSec`, `bpm`, `energy`, `releaseYear` | `trackId` UNIQUE, `title` INDEX |
| `:Artist` | 12 | `artistId`, `name`, `country`, `monthlyListeners` | `artistId` UNIQUE, `name` INDEX |
| `:Album` | 14 | `albumId`, `title`, `releaseYear` | `albumId` UNIQUE |
| `:Genre` | 8 | `genreId`, `name` | `genreId` UNIQUE, `name` INDEX |
| `:Playlist` | 6 | `playlistId`, `name`, `mood` | `playlistId` UNIQUE, `mood` INDEX |

### Tipos de Relacionamentos (10)

| Padrão | Propriedades | Papel no Recomendador |
| :--- | :--- | :--- |
| `(:User)-[:LISTENED]->(:Track)` | `playCount`, `rating`, `lastPlayedAt` | Base da filtragem colaborativa e popularidade |
| `(:User)-[:LIKED]->(:Track)` | `rating` | Sinal forte de preferência explícita |
| `(:User)-[:FOLLOWS_USER]->(:User)` | `since` | Descoberta social ("o que amigos estão ouvindo") |
| `(:User)-[:FOLLOWS_ARTIST]->(:Artist)` | `since` | Onboarding e mitigação de Cold Start |
| `(:User)-[:CREATED]->(:Playlist)` | — | Curadoria de usuários |
| `(:Playlist)-[:CONTAINS]->(:Track)` | `position` | Co-ocorrência de faixas para Rádio Inteligente |
| `(:Artist)-[:PERFORMED]->(:Track)` | — | Autoria e similaridade entre artistas |
| `(:Artist)-[:RELEASED]->(:Album)` | — | Catálogo do artista |
| `(:Track)-[:IN_ALBUM]->(:Album)` | — | Organização do catálogo |
| `(:Track)-[:IN_GENRE]->(:Genre)` | — | Filtragem baseada em conteúdo (multi-gênero) |

---

## 📂 Estrutura do Repositório

```text
neo4j-graph-recommendation/
├── README.md
├── cypher/
│   ├── 01_constraints_indexes.cypher   # Constraints UNIQUE e índices (Neo4j 5.x)
│   ├── 02_load_data.cypher             # Carga idempotente via LOAD CSV (GitHub Raw)
│   └── 03_business_queries.cypher      # 8 queries de negócio e recomendação comentadas
├── data/
│   ├── albums.csv                      # 14 álbuns
│   ├── artists.csv                     # 12 artistas
│   ├── follows.csv                     # 40 relações sociais (User->User e User->Artist)
│   ├── genres.csv                      # 8 gêneros musicais
│   ├── interactions.csv                # 70 interações de escuta, nota e curtida
│   ├── playlist_tracks.csv             # 32 associações Playlist->Track
│   ├── playlists.csv                   # 6 playlists temáticas por mood
│   ├── tracks.csv                      # 30 músicas com BPM, energia e multi-gêneros
│   └── users.csv                       # 12 usuários (incluindo u12 para cenário Cold Start)
└── docs/
    ├── graph-model.svg                 # Diagrama vetorial do modelo do grafo
    ├── graph-model.json                # Schema exportável para Arrows.app
    └── screenshots/                    # Prints reais gerados no Neo4j AuraDB
```

---

## 🚀 Como Executar Online no Neo4j AuraDB Free

Você **não precisa instalar nada localmente**. Todo o projeto roda 100% na nuvem com o **Neo4j AuraDB Free**:

### 1. Crie sua instância gratuita
1. Acesse [console.neo4j.io](https://console.neo4j.io/) e faça login (ou crie uma conta gratuita).
2. Clique em **New Instance** → selecione **AuraDB Free** → **Create**.
3. Salve a senha gerada e aguarde o status ficar **Running** (~1 minuto).
4. Clique em **Open** (ou **Query**) para abrir o editor Cypher online.

### 2. Crie as Constraints e Índices
Abra [`cypher/01_constraints_indexes.cypher`](cypher/01_constraints_indexes.cypher), copie o conteúdo, cole no **AuraDB Query** e execute.

### 3. Carregue o Dataset via `LOAD CSV`
Abra [`cypher/02_load_data.cypher`](cypher/02_load_data.cypher), copie e execute no **AuraDB Query**.
O script lê os CSVs diretamente das URLs públicas (`raw.githubusercontent.com`) deste repositório, converte os tipos (`toInteger`, `toFloat`, `toBoolean`, `date`) e cria todos os nós e relacionamentos de forma idempotente usando `MERGE`.

> ⚠️ **Dica:** Caso você tenha feito um *fork* deste repositório e alterado os CSVs, substitua `flavioandreaz` pelo seu usuário do GitHub nas URLs do arquivo `02_load_data.cypher`.

### 4. Execute as Queries de Negócio
Abra [`cypher/03_business_queries.cypher`](cypher/03_business_queries.cypher) e execute cada bloco (`Q0` a `Q8`) no **AuraDB Query** ou visualize os grafos na aba **Explore**.

---

## 💡 Perguntas de Negócio & Queries Cypher

Todas as queries abaixo estão prontas e comentadas em [`cypher/03_business_queries.cypher`](cypher/03_business_queries.cypher):

| # | Estratégia | Pergunta de Negócio Respondida |
| :---: | :--- | :--- |
| **Q0** | Schema | Qual é a topologia atual do grafo carregado? (`CALL db.schema.visualization()`) |
| **Q1** | Filtragem Colaborativa | Quais músicas recomendar para **Ana Silva** com base em usuários com gosto parecido? |
| **Q2** | Baseada em Conteúdo | Quais músicas não ouvidas combinam com os gêneros, BPM e energia das faixas curtidas por Ana? |
| **Q3** | **Motor Híbrido** | Qual o **Top 5 definitivo** para Ana combinando colaboração + gênero + curtidas de amigos? |
| **Q4** | Descoberta Social | Quais músicas os amigos que Ana segue mais escutam e ela ainda não conhece? |
| **Q5** | Artistas Similares | Quais artistas têm audiência mais próxima de **Arctic Echoes** (Similaridade de Jaccard)? |
| **Q6** | **Cold Start** | **Mariana Oliveira** (`u12`) tem 0 plays e só seguiu 2 artistas no onboarding — o que recomendar? |
| **Q7** | Rádio Inteligente | Ouvindo *Less I Know Better*, qual a próxima faixa ideal por co-ocorrência em playlists + BPM? |
| **Q8** | Subgrafo Visual | Visualização da jornada de recomendação colaborativa da Ana (para Graph View / Explore). |

### Exemplo em destaque — Motor Híbrido (`Q3`)

```cypher
MATCH (u:User {name: 'Ana Silva'})
MATCH (rec:Track)<-[:PERFORMED]-(artist:Artist)
WHERE NOT (u)-[:LISTENED]->(rec)

// Sinal 1: Filtragem Colaborativa
OPTIONAL MATCH (u)-[:LISTENED]->(shared:Track)<-[:LISTENED]-(peer:User)-[pr:LISTENED]->(rec)
WHERE u <> peer
WITH u, rec, artist,
     count(DISTINCT peer) AS collabPeers,
     coalesce(sum(pr.rating), 0) AS collabScore

// Sinal 2: Afinidade por Gênero
OPTIONAL MATCH (u)-[:LIKED]->(:Track)-[:IN_GENRE]->(g:Genre)<-[:IN_GENRE]-(rec)
WITH u, rec, artist, collabPeers, collabScore,
     count(DISTINCT g) AS sharedGenres

// Sinal 3: Prova Social (amigos que curtiram)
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
```

---

## 📸 Evidências Visuais (Neo4j AuraDB)

Após executar os scripts no **Neo4j AuraDB Free**, salve os prints na pasta [`docs/screenshots/`](docs/screenshots/) e desbloqueie as imagens abaixo:

1. **Visualização do Schema (`CALL db.schema.visualization()`)**
   - Salvar como `docs/screenshots/schema-visualization.png`
2. **Resultado do Motor Híbrido (`Q3`)**
   - Salvar como `docs/screenshots/hybrid-recommendation.png`
3. **Subgrafo de Recomendação da Ana (`Q8` em Graph View)**
   - Salvar como `docs/screenshots/subgraph-ana.png`

<!-- Descomente após subir seus prints do Neo4j AuraDB:
![Schema no Neo4j AuraDB](docs/screenshots/schema-visualization.png)
![Recomendação Híbrida](docs/screenshots/hybrid-recommendation.png)
![Subgrafo de Recomendação](docs/screenshots/subgraph-ana.png)
-->

---

## 🛠️ Troubleshooting & Cicatrizes de Projeto

Problemas reais encontrados ao desenvolver e carregar grafos no **Neo4j AuraDB** e como foram resolvidos:

### 1. `LOAD CSV` com `file:///` não funciona no Neo4j AuraDB
- **Problema:** No Neo4j Desktop é comum usar `LOAD CSV FROM 'file:///users.csv'`, mas no AuraDB (nuvem) o servidor não tem acesso ao disco local e retorna erro de permissão/caminho.
- **Solução:** Hospedar os CSVs em um repositório público do GitHub e carregar diretamente via URL HTTPS `https://raw.githubusercontent.com/...`, garantindo reprodutibilidade em qualquer instância AuraDB.

### 2. Erro ao misturar `CREATE CONSTRAINT` com `MERGE` na mesma execução
- **Problema:** O Neo4j 5.x não permite executar operações de schema (*schema updates*) e operações de escrita de dados na mesma transação (`DatabaseError: Tried to execute Write query after executing Schema modification`).
- **Solução:** Separar explicitamente a infraestrutura em dois scripts: [`01_constraints_indexes.cypher`](cypher/01_constraints_indexes.cypher) e [`02_load_data.cypher`](cypher/02_load_data.cypher).

### 3. Tudo no `LOAD CSV` chega como `String`
- **Problema:** Sem conversão explícita, campos como `playCount`, `bpm` e `liked` são gravados como texto — causando ordenações incorretas (`"9" > "42"`) e falhas em `sum()` ou comparações booleanas.
- **Solução:** Aplicar `toInteger()`, `toFloat()`, `toBoolean()` e `date()` em todas as propriedades tipadas durante a carga.

### 4. Duplicação de nós ao reexecutar scripts de carga
- **Problema:** Usar `CREATE` durante ajustes no dataset gerava nós e arestas duplicados, inflando artificialmente os scores de recomendação.
- **Solução:** Substituir `CREATE` por `MERGE` nas chaves únicas (`userId`, `trackId`, etc.) combinado com `SET`, tornando o script 100% **idempotente**.

### 5. Múltiplos gêneros por música em um único CSV
- **Problema:** Uma música pode pertencer a mais de um gênero (ex.: `g01;g03` — Rock e Indie), o que não pode ser modelado como uma única string se quisermos navegar pelo grafo.
- **Solução:** Usar `split(row.genres, ';')` seguido de `UNWIND` no Cypher para criar um relacionamento `(:Track)-[:IN_GENRE]->(:Genre)` para cada gênero individualmente.

---

## 📚 Referências

- [Neo4j Graph Examples (Repositório Oficial)](https://github.com/neo4j-graph-examples)
- [Neo4j AuraDB Free Console](https://console.neo4j.io/)
- [Neo4j Cypher Manual 5.x](https://neo4j.com/docs/cypher-manual/current/)
- [Arrows.app — Ferramenta de Modelagem de Grafos](https://arrows.app/)
