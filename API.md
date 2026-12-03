# API do RingoLingo

Gerado a partir do código do backend (`backend/Controllers`). Descreve a API **depois de todos os PRs da série**; cada rota diz se já existia na `dev` antes da série e em qual PR chegou ou mudou: **PR 3** (segurança, bugs e IA), **PR 6** (funcionalidades) ou **PR 11** (LGPD).

- **Endereço:** local `http://localhost:5269` (emulador Android: `http://10.0.2.2:5269`); produção: o endereço do Render.
- **JSON:** campos em camelCase (ex.: `nomePersona`). Datas no horário de Brasília, sem fuso (ex.: `2026-11-24T14:38:00`).
- **Autenticação:** `Authorization: Bearer <token>`, com o token devolvido pelo login (JWT, vale 60 dias). Só o `loginSocial` usa o token do **Supabase** no lugar dele.

## Erros comuns a todas as rotas

| Código | Quando | Corpo |
|---|---|---|
| 401 | sem token, token inválido/vencido | vazio |
| 401 | o usuário do token não existe mais (ex.: conta excluída) | `{ "mensagem": "Sessão inválida. Faça login novamente." }` |
| 400 | corpo fora do formato (campos obrigatórios, tipos) | erro de validação padrão do ASP.NET |
| 413 | corpo maior que 64 KB | vazio |
| 429 | passou de um limite de uso (tabela abaixo) | `{ "mensagem": "Calma! Você mandou muitas mensagens seguidas. Espere um minutinho." }` |

**Limites de uso** (por usuário; sem login, por IP): 300 requisições/min em qualquer rota · login e cadastro: 10/min por IP · chat e cenas: 15/min · tradução: 40/min · denúncias: 10/hora · adicionar amigo: 20/hora.

---

## Autenticação — `/Controller`

As três rotas respondem **sempre 200** com o envelope `{ "dados": ..., "mensagem": "...", "status": true|false }`; o resultado está em `status`.

### `POST /Controller/CadastroUsuario` · sem login · desde a dev (regras no PR 3)
Corpo: `{ "nome": "Ana", "email": "ana@x.com", "senha": "senha123", "confirmarSenha": "senha123", "aceitouTermos": true, "tem13AnosOuMais": true }`
- `status: true`, `mensagem: "Usuario Cadastrado!"`, `dados: null`.
- `aceitouTermos` e `tem13AnosOuMais` (**PR 11**): com os dois `true`, o aceite dos Termos/Política fica registrado (data e versão). Se algum vier `false`, o cadastro é recusado. Se não vierem (app antigo), a conta é criada com o aceite pendente.
- `status: false` com `mensagem`: `"É preciso aceitar os Termos de Uso e a Política de Privacidade."`, `"O RingoLingo é para quem tem 13 anos ou mais."`, `"Nome/email já existentes"`, `"O nome deve ter entre 2 e 40 caracteres."`, `"E-mail inválido."`, `"A senha deve ter entre 8 e 128 caracteres."`, `"A senha precisa ter letras e números."`, `"As senhas não coincidem."`.
- O e-mail é guardado em minúsculas (`Ana@X.com` = `ana@x.com`).

### `POST /Controller/LoginUsuario` · sem login · desde a dev (PR 3)
Corpo: `{ "email": "ana@x.com", "senha": "senha123" }`
```json
{ "status": true, "mensagem": "Usuario logado!",
  "dados": { "id": 1, "nome": "Ana", "nivel": 2, "xpTotal": 405, "xpDoNivel": 205,
             "token": "<jwt>", "fotoUrl": "/personas/ringoBestFriend.png",
             "idiomaAprendizado": "en", "idiomaNativo": "pt", "termosPendentes": false } }
```
`termosPendentes` (**PR 11**): `true` quando a pessoa ainda não aceitou a versão atual dos Termos/Política (conta antiga, login com Google ou termos atualizados). O app mostra os termos e chama `POST /Usuario/AceitarTermos`.
Erro: `status: false`, `mensagem: "Credencias inválidadas"` (e-mail ou senha errados).

### `GET /Controller/loginSocial?nome=Ana` · **token do Supabase** · desde a dev (PR 3)
Entra (ou cria a conta) com o login do Google. Resposta igual à do `LoginUsuario`.
- `status: false`, `mensagem: "Este e-mail já tem uma conta. Entre com e-mail e senha."`: o e-mail já é de uma conta e o Supabase não confirmou que ele foi verificado.
- 401 `"Token inválido ou incompleto."`: o token do Supabase não tem e-mail.

---

## Ringos — `/Personas`

### `GET /Personas` · sem login · desde a dev
```json
[ { "id": 2, "nome": "BestFriend", "imagemUrl": "/personas/ringoBestFriend.png", "nivelNecessario": 0 } ]
```
As imagens ficam em `<endereço>/personas/...` (o do Garçom tem "ç" no nome: `ringoGarçom.png`).

---

## Chat — `/Chat`

As respostas do Ringo (`respostaIa`, `conteudo` das mensagens da IA) vêm como texto com seções, cada rótulo sozinho numa linha:
`English:` (fala, no idioma praticado) · `Portuguese:` (tradução, no idioma do app) · `Correction:` · `Mistake:` (categoria do erro, não aparece no app) · `Teacher's Tip (English):` · `Dica do Professor (Português):`. Os nomes dos rótulos são históricos: valem para qualquer idioma.

### `POST /Chat/EnviarMensagem` · login · desde a dev (PRs 3 e 6)
Corpo: `{ "conteudo": "I have 20 years", "nomePersona": "BestFriend" }`
```json
{ "mensagemUsuario": { "id": 51, "conteudo": "I have 20 years", "sessaoId": 3, "ehIa": false, "enviadaEm": "..." },
  "respostaIa": "English:\nNice to meet you!\n\nPortuguese:\nPrazer!\n\nCorrection:\nI am 20 years old.",
  "recompensas": { "xpGanho": 55, "nivelAnterior": 1, "nivel": 2, "xpTotal": 210, "xpDoNivel": 10, "xpNecessario": 300,
                   "missoes": [ { "nome": "Conversador", "xp": 30 } ],
                   "conquistas": [ { "nome": "Primeiros passos", "xp": 25 } ],
                   "primeiraDoDia": true, "sequencia": 3,
                   "metaConcluidaAgora": true, "pontosHoje": 5, "meta": 5 } }
```
`recompensas` (**PR 19**): o que **esta** mensagem trouxe de novo, para o app comemorar. `xpGanho` soma a mensagem, a primeira do dia, as missões e as conquistas. `missoes` e `conquistas` trazem só as concluídas agora (o `nome` é a chave de tradução do app). `sequencia` é a sequência de dias depois da mensagem.
**PR 22**: `metaConcluidaAgora` vem `true` só na mensagem que bateu a meta diária (a chama cresceu). `pontosHoje` e `meta` mostram o progresso do dia (mensagem = 1 ponto, cena concluída = 5).
Erros: 400 `"A mensagem não pode estar vazia."` / `"A mensagem é longa demais (máx. 1000 caracteres)."` · 404 `"Persona não encontrada"` · 403 `"Esse Ringo ainda está bloqueado."` · 429 `"O Ringo atingiu o limite de mensagens. Tente novamente em 1 minuto!"` · 503 `"O Ringo está indisponível agora. Tente novamente."`. Se a IA falha, **nada é salvo**: dá para reenviar sem duplicar.

### `GET /Chat/Historico?NomePersona=BestFriend&page=1&pageSize=20` · login · desde a dev (PR 3)
Mensagens da conversa com o Ringo no idioma praticado, **mais recentes primeiro**. `page` ≥ 1; `pageSize` de 1 a 50.
```json
[ { "id": 52, "conteudo": "English:\n...", "enviadaEm": "...", "sessaoId": 3,
    "usuarioId": 1, "personaId": 2, "ehIa": true, "usuario": null, "persona": null } ]
```
Erro: 404 (texto) `"Persona não encontrada"`.

### `DELETE /Chat/ReiniciarChat?nomePersona=BestFriend` · login · desde a dev
Apaga a conversa com o Ringo no idioma praticado. Responde texto: `"Chat reiniciado com sucesso"` ou `"Nenhuma sessão para reiniciar"`. 404 `"Persona não encontrada"`.

### `GET /Chat/Ultimas` · login · **PR 6**
Última mensagem de cada conversa (prévia nos cartões da home).
```json
[ { "nomePersona": "Garçom", "conteudo": "English:\n...", "ehIa": true, "enviadaEm": "..." } ]
```

### `GET /Chat/Correcoes?page=1&pageSize=30` · login · **PR 6**
"Minhas correções" no idioma praticado, mais recentes primeiro. `pageSize` de 1 a 100.
```json
[ { "id": 60, "original": "How much cost?", "correcao": "How much does it cost?",
    "dicaPortugues": "...", "dicaIngles": "...", "nomePersona": "Garçom", "data": "..." } ]
```

### `POST /Chat/Traduzir` · login · **PR 6**
Corpo: `{ "palavra": "bill", "frase": "Can I have the bill?" }` → `{ "palavra": "bill", "traducao": "conta", "explicacao": "..." }`
Erros: 400 `"Palavra inválida."` (palavra vazia ou com mais de 60 caracteres, frase com mais de 1000) · 503 `"Não foi possível traduzir agora."`.

### `POST /Chat/Denunciar` · login · **PR 6**
Corpo: `{ "nomePersona": "BestFriend", "conteudo": "<resposta denunciada>", "motivo": "inapropriado" }` → `{ "ok": true }`
`motivo`: `inapropriado`, `ofensivo`, `perigoso`, `dados_pessoais` ou `outro`. Erro: 400 `"Denúncia inválida."` (motivo fora da lista, conteúdo vazio ou com mais de 5000 caracteres).

---

## Cenas — `/Chat/Cenas` · **PR 6**

Cada tentativa de cena é uma conversa própria, fora do chat normal.

### `GET /Chat/Cenas` · login
```json
[ { "id": "pedir_cafe", "nomePersona": "Garçom", "dificuldade": "facil", "passos": 3, "xp": 50,
    "nivelNecessario": 1, "bloqueada": false, "concluidaHoje": false, "emAndamento": true,
    "vezesConcluida": 2, "estrelas": 3 } ]
```
`dificuldade`: `facil` ou `medio`. As bloqueadas vêm no fim.
`vezesConcluida` e `estrelas` (**PR 22**, para a trilha): quantas vezes a cena foi concluída no idioma praticado e a melhor nota (3 estrelas sem correções, 2 com até 2, 1 com mais; 0 = nunca concluída).

### `POST /Chat/Cenas/Iniciar` · login
Corpo: `{ "nomePersona": "Garçom", "cenaId": "pedir_cafe", "recomecar": false }`. Continua a tentativa em andamento ou começa outra (o Ringo manda a primeira fala). `recomecar: true` descarta a tentativa em andamento.
```json
{ "sessaoId": 7, "passosFeitos": [], "concluida": false,
  "mensagens": [ { "id": 1, "conteudo": "English:\nWelcome to Café Ringo!...", "ehIa": true, "enviadaEm": "..." } ] }
```
`mensagens` vem com as mais recentes primeiro. Erros: 404 `"Cena não encontrada."` · 403 `"Esse Ringo ainda está bloqueado."` · 429/503 como no chat.

### `POST /Chat/Cenas/Enviar` · login
Corpo: `{ "sessaoId": 7, "conteudo": "A coffee, please." }`
```json
{ "mensagemUsuario": { ... }, "respostaIa": "English:\n...", "passosFeitos": [1, 2, 3], "concluida": true,
  "xpGanho": 50, "xpJaGanhoHoje": false,
  "resumo": { "mensagens": 3, "minutos": 1,
              "correcoes": [ { "original": "How much cost?", "correcao": "How much does it cost?" } ] },
  "recompensas": { ... } }
```
`recompensas` (**PR 19**): igual ao do chat; aqui o `xpGanho` também conta o XP da cena.
`resumo` só vem quando `concluida` é `true` (senão `null`). XP da cena uma vez por dia por cena (`xpJaGanhoHoje: true` nas repetições).
Erros: 400 (mensagem vazia/longa, como no chat) · 404 `"Cena não encontrada."` (inclusive sessão de outro usuário) · 409 `"Essa cena já terminou. Comece de novo para repetir."` · 429/503.

---

## Missões e conquistas

### `GET /Missões` · login · desde a dev (PR 6)
A rota tem acento: na URL é `/Miss%C3%B5es`. Devolve as 4 missões de hoje (a lista muda a cada dia) e atualiza o progresso antes de responder (pode dar o XP de uma missão cumprida).
```json
[ { "id": 1, "nome": "Conversador", "descricao": "Envie 5 mensagens para qualquer Ringo",
    "xpRecompensa": 30, "quantidadeNecessaria": 5, "progresso": 3, "concluida": false } ]
```

### `GET /Conquista` · login · desde a dev (PR 6)
Todas as conquistas, da mais fácil para a mais difícil; antes de responder, libera as que já foram cumpridas.
```json
[ { "id": 6, "nome": "Primeiros passos", "descricao": "Envie sua primeira mensagem",
    "xpGanho": 25, "desbloqueada": true, "dataConquista": "2026-11-24T10:00:00" } ]
```

---

## Usuário — `/Usuario`

### `GET /Usuario` · login · desde a dev
`{ "dados": 1, "mensagem": "Usuário autenticado", "status": true }`: só confirma que o token vale (`dados` = id do usuário).

### `GET /Usuario/XP` · login · desde a dev
`{ "usuarioId": 1, "nivel": 2, "xpTotal": 405, "xpDoNivel": 205, "xpNecessarioProximoNivel": 300 }`

### `GET /Usuario/Streak` · login · desde a dev (PR 3)
`{ "usuarioId": 1, "streak": 4 }`: dias seguidos com a meta diária batida.
**PR 22**: só conta o dia em que a **meta diária** é batida (mensagem = 1 ponto, cena concluída = 5). Antes contava qualquer dia com XP, e o XP do login mantinha a chama só de abrir o app. Na primeira vez que o servidor sobe com o PR 22, os dias de antes com pelo menos uma mensagem entram, para ninguém perder a chama.

### `GET /Usuario/Sequencia` · login · **PR 22**
A chama, para o card do início:
```json
{ "atual": 4, "recorde": 9, "meta": 5, "pontosHoje": 2, "feitaHoje": false, "emRisco": true,
  "segundosAteMeiaNoite": 18000,
  "semana": [ { "dia": "2026-11-27", "feito": true, "hoje": false }, ..., { "dia": "2026-12-03", "feito": false, "hoje": true } ] }
```
`semana`: os últimos 7 dias, terminando hoje. `emRisco`: tem chama e ainda não bateu a meta de hoje.

### `PUT /Usuario/MetaDiaria` · login · **PR 22**
Corpo: `{ "meta": 5 }` (3 = leve, 5 = normal, 10 = puxada). Devolve a chama atualizada (igual ao `GET /Usuario/Sequencia`); se a meta nova já foi batida hoje, o dia conta na hora. 400 `"Meta inválida. Use 3, 5 ou 10."`.

### `GET /Usuario/Ranking?tipo=geral&escopo=todos` · login · desde a dev (PR 6)
`tipo`: `geral` (XP total), `semanal` ou `mensal` (XP ganho no período). `escopo`: `todos` ou `amigos`.
```json
{ "status": true, "mensagem": "Ranking obtido com sucesso",
  "dados": { "top3": [ { "posicao": 1, "usuarioId": 1, "nome": "Ana", "fotoUrl": "", "xpTotal": 405, "nivel": 2 } ],
             "usuarioAtual": { "posicao": 1, ... },
             "lista": [ ... ] } }
```
`lista` só vem preenchida com `escopo=amigos` (você e seus amigos).

### `PUT /Usuario/Foto` · login · **PR 6**
Corpo: `{ "fotoUrl": "/personas/ringoBestFriend.png" }` → `{ "fotoUrl": "/personas/ringoBestFriend.png" }`
Aceita a imagem de um Ringo já liberado no seu nível (ou a foto da conta Google, `https://...googleusercontent.com/...`). Erro: 400 `"Escolha a foto de um dos Ringos."`.

### `DELETE /Usuario` · login · **PR 6**
Apaga a conta e **todos** os dados (conversas, XP, missões, conquistas, amizades, denúncias). `{ "ok": true }`; 404 se a conta não existe. Não dá para desfazer.

### `GET /Usuario/Resumo` · login · **PR 6**
Últimos 7 dias: `{ "mensagens": 20, "xp": 405, "diasAtivos": 1, "palavrasConsultadas": 0, "correcoes": 8, "erroMaisComum": "tense", "erroMaisComumVezes": 3 }` (`erroMaisComum` pode ser `null`).

### `GET /Usuario/Idiomas` · login · **PR 6**
`{ "aprendizado": "en", "nativo": "pt" }`

### `PUT /Usuario/Idiomas` · login · **PR 6**
Corpo (os dois campos são opcionais): `{ "aprendizado": "fr", "nativo": "pt" }` → `{ "aprendizado": "fr", "nativo": "pt" }`
`aprendizado`: `en`, `es` ou `fr`; `nativo` (idioma do app): `pt`, `es` ou `fr`. Podem ser iguais (imersão). Erro: 400 `"Combinação de idiomas inválida."`.

### `GET /Usuario/Amigos` · login · **PR 6**
`{ "codigo": "RINGO-ABCD2345", "amigos": [ { "usuarioId": 2, "nome": "Beto", "fotoUrl": "", "nivel": 1, "xpTotal": 120 } ] }`
`codigo` é o seu código de amigo (aleatório; criado na primeira chamada).

### `POST /Usuario/Amigos` · login · **PR 6**
Corpo: `{ "codigo": "RINGO-ABCD2345" }` (aceita minúsculas e espaços) → `{ "jaEraAmigo": false }`. A amizade vale para os dois. Erro: 400 `"Código de amigo inválido."`.

### `DELETE /Usuario/Amigos/{amigoId}` · login · **PR 6**
Desfaz a amizade dos dois lados. `{ "ok": true }`.

---

### `POST /Usuario/AceitarTermos` · login · **PR 11**
Corpo: `{ "tem13AnosOuMais": true }` → `{ "versao": "2026-12-01", "aceitoEm": "..." }`
Registra o aceite da versão atual dos Termos de Uso e da Política de Privacidade. Erro: 400 `"O RingoLingo é para quem tem 13 anos ou mais."`.

### `GET /Usuario/MeusDados` · login · **PR 11**
Tudo o que o servidor guarda sobre a pessoa (direito de acesso e portabilidade, LGPD art. 18), como arquivo `meus-dados-ringolingo.json`: `conta` (sem senha; desde o PR 22 com `metaDiaria` e `recordeDeSequencia`), `conversas` (com as mensagens), `historicoDeXp`, `missoes`, `conquistas`, `amigos`, `denuncias` e `diasComMetaBatida` (PR 22). Limite: 5 vezes por hora.

### `PUT /Usuario/Nome` · login · **PR 11**
Corpo: `{ "nome": "Ana Clara" }` → `{ "nome": "Ana Clara" }`
Erros: 400 `"O nome deve ter entre 2 e 40 caracteres."` · `"Esse nome já está em uso."`.

---

## Páginas públicas (sem login)

### `GET /privacidade.html` · **PR 6** (completa no PR 11)
Política de Privacidade.

### `GET /termos.html` · **PR 11**
Termos de Uso.

### `GET /excluir-conta.html` · **PR 11**
Como excluir a conta, com e sem o app (o link que o Google Play pede).
