# Publicando o RingoLingo nas lojas

Guia do que preencher na **Google Play** e na **App Store**. O app já vem preparado: aceite dos termos com idade mínima de 13 anos, excluir conta, baixar os dados, editar o nome e páginas legais no servidor.

- **ID do app** (Android e iOS): `br.com.ringoteam.ringolingo`
- **Responsável (controlador dos dados)**: RingoTeam
- **Páginas legais** (precisam estar no ar; veja `DEPLOY.md`):
  - Política de privacidade: `https://ringolingo.onrender.com/privacidade.html`
  - Termos de uso: `https://ringolingo.onrender.com/termos.html`
  - Excluir conta (pedida pela Google): `https://ringolingo.onrender.com/excluir-conta.html`

---

## Antes de enviar (checklist)
- [ ] **E-mail de contato**: troque o texto "e-mail de contato a definir antes da publicação" nas 3 páginas de `backend/wwwroot/` e use o mesmo e-mail nas lojas.
- [ ] **Servidor no ar** (Render + Neon, veja `DEPLOY.md`), com as páginas acima abrindo.
- [ ] **Ícone e nome**: o nome que aparece no celular é "RingoLingo".
- [ ] **Capturas de tela**: pelo menos 2 do celular (Google) e as de 6,9" e 13" (Apple).
- [ ] **Conta de teste** para os revisores (e-mail e senha de uma conta criada só para isso). Escreva isso no campo de notas da revisão, **nunca no git**.
- [ ] **Android: chave de assinatura (upload key)**. Gere uma vez e guarde fora do git:
  ```bash
  keytool -genkey -v -keystore ~/ringolingo-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
  ```
  Depois crie `frontend/android/key.properties` (já ignorado pelo git) com `storePassword`, `keyPassword`, `keyAlias=upload` e `storeFile` (o caminho do `.jks`). O `build.gradle.kts` já usa esse arquivo quando ele existe; sem ele, o release sai assinado com a chave de debug, que a Play não aceita.
- [ ] **iOS: manifesto de privacidade**. O arquivo `frontend/ios/Runner/PrivacyInfo.xcprivacy` já existe, mas precisa ser **adicionado ao alvo Runner no Xcode** (arraste o arquivo para a pasta Runner e marque "Runner" em Target Membership).
- [ ] **Custos**: Google Play US$ 25 (uma vez); Apple Developer US$ 99 por ano. Para enviar ao iOS é preciso um Mac com Xcode.

Gerar os arquivos:
```bash
cd frontend && flutter build appbundle --release
```
```bash
cd frontend && flutter build ipa --release
```

---

## Google Play: Segurança dos dados (Data safety)
| Pergunta | Resposta |
|---|---|
| Coleta ou compartilha dados? | Sim, coleta |
| Os dados são criptografados em trânsito? | Sim (HTTPS) |
| O usuário pode pedir a exclusão? | Sim, no app (Perfil → Excluir conta) e pelo link de excluir conta |
| Compartilha com terceiros? | Não. A IA (Groq) e o login com Google (Supabase) são **prestadores de serviço**, que a Google não conta como "compartilhamento" |

Dados coletados (todos **obrigatórios**, finalidade **Funcionalidade do app** e **Gerenciamento da conta**, nenhum para publicidade):
| Categoria | Tipo |
|---|---|
| Informações pessoais | Nome, E-mail, IDs do usuário |
| Mensagens | Outras mensagens no app (as conversas com os Ringos) |
| Fotos | Foto do perfil (só a URL) |
| Atividade no app | Interações no app (XP, missões, conquistas) |

O app **não** coleta localização, contatos, dados financeiros, de saúde nem identificadores de publicidade. O áudio do microfone vira texto pelo reconhecimento de fala do próprio sistema (Android ou iOS); só o texto chega ao servidor do RingoLingo.

## Google Play: outras seções
- **Público-alvo**: 13 anos ou mais (13–15, 16–17 e 18+). **Não** marque menores de 13. O app pede a confirmação de idade no cadastro.
- **Classificação de conteúdo** (questionário IARC): app educativo; há conteúdo gerado por IA e interação entre usuários limitada (amigos e ranking, sem chat entre pessoas); há botão de denúncia nas respostas da IA.
- **Anúncios**: não contém anúncios.
- **Acesso ao app**: informe a conta de teste.
- **Permissões** (justificativas):
  | Permissão | Por quê |
  |---|---|
  | `RECORD_AUDIO` | Falar com os Ringos (reconhecimento de fala) |
  | `POST_NOTIFICATIONS` | Lembrete diário de estudo, que a pessoa liga no Perfil |
  | `RECEIVE_BOOT_COMPLETED` | Reagendar esse lembrete depois de reiniciar o celular |
  | `INTERNET` | Falar com o servidor |
- **Apps com IA generativa**: a Google pede um jeito de denunciar respostas ofensivas. Já existe (botão de denúncia no chat).

## App Store: Privacidade do app (App Privacy)
- **Rastreamento (tracking)**: Não.
- Dados coletados, todos **vinculados à identidade** e **não usados para rastreamento**, finalidade **Funcionalidade do app**:
  - Informações de contato: Nome, E-mail
  - Identificadores: ID do usuário
  - Conteúdo do usuário: Outro conteúdo do usuário (conversas), Fotos (foto do perfil)
  - Uso: Interação com o produto
- Isso bate com o `PrivacyInfo.xcprivacy`.

## App Store: regras que o app já atende
- **5.1.1(v) Excluir conta dentro do app**: Perfil → Excluir conta.
- **4.8 Login com Apple**: o login com Google fica **escondido no iPhone**; lá só há e-mail e senha, então "Entrar com Apple" não é obrigatório. Se um dia o Google voltar no iOS, será preciso adicionar o login com Apple.
- **1.2 Conteúdo gerado (IA)**: regras de segurança nos Ringos e botão de denúncia.
- **Criptografia**: `ITSAppUsesNonExemptEncryption = false` no `Info.plist` (o app só usa o HTTPS padrão), assim a Apple não pergunta a cada envio.
- **Faixa etária**: responda o questionário; o resultado esperado é 12+ ou 13+.
- **Permissões**: os textos do microfone e do reconhecimento de fala já estão no `Info.plist`.

## LGPD dentro do app (resumo)
| Direito | Onde |
|---|---|
| Informação (o que coletamos e por quê) | Perfil → Política de privacidade; páginas `privacidade.html` e `termos.html` |
| Consentimento e idade mínima | Cadastro (duas caixas); quem já tinha conta vê a tela de aceite no próximo login |
| Correção | Perfil → Editar nome |
| Acesso e portabilidade | Perfil → Baixar meus dados (arquivo JSON) |
| Eliminação | Perfil → Excluir conta |
| Retenção | Denúncias apagadas depois de 180 dias; o resto, ao excluir a conta |
