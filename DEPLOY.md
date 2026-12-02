# Colocando o RingoLingo na nuvem

O servidor roda de graça no **Render**, e o banco de dados no **Neon**. O Neon é usado porque o Postgres grátis do próprio Render é apagado depois de 30 dias.

| Parte | Onde | Plano grátis |
|---|---|---|
| Servidor (.NET, Docker) | Render | Dorme depois de 15 min sem uso; a primeira requisição depois disso leva cerca de 1 minuto |
| Banco (Postgres) | Neon | 0,5–1 GB e não expira |
| IA | Groq | A chave grátis da sua conta |

Nenhuma chave vai para o git: tudo fica nas variáveis do painel do Render.

---

## 1. Banco no Neon
1. Entre em <https://neon.com> e crie um projeto (ex.: `ringolingo`). Na região, escolha **AWS US East (N. Virginia)**, a mesma região do servidor.
2. Em **Connection string**, copie o endereço. Ele começa com `postgresql://` e termina com `?sslmode=require`. Esse é o `DATABASE_URL`.

As tabelas são criadas sozinhas na primeira vez que o servidor sobe.

## 2. Duas chaves novas
- **Chave dos logins** (`AppSettings__Token`): gere uma nova. Não reaproveite a antiga, que está no histórico do git.
  ```bash
  openssl rand -base64 64
  ```
- **Chave da IA** (`IA__ApiKey`): em <https://console.groq.com/keys>, crie uma chave nova e apague a antiga, que já passou pelo chat.

## 3. Servidor no Render
Se já existe um serviço chamado `ringolingo` no seu Render (o antigo), **apague-o antes**. Assim o novo fica com o endereço `https://ringolingo.onrender.com`, que é o padrão do app.

1. Em <https://dashboard.render.com>: **New → Blueprint**.
2. Conecte o GitHub e escolha o repositório `ringolingo`. O Render lê o `render.yaml`.
3. Ele pede as 3 variáveis secretas: cole `DATABASE_URL`, `AppSettings__Token` e `IA__ApiKey`.
4. **Apply**. O primeiro deploy leva alguns minutos.

O `render.yaml` publica a branch **`dev`**. Cada merge na `dev` publica de novo. Para publicar a partir de outra branch, troque `branch:` no arquivo.

## 4. Conferir
- <https://ringolingo.onrender.com/saude>: deve mostrar `{"status":"ok"}`.
- <https://ringolingo.onrender.com/privacidade.html>, `/termos.html` e `/excluir-conta.html`: as páginas que as lojas pedem.
- Em **Logs**, no Render: não pode aparecer `[erro]`.

## 5. App apontando para a nuvem
O app já usa `https://ringolingo.onrender.com` por padrão:
```bash
cd frontend && flutter build apk --release
```
Se o serviço ganhou outro nome, informe o endereço:
```bash
flutter build apk --release --dart-define=API_URL=https://SEU-NOME.onrender.com
```

O login com Google não precisa de mudança no Supabase: o retorno é pelo link `ringolingo://login-callback`, que não depende do servidor.

## Problemas comuns
| Sintoma | Causa | Solução |
|---|---|---|
| O deploy falha com "Configure AppSettings__Token..." | Chave ausente ou com menos de 64 caracteres | Gere com `openssl rand -base64 64` |
| Erro de SSL/certificado com o banco | O provedor do banco não tem certificado público | Adicione `DB_SSL_MODE=Require` nas variáveis |
| O app demora no primeiro acesso | O plano grátis "dormiu" | Normal. Opcional: um serviço como o cron-job.org chamando `/saude` a cada 10 minutos mantém o servidor acordado (cabe nas 750 h grátis por mês) |
| O chat responde "O Ringo está indisponível" | Chave da IA errada ou limite da Groq | Confira `IA__ApiKey` e os logs |
