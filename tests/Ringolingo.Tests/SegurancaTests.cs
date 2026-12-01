using System.IdentityModel.Tokens.Jwt;
using System.Security.Claims;
using System.Text;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Configuration;
using Microsoft.IdentityModel.Tokens;
using Ringolingo.Controllers;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.AuthService;
using Ringolingo.Service.IAService;
using Ringolingo.Service.SenhaService;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

/// <summary>Cada falha encontrada no teste de segurança vira um teste aqui.</summary>
public class SegurancaTests
{
    private static readonly string Chave = new('k', 80);

    private static IConfiguration Config(string? chave = null) =>
        new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?> { ["AppSettings:Token"] = chave ?? Chave })
            .Build();

    private static (AppDbContext Db, AuthService Auth, SenhaService Senhas) Montar()
    {
        var db = BancoDeTeste.Criar();
        var senhas = new SenhaService(Config());
        return (db, new AuthService(db, senhas, new XpService(db)), senhas);
    }

    private static UsuarioCadastrar Cadastro(string nome, string email, string senha) =>
        new() { Nome = nome, Email = email, Senha = senha, ConfirmarSenha = senha };

    // ---------------------------------------------------------------- cadastro

    [Theory]
    [InlineData("A", "ana@x.com", "senha123")]               // nome curto
    [InlineData("Ana", "ana@x", "senha123")]                 // e-mail sem domínio
    [InlineData("Ana", "ana@x.com", "1")]                    // senha curta
    [InlineData("Ana", "ana@x.com", "somenteletras")]        // sem números
    [InlineData("Ana", "ana@x.com", "12345678")]             // sem letras
    public void Cadastro_fraco_e_recusado(string nome, string email, string senha)
    {
        Assert.NotNull(Seguranca.ValidarCadastro(nome, email, senha, senha));
    }

    [Fact]
    public void Nome_gigante_e_recusado()
    {
        Assert.NotNull(Seguranca.ValidarCadastro(new string('N', 20000), "ana@x.com", "senha123", "senha123"));
        Assert.Null(Seguranca.ValidarCadastro("Ana Clara", "ana@x.com", "senha123", "senha123"));
    }

    [Fact]
    public async Task Mesmo_email_com_maiusculas_e_a_mesma_conta()
    {
        var (_, auth, _) = Montar();
        Assert.True((await auth.CadastroUsuario(Cadastro("Ana", "Ana@Exemplo.com", "senha123"))).status);

        var repetido = await auth.CadastroUsuario(Cadastro("Outra", "ana@exemplo.COM ", "senha123"));
        Assert.False(repetido.status);

        var login = await auth.LoginUsuario(new UsuarioLogin { Email = "ANA@exemplo.com", Senha = "senha123" });
        Assert.True(login.status);
    }

    [Fact]
    public async Task Senha_gigante_nem_chega_ao_hash()
    {
        var (_, auth, _) = Montar();
        await auth.CadastroUsuario(Cadastro("Ana", "ana@x.com", "senha123"));
        var r = await auth.LoginUsuario(new UsuarioLogin { Email = "ana@x.com", Senha = new string('a', 1_000_000) });
        Assert.False(r.status);
    }

    // ---------------------------------------------------------------- token

    [Fact]
    public void Servidor_nao_sobe_com_chave_curta()
    {
        Assert.Throws<InvalidOperationException>(() => Seguranca.ChaveDoToken(Config("curta")));
        Assert.Throws<InvalidOperationException>(() => Seguranca.ChaveDoToken(Config("")));
    }

    [Fact]
    public void Token_sem_dados_pessoais_e_com_validade_curta()
    {
        var (db, _, senhas) = Montar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        var token = new JwtSecurityTokenHandler().ReadJwtToken(senhas.CriarToken(usuario));

        Assert.Equal(usuario.Id.ToString(), token.Claims.Single(c => c.Type == "UserId").Value);
        Assert.DoesNotContain(token.Claims, c => c.Type is "Email" or "email");
        Assert.Equal(Seguranca.EmissorToken, token.Issuer);
        Assert.Contains(Seguranca.PublicoToken, token.Audiences);
        Assert.True(token.ValidTo <= DateTime.UtcNow.AddDays(61));
        Assert.Equal(SecurityAlgorithms.HmacSha512, token.Header.Alg);
    }

    private static string Forjar(SigningCredentials cred, string? emissor = Seguranca.EmissorToken,
        string? publico = Seguranca.PublicoToken, DateTime? expira = null) =>
        new JwtSecurityTokenHandler().WriteToken(new JwtSecurityToken(
            emissor, publico, [new Claim("UserId", "1")],
            notBefore: DateTime.UtcNow.AddHours(-2),
            expires: expira ?? DateTime.UtcNow.AddHours(1),
            signingCredentials: cred));

    [Fact]
    public void Tokens_fora_do_padrao_sao_recusados()
    {
        var chave = Encoding.UTF8.GetBytes(Chave);
        var parametros = Seguranca.ParametrosDoToken(chave);
        var handler = new JwtSecurityTokenHandler();
        var hs512 = new SigningCredentials(new SymmetricSecurityKey(chave), SecurityAlgorithms.HmacSha512);

        handler.ValidateToken(Forjar(hs512), parametros, out _); // o certo passa

        // mesma chave, outro algoritmo
        Assert.ThrowsAny<SecurityTokenException>(() => handler.ValidateToken(
            Forjar(new SigningCredentials(new SymmetricSecurityKey(chave), SecurityAlgorithms.HmacSha256)), parametros, out _));
        // outra chave
        Assert.ThrowsAny<SecurityTokenException>(() => handler.ValidateToken(
            Forjar(new SigningCredentials(new SymmetricSecurityKey(new byte[80]), SecurityAlgorithms.HmacSha512)), parametros, out _));
        // tokens antigos (sem emissor/público) e de outros sistemas
        Assert.ThrowsAny<SecurityTokenException>(() => handler.ValidateToken(Forjar(hs512, null, null), parametros, out _));
        Assert.ThrowsAny<SecurityTokenException>(() => handler.ValidateToken(Forjar(hs512, publico: "outro-app"), parametros, out _));
        // vencido
        Assert.ThrowsAny<SecurityTokenException>(() => handler.ValidateToken(
            Forjar(hs512, expira: DateTime.UtcNow.AddMinutes(-5)), parametros, out _));
        // sem assinatura
        var semAssinatura = string.Join('.', Forjar(hs512).Split('.')[..2]) + ".";
        Assert.ThrowsAny<Exception>(() => handler.ValidateToken(semAssinatura, parametros, out _));
    }

    // ---------------------------------------------------------------- login social

    private static ClaimsPrincipal TokenSupabase(string provedor, bool? emailVerificado)
    {
        var claims = new List<Claim> { new("app_metadata", $$"""{"provider":"{{provedor}}","providers":["{{provedor}}"]}""") };
        if (emailVerificado != null)
            claims.Add(new("user_metadata", $$"""{"email_verified":{{(emailVerificado.Value ? "true" : "false")}}}"""));
        return new ClaimsPrincipal(new ClaimsIdentity(claims, "teste"));
    }

    [Fact]
    public void Email_so_conta_como_verificado_quando_o_supabase_confirma()
    {
        Assert.True(Seguranca.EmailVerificadoNoSupabase(TokenSupabase("google", null)));
        Assert.True(Seguranca.EmailVerificadoNoSupabase(TokenSupabase("email", true)));
        Assert.False(Seguranca.EmailVerificadoNoSupabase(TokenSupabase("email", false)));
        Assert.False(Seguranca.EmailVerificadoNoSupabase(TokenSupabase("email", null)));
        Assert.False(Seguranca.EmailVerificadoNoSupabase(new ClaimsPrincipal(new ClaimsIdentity())));
        Assert.False(Seguranca.EmailVerificadoNoSupabase(new ClaimsPrincipal(new ClaimsIdentity(
            [new Claim("app_metadata", "isso não é json")], "teste"))));
    }

    [Fact]
    public async Task Login_social_com_email_nao_verificado_nao_entra_na_conta_de_outra_pessoa()
    {
        var (db, auth, _) = Montar();
        await auth.CadastroUsuario(Cadastro("Vitima", "vitima@x.com", "senha123"));

        var ataque = await auth.LoginSocial("Vitima@X.com", "supabase-do-atacante", "Atacante", emailVerificado: false);

        Assert.False(ataque.status);
        Assert.Null(ataque.Dados);
        Assert.Equal("", db.Usuarios.Single().SupabaseId);
    }

    [Fact]
    public async Task Login_social_verificado_vincula_uma_vez_e_depois_so_pelo_mesmo_id()
    {
        var (db, auth, _) = Montar();
        await auth.CadastroUsuario(Cadastro("Ana", "ana@x.com", "senha123"));

        var google = await auth.LoginSocial("ana@x.com", "supabase-ana", "Ana", emailVerificado: true);
        Assert.True(google.status);
        Assert.Equal("supabase-ana", db.Usuarios.Single().SupabaseId);

        // Outro login do Supabase com o mesmo e-mail não "rouba" a conta já vinculada.
        var outro = await auth.LoginSocial("ana@x.com", "supabase-outro", "Ana", emailVerificado: true);
        Assert.False(outro.status);

        Assert.True((await auth.LoginSocial("ana@x.com", "supabase-ana", "Ana", emailVerificado: false)).status);
        Assert.Single(db.Usuarios);
    }

    [Fact]
    public async Task Login_social_novo_limpa_e_limita_o_nome()
    {
        var (db, auth, _) = Montar();
        var r = await auth.LoginSocial("novo@x.com", "sb-1", new string('A', 500) + "\u0007", emailVerificado: true);
        Assert.True(r.status);
        Assert.True(db.Usuarios.Single().Nome.Length <= Seguranca.NomeMaximo);
        Assert.DoesNotContain('\u0007', db.Usuarios.Single().Nome);
    }

    // ---------------------------------------------------------------- amigos e foto

    [Fact]
    public void Codigo_de_amigo_e_aleatorio_e_aceita_variacoes_de_digitacao()
    {
        var codigos = Enumerable.Range(0, 200).Select(_ => Seguranca.NovoCodigoAmigo()).ToList();
        Assert.Equal(200, codigos.Distinct().Count());
        var codigo = codigos[0];
        Assert.Matches("^RINGO-[A-Z2-9]{8}$", codigo);
        Assert.Equal(codigo, Seguranca.NormalizarCodigoAmigo(codigo.ToLowerInvariant().Replace("-", " ")));
        Assert.Null(Seguranca.NormalizarCodigoAmigo("RINGO-J3P")); // formato antigo (calculado pelo Id)
        Assert.Null(Seguranca.NormalizarCodigoAmigo("' OR 1=1 --"));
    }

    [Theory]
    [InlineData("http://rastreador.exemplo/pixel.png", false)]
    [InlineData("https://rastreador.exemplo/pixel.png", false)]
    [InlineData("https://googleusercontent.com.atacante.com/x.png", false)]
    [InlineData("https://user:senha@lh3.googleusercontent.com/a/x", false)]
    [InlineData("https://lh3.googleusercontent.com:8443/a/x", false)]
    [InlineData("javascript:alert(1)", false)]
    [InlineData("https://lh3.googleusercontent.com/a/ACg8ocK", true)]
    public void Foto_externa_so_da_conta_google(string url, bool permitida)
    {
        Assert.Equal(permitida, Seguranca.FotoExternaPermitida(url));
    }

    private static T ComUsuario<T>(T controller, int usuarioId) where T : ControllerBase
    {
        controller.ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext
            {
                User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("UserId", usuarioId.ToString())], "teste")),
            },
        };
        return controller;
    }

    [Fact]
    public async Task So_adiciona_amigo_com_o_codigo_que_a_pessoa_compartilhou()
    {
        var db = BancoDeTeste.Criar();
        var ana = BancoDeTeste.NovoUsuario(db);
        var beto = BancoDeTeste.NovoUsuario(db);
        var xp = new XpService(db);
        var deAna = ComUsuario(new UsuarioController(xp, db), ana.Id);
        var deBeto = ComUsuario(new UsuarioController(xp, db), beto.Id);

        // Código "calculado" do jeito antigo não funciona mais.
        var antigo = await deAna.AdicionarAmigo(new AdicionarAmigoDto { Codigo = "RINGO-" + (beto.Id * 7919 + 1000) });
        Assert.IsType<BadRequestObjectResult>(antigo);

        // O código real é aleatório e não muda entre chamadas.
        await deBeto.ListarAmigos();
        var codigoDoBeto = db.Usuarios.Single(u => u.Id == beto.Id).CodigoAmigo!;
        await deBeto.ListarAmigos();
        Assert.Equal(codigoDoBeto, db.Usuarios.Single(u => u.Id == beto.Id).CodigoAmigo);

        Assert.IsType<OkObjectResult>(await deAna.AdicionarAmigo(new AdicionarAmigoDto { Codigo = codigoDoBeto }));
        Assert.Equal(2, db.Amizades.Count());
    }

    [Fact]
    public async Task Foto_de_ringo_bloqueado_ou_link_qualquer_e_recusada()
    {
        var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "Garçom", Descricao = "x", ImagemUrl = "/personas/garcom.png", NivelNecessario = 1 });
        db.Personas.Add(new Persona { Nome = "Boyfriend", Descricao = "x", ImagemUrl = "/personas/bf.png", NivelNecessario = 3 });
        db.SaveChanges();
        var aluno = BancoDeTeste.NovoUsuario(db, nivel: 1);
        var c = ComUsuario(new UsuarioController(new XpService(db), db), aluno.Id);

        Assert.IsType<OkObjectResult>(await c.AtualizarFoto(new AtualizarFotoDto { FotoUrl = "/personas/garcom.png" }));
        Assert.IsType<BadRequestObjectResult>(await c.AtualizarFoto(new AtualizarFotoDto { FotoUrl = "/personas/bf.png" }));
        Assert.IsType<BadRequestObjectResult>(await c.AtualizarFoto(new AtualizarFotoDto { FotoUrl = "http://rastreador.exemplo/p.png" }));
        Assert.Equal("/personas/garcom.png", db.Usuarios.Single().FotoUrl);
    }

    // ---------------------------------------------------------------- chat

    private sealed class IaQueNaoPodeSerChamada : IApiService
    {
        public Task<ResultadoIa> GerarResposta(Persona persona, IReadOnlyList<Mensagem> historico, string mensagemUsuario,
            int nivelUsuario, string? nomeUsuario, string idiomaAprendizado, string idiomaNativo, string? objetivoCena = null) =>
            throw new InvalidOperationException("a IA não deveria ser chamada");

        public Task<TraducaoPalavra> TraduzirPalavra(string palavra, string frase, string idiomaAprendizado, string idiomaNativo) =>
            throw new InvalidOperationException("a IA não deveria ser chamada");
    }

    private static ChatController Chat(AppDbContext db, int usuarioId)
    {
        var xp = new XpService(db);
        return ComUsuario(new ChatController(db, new IaQueNaoPodeSerChamada(), xp, new MissaoService(db, xp), new ConquistaService(db, xp)), usuarioId);
    }

    [Fact]
    public async Task Ringo_bloqueado_nao_responde_nem_pela_api()
    {
        var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "Entrevistador", Descricao = "x", NivelNecessario = 5 });
        db.SaveChanges();
        var aluno = BancoDeTeste.NovoUsuario(db, nivel: 1);

        var r = await Chat(db, aluno.Id).EnviarMensagem(new ChatDto { NomePersona = "Entrevistador", Conteudo = "Hello" });

        Assert.Equal(403, Assert.IsAssignableFrom<ObjectResult>(r).StatusCode);
        Assert.Empty(db.Mensagens);
    }

    [Theory]
    [InlineData(0, -5)]
    [InlineData(-3, 1_000_000)]
    public async Task Paginacao_maliciosa_nao_derruba_o_historico(int page, int pageSize)
    {
        var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "Garçom", Descricao = "x" });
        db.SaveChanges();
        var aluno = BancoDeTeste.NovoUsuario(db);

        Assert.IsType<OkObjectResult>(await Chat(db, aluno.Id).GetHistorico("Garçom", page, pageSize));
    }
}
