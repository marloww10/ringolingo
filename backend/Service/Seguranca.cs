using System.Net.Mail;
using System.Security.Claims;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;

namespace Ringolingo.Service
{
    /// <summary>
    /// Regras de segurança num lugar só (e testáveis): cadastro, e-mail,
    /// token, código de amigo, foto de perfil e login social.
    /// </summary>
    public static class Seguranca
    {
        // ------------------------------------------------------------------
        // Token (JWT) do app
        // ------------------------------------------------------------------

        public const string EmissorToken = "ringolingo-api";
        public const string PublicoToken = "ringolingo-app";
        public static readonly TimeSpan ValidadeToken = TimeSpan.FromDays(60);

        /// <summary>HS512 precisa de pelo menos 64 bytes de chave.</summary>
        public const int TamanhoMinimoChave = 64;

        /// <summary>
        /// Chave que assina os tokens (AppSettings:Token). Sem ela, ou curta
        /// demais, o servidor não sobe: assim nunca roda com chave fraca.
        /// </summary>
        public static byte[] ChaveDoToken(IConfiguration configuracao)
        {
            var chave = configuracao["AppSettings:Token"]
                        ?? Environment.GetEnvironmentVariable("AppSettings__Token");
            var bytes = Encoding.UTF8.GetBytes(chave ?? "");
            if (bytes.Length < TamanhoMinimoChave)
                throw new InvalidOperationException(
                    $"Configure AppSettings__Token com uma chave aleatória de pelo menos {TamanhoMinimoChave} caracteres " +
                    "(ex.: openssl rand -base64 64).");
            return bytes;
        }

        /// <summary>Como o servidor confere cada token recebido.</summary>
        public static Microsoft.IdentityModel.Tokens.TokenValidationParameters ParametrosDoToken(byte[] chave) => new()
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new Microsoft.IdentityModel.Tokens.SymmetricSecurityKey(chave),
            ValidAlgorithms = [Microsoft.IdentityModel.Tokens.SecurityAlgorithms.HmacSha512],
            ValidateIssuer = true,
            ValidIssuer = EmissorToken,
            ValidateAudience = true,
            ValidAudience = PublicoToken,
            ValidateLifetime = true,
            RequireExpirationTime = true,
            ClockSkew = TimeSpan.FromMinutes(1),
        };

        // ------------------------------------------------------------------
        // Cadastro
        // ------------------------------------------------------------------

        public const int NomeMinimo = 2, NomeMaximo = 40;
        public const int SenhaMinima = 8, SenhaMaxima = 128;
        public const int EmailMaximo = 254;

        /// <summary>E-mail sempre em minúsculas e sem espaços: "Ana@X.com" e "ana@x.com" são a mesma conta.</summary>
        public static string NormalizarEmail(string? email) => (email ?? "").Trim().ToLowerInvariant();

        /// <summary>Nome sem espaços nas pontas e sem caracteres de controle.</summary>
        public static string NormalizarNome(string? nome) =>
            new string((nome ?? "").Where(c => !char.IsControl(c)).ToArray()).Trim();

        public static bool EmailValido(string email)
        {
            if (email.Length == 0 || email.Length > EmailMaximo) return false;
            try
            {
                var endereco = new MailAddress(email);
                return endereco.Address == email && endereco.Host.Contains('.', StringComparison.Ordinal);
            }
            catch (FormatException)
            {
                return false;
            }
        }

        /// <summary>Mensagem de erro do cadastro, ou null se estiver tudo certo.</summary>
        public static string? ValidarCadastro(string nome, string email, string? senha, string? confirmacao)
        {
            if (nome.Length < NomeMinimo || nome.Length > NomeMaximo)
                return $"O nome deve ter entre {NomeMinimo} e {NomeMaximo} caracteres.";
            if (!EmailValido(email))
                return "E-mail inválido.";
            if (senha == null || senha.Length < SenhaMinima || senha.Length > SenhaMaxima)
                return $"A senha deve ter entre {SenhaMinima} e {SenhaMaxima} caracteres.";
            if (!senha.Any(char.IsLetter) || !senha.Any(char.IsDigit))
                return "A senha precisa ter letras e números.";
            if (confirmacao != null && confirmacao != senha)
                return "As senhas não coincidem.";
            return null;
        }

        // ------------------------------------------------------------------
        // Código de amigo
        // ------------------------------------------------------------------

        // Sem letras/números que se confundem (0/O, 1/I/L).
        private const string AlfabetoCodigo = "ABCDEFGHJKMNPQRSTUVWXYZ23456789";
        private const int TamanhoCodigo = 8; // 31^8 ≈ 850 bilhões de combinações

        /// <summary>
        /// Código aleatório (antes era calculado a partir do Id, e qualquer um
        /// conseguia o código de todo mundo).
        /// </summary>
        public static string NovoCodigoAmigo() =>
            "RINGO-" + RandomNumberGenerator.GetString(AlfabetoCodigo, TamanhoCodigo);

        /// <summary>"ringo-abcd 2345" → "RINGO-ABCD2345"; null se não tiver o formato.</summary>
        public static string? NormalizarCodigoAmigo(string? codigo)
        {
            var c = new string((codigo ?? "").ToUpperInvariant().Where(char.IsLetterOrDigit).ToArray());
            if (c.StartsWith("RINGO", StringComparison.Ordinal)) c = c[5..];
            return c.Length == TamanhoCodigo && c.All(AlfabetoCodigo.Contains) ? "RINGO-" + c : null;
        }

        // ------------------------------------------------------------------
        // Foto de perfil
        // ------------------------------------------------------------------

        /// <summary>
        /// Fora as imagens dos Ringos, só aceita a foto da conta Google (https).
        /// Um link qualquer aparecia para outros usuários no ranking: dava para
        /// mostrar imagem imprópria ou descobrir o IP de quem abrisse o ranking.
        /// </summary>
        public static bool FotoExternaPermitida(string url)
        {
            if (url.Length > 500 || !Uri.TryCreate(url, UriKind.Absolute, out var uri)) return false;
            return uri.Scheme == Uri.UriSchemeHttps
                   && uri.IsDefaultPort
                   && string.IsNullOrEmpty(uri.UserInfo)
                   && (uri.Host == "googleusercontent.com" || uri.Host.EndsWith(".googleusercontent.com", StringComparison.Ordinal));
        }

        // ------------------------------------------------------------------
        // Login social (token do Supabase)
        // ------------------------------------------------------------------

        private static readonly string[] ProvedoresQueVerificamEmail = ["google", "facebook", "apple"];

        /// <summary>
        /// O e-mail do token do Supabase só serve para achar uma conta existente
        /// se foi verificado. Sem isso, quem criasse no Supabase uma conta com o
        /// e-mail de outra pessoa (cadastro por e-mail sem confirmação) entraria
        /// na conta dela.
        /// </summary>
        public static bool EmailVerificadoNoSupabase(ClaimsPrincipal usuario)
        {
            var provedor = LerCampoJson(usuario.FindFirst("app_metadata")?.Value, "provider");
            if (provedor is { ValueKind: JsonValueKind.String } p &&
                ProvedoresQueVerificamEmail.Contains(p.GetString()))
                return true;

            var verificado = LerCampoJson(usuario.FindFirst("user_metadata")?.Value, "email_verified");
            return verificado is { ValueKind: JsonValueKind.True };
        }

        private static JsonElement? LerCampoJson(string? json, string campo)
        {
            if (string.IsNullOrWhiteSpace(json)) return null;
            try
            {
                using var doc = JsonDocument.Parse(json);
                return doc.RootElement.ValueKind == JsonValueKind.Object &&
                       doc.RootElement.TryGetProperty(campo, out var valor)
                    ? valor.Clone()
                    : null;
            }
            catch (JsonException)
            {
                return null;
            }
        }

        // ------------------------------------------------------------------
        // Banco
        // ------------------------------------------------------------------

        public const string IndiceEmail = "IX_Usuarios_Email";
        public const string IndiceCodigoAmigo = "IX_Usuarios_CodigoAmigo";
        public const string IndiceMissaoDoDia = "IX_missaoUsuarios_UsuarioId_MissaoId_Data";
        public const string IndiceConquista = "IX_conquistaUsuarios_UsuarioId_ConquistaId";
        public const string IndiceAmizade = "IX_Amizades_UsuarioId_AmigoId";
        public const string IndiceMensagensSessao = "IX_Mensagens_SessaoId";
        public const string IndiceDiaPraticado = "IX_DiasPraticados_UsuarioId_Data";

        /// <summary>
        /// Para um banco que já existia (o EnsureCreated não mexe nele): corrige
        /// os dados que impediriam os índices e cria os índices.
        /// </summary>
        public static readonly string[] AjustesDoBanco =
        [
            @"ALTER TABLE ""Usuarios"" ADD COLUMN IF NOT EXISTS ""CodigoAmigo"" text NULL;",
            // E-mails em minúsculas (só onde não cria duplicata).
            @"UPDATE ""Usuarios"" u SET ""Email"" = lower(trim(u.""Email""))
              WHERE u.""Email"" <> lower(trim(u.""Email""))
                AND NOT EXISTS (SELECT 1 FROM ""Usuarios"" o WHERE o.""Id"" <> u.""Id"" AND lower(trim(o.""Email"")) = lower(trim(u.""Email"")));",
            // Linhas repetidas (de antes dos índices): fica a mais antiga.
            @"DELETE FROM ""missaoUsuarios"" a USING ""missaoUsuarios"" b
              WHERE a.""Id"" > b.""Id"" AND a.""UsuarioId"" = b.""UsuarioId"" AND a.""MissaoId"" = b.""MissaoId"" AND a.""Data"" = b.""Data"";",
            @"DELETE FROM ""conquistaUsuarios"" a USING ""conquistaUsuarios"" b
              WHERE a.""Id"" > b.""Id"" AND a.""UsuarioId"" = b.""UsuarioId"" AND a.""ConquistaId"" = b.""ConquistaId"";",
            @"DELETE FROM ""Amizades"" a USING ""Amizades"" b
              WHERE a.""Id"" > b.""Id"" AND a.""UsuarioId"" = b.""UsuarioId"" AND a.""AmigoId"" = b.""AmigoId"";",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceEmail}"" ON ""Usuarios"" (""Email"");",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceCodigoAmigo}"" ON ""Usuarios"" (""CodigoAmigo"");",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceMissaoDoDia}"" ON ""missaoUsuarios"" (""UsuarioId"", ""MissaoId"", ""Data"");",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceConquista}"" ON ""conquistaUsuarios"" (""UsuarioId"", ""ConquistaId"");",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceAmizade}"" ON ""Amizades"" (""UsuarioId"", ""AmigoId"");",
            $@"CREATE INDEX IF NOT EXISTS ""{IndiceMensagensSessao}"" ON ""Mensagens"" (""SessaoId"");",
            $@"CREATE UNIQUE INDEX IF NOT EXISTS ""{IndiceDiaPraticado}"" ON ""DiasPraticados"" (""UsuarioId"", ""Data"");",
        ];
    }
}
