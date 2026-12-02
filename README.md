<div align="center">

<img src="frontend/lib/assets/icon.png" alt="Logo do RingoLingo" width="120" />

# RingoLingo

**Aprenda idiomas conversando com personagens de inteligência artificial.**

Pratique inglês, espanhol ou francês em conversas de verdade, com correção de cada frase, dicas, tradução palavra por palavra, cenas com objetivo, missões, conquistas e ranking.

[![CI](https://github.com/marloww10/ringolingo/actions/workflows/ci.yml/badge.svg)](https://github.com/marloww10/ringolingo/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white)
![ASP.NET Core](https://img.shields.io/badge/ASP.NET_Core_9-512BD4?style=for-the-badge&logo=.net&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-4169E1?style=for-the-badge&logo=postgresql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white)
![Render](https://img.shields.io/badge/Render-46E3B7?style=for-the-badge&logo=render&logoColor=black)
![Supabase](https://img.shields.io/badge/Supabase-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)
![Figma](https://img.shields.io/badge/Figma-F24E1E?style=for-the-badge&logo=figma&logoColor=white)

Projeto desenvolvido pela **RingoTeam**.

</div>

---

## Sumário

- [Por que o RingoLingo existe](#por-que-o-ringolingo-existe)
- [Conheça os Ringos](#conheça-os-ringos)
- [Passeio pelo app](#passeio-pelo-app)
- [O que o app faz](#o-que-o-app-faz)
- [Como a IA é usada (e controlada)](#como-a-ia-é-usada-e-controlada)
- [Arquitetura](#arquitetura)
- [Tecnologias](#tecnologias)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Rodando na sua máquina](#rodando-na-sua-máquina)
- [Testes e CI](#testes-e-ci)
- [Colocando na nuvem](#colocando-na-nuvem)
- [Privacidade e LGPD](#privacidade-e-lgpd)
- [Publicação nas lojas](#publicação-nas-lojas)
- [Banco de dados](#banco-de-dados)
- [API](#api)
- [Roadmap](#roadmap)
- [Equipe](#equipe)

---

## Por que o RingoLingo existe

Quem estuda um idioma sozinho costuma travar no mesmo ponto: **entende o que lê, mas não tem com quem conversar**. Os aplicativos tradicionais ensinam vocabulário e gramática em exercícios soltos, e a conversa de verdade (a que dá medo de errar) fica para depois.

O RingoLingo nasceu para atacar esse ponto. A ideia da **RingoTeam** foi criar um app em que a pessoa pratica **conversação** com personagens (os *Ringos*) que:

- respondem de forma natural, em situações do dia a dia: bater papo com um amigo, pedir um café, fazer uma entrevista de emprego;
- **corrigem a frase** que a pessoa escreveu, mostrando a forma certa e explicando o erro;
- traduzem e dão dicas na língua da pessoa, sem tirar o foco do idioma praticado;
- transformam a rotina de estudo em jogo, com **XP, níveis, sequência diária, missões, conquistas e ranking**, para dar vontade de voltar amanhã.

O projeto também é um **estudo completo de produto**: do design das telas e dos personagens, passando pelo app mobile e pelo servidor, até a publicação na nuvem, a proteção de dados (LGPD) e a preparação para as lojas.

---

## Conheça os Ringos

Cada Ringo tem personalidade, vocabulário e jeito de corrigir próprios, e **desbloqueia com o nível** da pessoa.

<table>
  <tr>
    <td align="center" width="20%"><img src="backend/wwwroot/personas/ringoBestFriend.png" width="110" alt="BestFriend" /><br /><b>BestFriend</b><br />o melhor amigo<br /><sub>disponível desde o início</sub></td>
    <td align="center" width="20%"><img src="backend/wwwroot/personas/ringoGar%C3%A7om.png" width="110" alt="Garçom" /><br /><b>Garçom</b><br />pedidos e reservas<br /><sub>nível 2</sub></td>
    <td align="center" width="20%"><img src="backend/wwwroot/personas/ringoBoyfriend.png" width="110" alt="Boyfriend" /><br /><b>Boyfriend</b><br />conversa leve do dia a dia<br /><sub>nível 3</sub></td>
    <td align="center" width="20%"><img src="backend/wwwroot/personas/ringoGirlfriend.png" width="110" alt="Girlfriend" /><br /><b>Girlfriend</b><br />conversa leve do dia a dia<br /><sub>nível 3</sub></td>
    <td align="center" width="20%"><img src="backend/wwwroot/personas/ringoEntrevistador.png" width="110" alt="Entrevistador" /><br /><b>Entrevistador</b><br />entrevista de emprego<br /><sub>nível 4</sub></td>
  </tr>
</table>

---

## Passeio pelo app

> Capturas da versão web do app rodando em um servidor local, com uma conta de teste.

### Entrada e cadastro

<table>
  <tr>
    <td align="center"><img src="docs/img/app-01-boas-vindas.jpg" width="230" /><br /><sub>Boas-vindas</sub></td>
    <td align="center"><img src="docs/img/app-02-login.jpg" width="230" /><br /><sub>Login</sub></td>
    <td align="center"><img src="docs/img/app-03-cadastro.jpg" width="230" /><br /><sub>Cadastro com aceite dos termos e confirmação de idade (13+)</sub></td>
  </tr>
</table>

### Conversando, corrigindo e aprendendo

<table>
  <tr>
    <td align="center"><img src="docs/img/app-04-inicio.jpg" width="230" /><br /><sub>Início: progresso, Ringos e cenas</sub></td>
    <td align="center"><img src="docs/img/app-05-chat.jpg" width="230" /><br /><sub>Chat: o Ringo responde e corrige a frase</sub></td>
    <td align="center"><img src="docs/img/app-06-chat-traducao.jpg" width="230" /><br /><sub>Tradução e dica do professor</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/img/app-07-cena.jpg" width="230" /><br /><sub>Cena com objetivo e passos</sub></td>
    <td align="center"><img src="docs/img/app-12-correcoes.jpg" width="230" /><br /><sub>Minhas correções: o que errei e a forma certa</sub></td>
    <td align="center"><img src="docs/img/app-11-idiomas.jpg" width="230" /><br /><sub>Idioma do app e idioma que quero aprender</sub></td>
  </tr>
</table>

### Jogo, progresso e perfil

<table>
  <tr>
    <td align="center"><img src="docs/img/app-08-ranking.jpg" width="230" /><br /><sub>Ranking semanal, mensal e geral</sub></td>
    <td align="center"><img src="docs/img/app-09-conquistas.jpg" width="230" /><br /><sub>Conquistas</sub></td>
    <td align="center"><img src="docs/img/app-10-perfil.jpg" width="230" /><br /><sub>Perfil, nível e lembrete diário</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/img/app-10-perfil-menu.jpg" width="230" /><br /><sub>Tema, idiomas, termos, editar nome e baixar meus dados (LGPD)</sub></td>
    <td></td>
    <td></td>
  </tr>
</table>

### Páginas públicas do servidor

O servidor publica as páginas que as lojas exigem. Elas aparecem em qualquer navegador:

<table>
  <tr>
    <td align="center"><img src="docs/img/web-privacidade.jpg" width="230" /><br /><sub><code>/privacidade.html</code></sub></td>
    <td align="center"><img src="docs/img/web-termos.jpg" width="230" /><br /><sub><code>/termos.html</code></sub></td>
    <td align="center"><img src="docs/img/web-excluir-conta.jpg" width="230" /><br /><sub><code>/excluir-conta.html</code></sub></td>
  </tr>
</table>

---

## O que o app faz

### Conversa com correção
- Chat por **texto ou voz** (reconhecimento de fala e leitura em voz alta das respostas).
- A cada mensagem, o Ringo responde **e** mostra a *forma correta* da frase da pessoa.
- Toque numa palavra para ver a **tradução**; botões de **Tradução** e **Dica** para a frase inteira.
- Tela **Minhas correções** com o histórico de erros e acertos.
- Botão de **denúncia** em qualquer resposta da IA.

### Cenas com objetivo
Situações curtas, com passos, para praticar um objetivo concreto e ganhar XP ao concluir.

| Cena | Ringo | Dificuldade |
|---|---|---|
| Pedir um café e pagar | Garçom | Fácil |
| Reservar uma mesa por telefone | Garçom | Médio |
| Apresentar-se no começo da entrevista | Entrevistador | Fácil |
| Demonstrar interesse na vaga | Entrevistador | Médio |
| Planejar o fim de semana | BestFriend | Fácil |
| Recomendar um filme ou série | BestFriend | Médio |
| Planejar um passeio | Boyfriend / Girlfriend | Fácil |
| Contar como foi o dia | Boyfriend / Girlfriend | Médio |

### Gamificação
- **XP, níveis e sequência diária (streak)**; subir de nível desbloqueia novos Ringos.
- **7 missões diárias**, como *Conversador*, *Tagarela*, *Explorador*, *Maratonista*, *Investigador*, *Em cena* e *Viajante*.
- **14 conquistas**, como *Primeiros passos*, *Dedicado* (7 dias seguidos), *Veterano* (30 dias), *Poliglota*, *Ator*, *Turma* e *Disciplinado*.
- **Ranking** semanal, mensal e geral, com filtro só entre amigos.
- **Amigos** por código de amigo.
- **Lembrete diário** opcional por notificação local.

### Três idiomas, em duas escolhas
- **Idioma do app**: português, espanhol ou francês (interface, traduções e dicas).
- **Idioma que quero aprender**: inglês, espanhol ou francês. Cada idioma tem as próprias conversas com os Ringos.
- Dá para usar o app no mesmo idioma que se pratica, para **imersão total** (as traduções passam a vir em português).

### Conta e acessibilidade
- Cadastro por e-mail e senha, ou **login com Google** (via Supabase; não aparece no iPhone).
- Tema **claro, escuro** ou igual ao celular.
- Layout que rola e respeita fontes grandes, com testes de acessibilidade nas telas.

---

## Como a IA é usada (e controlada)

A IA gera as respostas dos Ringos, mas **não é confiada às cegas**:

- **Prompt por personagem**: cada Ringo tem papel, jeito de reagir, de corrigir e vocabulário próprios, escritos de forma neutra e montados no idioma da conversa.
- **Resposta estruturada**: a IA devolve um JSON (resposta, correção, tradução, dica) que o servidor valida antes de enviar ao app.
- **Provedor intercambiável**: funciona com qualquer API no formato da OpenAI (hoje, a **Groq**), com modelo reserva e novas tentativas; também roda com **Ollama local**, sem internet.
- **Regras de segurança**: os Ringos não pedem dados pessoais, não produzem conteúdo impróprio e orientam a procurar um adulto de confiança (ou o CVV, 188) em situações de risco.
- **Proteção contra abuso**: limite de mensagens por minuto, tamanho máximo de corpo e denúncia de respostas.
- **Transparência**: o app avisa que "o Ringo é alimentado por IA e pode haver erros".

---

## Arquitetura

```mermaid
flowchart LR
    subgraph Celular["App (Flutter)"]
        UI[Telas e chat]
        SS[(Sessão segura)]
    end

    subgraph Nuvem["Render (Docker)"]
        API[API ASP.NET Core 9]
        WWW[Páginas legais<br/>privacidade, termos, excluir conta]
    end

    DB[(PostgreSQL<br/>Neon)]
    IA[IA no formato OpenAI<br/>Groq]
    SB[Supabase<br/>login com Google]

    UI -- HTTPS + JWT --> API
    UI --- SS
    UI -- login social --> SB
    SB -- token --> API
    API --> DB
    API -- prompt do Ringo --> IA
    API --- WWW
```

**App (Flutter)**: telas, navegação, sessão, voz, notificações e traduções. Fala com o servidor por HTTPS com um token JWT guardado em armazenamento seguro.

**Servidor (ASP.NET Core)**: regras de negócio, autenticação, integração com a IA, histórico de conversas, XP, missões, conquistas, ranking e LGPD. Usa Entity Framework Core com PostgreSQL.

**Camada de segurança**: limitador de requisições por rota, cabeçalhos de segurança, tamanho máximo de corpo, senhas com hash, validação de e-mail/nome/senha e Swagger fechado em produção.

---

## Tecnologias

| Camada | Tecnologias |
|---|---|
| App | Flutter 3.44 / Dart 3.10, `google_fonts`, `lottie`, `flutter_svg`, `confetti` |
| Voz e notificações | `speech_to_text`, `flutter_tts`, `flutter_local_notifications` |
| Sessão e dados locais | `flutter_secure_storage`, `shared_preferences` |
| Idiomas do app | `gen-l10n` (arquivos `.arb` em pt, es e fr) |
| Login social | `supabase_flutter`, `app_links` |
| Outros | `url_launcher`, `share_plus` |
| Servidor | C#, ASP.NET Core 9, Entity Framework Core, Npgsql, JWT |
| Banco | PostgreSQL (Neon na nuvem) |
| IA | API no formato OpenAI (Groq), com Ollama como opção local |
| Infra | Docker, Render (Blueprint), GitHub Actions |
| Design | Figma |

---

## Estrutura do repositório

```text
ringolingo/
├── backend/                  Servidor ASP.NET Core
│   ├── Controllers/          Rotas: Auth, Chat, Cenas, Usuario, Missões, Conquista, Personas
│   ├── Service/              Regras: IA, XP, missões, conquistas, LGPD, segurança
│   ├── Models/               Entidades e DTOs
│   ├── Data/                 Contexto do banco e dados iniciais (Ringos)
│   └── wwwroot/              Imagens dos Ringos e páginas legais
├── frontend/                 App Flutter
│   ├── lib/pages/            Telas
│   ├── lib/widgets/          Pedaços de tela reutilizáveis
│   ├── lib/services/         Chamadas à API, sessão, voz, lembretes
│   ├── lib/providers/        Estado do usuário logado
│   ├── lib/l10n/             Traduções (pt, es, fr)
│   ├── tool/                 Gerador das traduções
│   └── test/                 Testes do app
├── tests/Ringolingo.Tests/   Testes do servidor (xUnit)
├── docs/img/                 Imagens deste README
├── API.md                    Documentação de todas as rotas
├── DEPLOY.md                 Passo a passo do deploy (Neon + Render)
├── LOJAS.md                  Guia da Google Play e da App Store
└── render.yaml               Blueprint do Render
```

---

## Rodando na sua máquina

### Pré-requisitos
- [.NET SDK 9](https://dotnet.microsoft.com/download)
- [Flutter 3.44+](https://docs.flutter.dev/get-started/install)
- PostgreSQL local
- Uma chave de IA no formato OpenAI (por exemplo, a [Groq](https://console.groq.com/keys), que tem plano grátis)

### 1. Servidor

Crie `backend/.env.local` (já ignorado pelo git) com as variáveis abaixo. **Nunca** coloque esse arquivo no repositório.

```bash
AppSettings__Token=<chave aleatória com 64+ caracteres>
IA__Provedor=openai
IA__BaseUrl=https://api.groq.com/openai/v1
IA__Modelo=openai/gpt-oss-120b
IA__ApiKey=<sua chave da IA>
```

A chave dos logins pode ser gerada com:

```bash
openssl rand -base64 64
```

Depois suba o servidor:

```bash
./backend/rodar-local.sh
```

Ele fica em `http://localhost:5269` (no emulador Android, `http://10.0.2.2:5269`). Confira em `http://localhost:5269/saude`. Em desenvolvimento, o Swagger abre em `/swagger`. As tabelas são criadas sozinhas na primeira vez.

### 2. App

```bash
cd frontend
flutter pub get
flutter run --dart-define=API_URL=http://localhost:5269
```

Para ver no navegador, use `-d chrome`; para o emulador Android, use `API_URL=http://10.0.2.2:5269`.

### Traduções

Os textos do app ficam em `frontend/tool/gerar_traducoes.py`. Depois de mudar algum texto:

```bash
cd frontend && python3 tool/gerar_traducoes.py && flutter gen-l10n
```

---

## Testes e CI

| Parte | Comando | O que cobre |
|---|---|---|
| Servidor | `dotnet test tests/Ringolingo.Tests/Ringolingo.Tests.csproj` | XP, missões, conquistas, cenas, idiomas, formato das respostas da IA, segurança, senhas e LGPD |
| App | `cd frontend && flutter analyze && flutter test` | Login, cadastro com aceite, chat, cenas, idiomas, acessibilidade e textos traduzíveis |

O **GitHub Actions** (`.github/workflows/ci.yml`) compila o servidor, roda os testes e analisa/testa o app a cada push e pull request.

---

## Colocando na nuvem

O servidor roda no **Render** (Docker, plano grátis) e o banco no **Neon** (PostgreSQL). O arquivo [`render.yaml`](render.yaml) descreve tudo; os segredos (`DATABASE_URL`, `AppSettings__Token`, `IA__ApiKey`) são informados no painel do Render e **nunca vão para o git**.

O passo a passo completo está em **[DEPLOY.md](DEPLOY.md)**. Depois do deploy, confira:

- `/saude` responde `{"status":"ok"}` quando o servidor e o banco estão no ar;
- as páginas `/privacidade.html`, `/termos.html` e `/excluir-conta.html` abrem.

No plano grátis o servidor "dorme" depois de 15 minutos sem uso, e o primeiro acesso depois disso demora cerca de 1 minuto.

Para gerar um app apontando para a nuvem:

```bash
cd frontend && flutter build apk --release --dart-define=API_URL=https://SEU-SERVICO.onrender.com
```

---

## Privacidade e LGPD

O app foi preparado para a **Lei Geral de Proteção de Dados (Lei 13.709/2018)**:

| Direito ou regra | Como o RingoLingo atende |
|---|---|
| Informação clara | Política de Privacidade e Termos de Uso em páginas públicas e dentro do app |
| Consentimento e idade mínima | Cadastro com aceite dos termos e confirmação de **13 anos ou mais**; contas antigas veem uma tela de aceite no próximo login |
| Correção | Perfil → **Editar nome** |
| Acesso e portabilidade | Perfil → **Baixar meus dados** (arquivo JSON com tudo o que o servidor guarda) |
| Eliminação | Perfil → **Excluir conta**, que apaga a conta e os dados associados |
| Retenção | Denúncias são apagadas depois de 180 dias |
| Minimização | Sem rastreamento, sem anúncios e sem venda de dados; o Firebase Analytics foi removido |
| Segurança | HTTPS, senhas com hash, limite de requisições e dados enviados à IA sem o e-mail |

O responsável (controlador) é a **RingoTeam**. As páginas legais ainda trazem o aviso "e-mail de contato a definir antes da publicação" e precisam receber o e-mail oficial antes de ir para as lojas.

---

## Publicação nas lojas

O app tem o ID **`br.com.ringoteam.ringolingo`** (Android e iOS), o manifesto de privacidade da Apple e as regras que as lojas pedem (excluir conta dentro do app, denúncia de conteúdo gerado por IA, login social conforme a regra 4.8 da Apple).

O guia **[LOJAS.md](LOJAS.md)** traz as respostas para os formulários de *Segurança dos dados* (Google Play) e *App Privacy* (App Store), as justificativas de cada permissão e o checklist antes de enviar.

---

## Banco de dados

Modelagem feita antes da implementação. O banco atual é PostgreSQL; as entidades principais são usuários, personas (Ringos), sessões e mensagens de chat, histórico de XP, missões e conquistas dos usuários, amizades e denúncias.

### Modelo conceitual

<img width="1447" height="764" alt="Modelo conceitual do banco de dados" src="https://github.com/user-attachments/assets/ac038201-712f-4df0-8c43-61919e8502d2" />

### Modelo lógico

<img width="1576" height="523" alt="Modelo lógico do banco de dados" src="https://github.com/user-attachments/assets/4a4e6b1b-9696-42cd-9d7a-a61d540c19a6" />

---

## API

Todas as rotas, com exemplos de corpo, respostas, erros e limites de uso, estão em **[API.md](API.md)**. Em resumo:

| Grupo | Rotas |
|---|---|
| Autenticação | `POST /Controller/CadastroUsuario`, `POST /Controller/LoginUsuario`, `GET /Controller/loginSocial` |
| Chat | `POST /Chat/EnviarMensagem`, `GET /Chat/Ultimas`, `GET /Chat/Historico`, `GET /Chat/Correcoes`, `POST /Chat/Traduzir`, `POST /Chat/Denunciar`, `DELETE /Chat/ReiniciarChat` |
| Cenas | `GET /Chat/Cenas`, `POST /Chat/Cenas/Iniciar`, `POST /Chat/Cenas/Enviar` |
| Usuário | `GET /Usuario`, `Streak`, `XP`, `Resumo`, `Ranking`, `Amigos`, `Idiomas`, `PUT /Usuario/Foto`, `PUT /Usuario/Nome` |
| LGPD | `POST /Usuario/AceitarTermos`, `GET /Usuario/MeusDados`, `DELETE /Usuario` |
| Jogo | `GET /Missões`, `GET /Conquista`, `GET /Personas` |
| Infra | `GET /saude` |

<p align="center"><img src="docs/img/api-swagger.jpg" width="620" alt="Swagger do RingoLingo" /><br /><sub>Swagger (disponível só em desenvolvimento)</sub></p>

---

## Roadmap

- Novos Ringos e novos cenários de conversa
- Mais idiomas para praticar
- Personalização do aprendizado conforme os erros mais comuns de cada pessoa
- Mais missões, conquistas e eventos de gamificação
- Publicação na Google Play e na App Store

---

## Equipe

Projeto desenvolvido pela **RingoTeam**.

| Integrante | Função |
|---|---|
| **Marlon Lara** | Desenvolvimento Frontend & Design |
| **Caio Alonso** | Desenvolvimento Backend |
| **Otávio Augusto** | Suporte ao Design |
| **Pedro Ryan** | Suporte ao Desenvolvimento |

---

<div align="center">

Feito com carinho pela **RingoTeam**.

</div>
