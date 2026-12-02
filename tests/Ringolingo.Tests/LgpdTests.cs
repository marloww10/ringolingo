using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Extensions.Configuration;
using Ringolingo.Controllers;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.AuthService;
using Ringolingo.Service.SenhaService;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

/// <summary>Regras da LGPD: aceite dos termos, idade mínima, acesso, correção e retenção.</summary>
public class LgpdTests
{
    private static AuthService Auth(AppDbContext db)
    {
        var config = new ConfigurationBuilder()
            .AddInMemoryCollection(new Dictionary<string, string?> { ["AppSettings:Token"] = new string('k', 80) })
            .Build();
        return new AuthService(db, new SenhaService(config), new XpService(db));
    }

    private static UsuarioCadastrar Cadastro(string email, bool? aceite, bool? idade) => new()
    {
        Nome = "Pessoa " + email[..3],
        Email = email,
        Senha = "senha123",
        ConfirmarSenha = "senha123",
        AceitouTermos = aceite,
        Tem13AnosOuMais = idade,
    };

    private static UsuarioController Controller(AppDbContext db, int usuarioId) => new(new XpService(db), db)
    {
        ControllerContext = new ControllerContext
        {
            HttpContext = new DefaultHttpContext
            {
                User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("UserId", usuarioId.ToString())], "teste")),
            },
        },
    };

    // ---------------------------------------------------------------- aceite e idade

    [Fact]
    public async Task Cadastro_sem_aceite_ou_sem_13_anos_e_recusado()
    {
        using var db = BancoDeTeste.Criar();
        var auth = Auth(db);

        var semAceite = await auth.CadastroUsuario(Cadastro("ana@x.com", aceite: false, idade: true));
        var menor = await auth.CadastroUsuario(Cadastro("bia@x.com", aceite: true, idade: false));

        Assert.False(semAceite.status);
        Assert.Contains("Termos", semAceite.Mensagem);
        Assert.False(menor.status);
        Assert.Contains("13 anos", menor.Mensagem);
        Assert.Empty(db.Usuarios);
    }

    [Fact]
    public async Task Cadastro_com_aceite_guarda_data_e_versao()
    {
        using var db = BancoDeTeste.Criar();
        var auth = Auth(db);

        Assert.True((await auth.CadastroUsuario(Cadastro("ana@x.com", aceite: true, idade: true))).status);
        var usuario = db.Usuarios.Single();
        Assert.Equal(Lgpd.VersaoTermos, usuario.VersaoTermos);
        Assert.NotNull(usuario.TermosAceitosEm);

        var login = await auth.LoginUsuario(new UsuarioLogin { Email = "ana@x.com", Senha = "senha123" });
        Assert.False(login.Dados!.TermosPendentes);
    }

    [Fact]
    public async Task App_antigo_cadastra_mas_o_aceite_fica_pendente()
    {
        using var db = BancoDeTeste.Criar();
        var auth = Auth(db);

        Assert.True((await auth.CadastroUsuario(Cadastro("ana@x.com", aceite: null, idade: null))).status);
        Assert.Null(db.Usuarios.Single().VersaoTermos);

        var login = await auth.LoginUsuario(new UsuarioLogin { Email = "ana@x.com", Senha = "senha123" });
        Assert.True(login.Dados!.TermosPendentes);
    }

    [Fact]
    public async Task Aceitar_termos_exige_13_anos_e_registra_a_versao()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        var c = Controller(db, usuario.Id);

        Assert.IsType<BadRequestObjectResult>(await c.AceitarTermos(new AceitarTermosDto { Tem13AnosOuMais = false }));
        Assert.Null(usuario.VersaoTermos);

        Assert.IsType<OkObjectResult>(await c.AceitarTermos(new AceitarTermosDto { Tem13AnosOuMais = true }));
        Assert.Equal(Lgpd.VersaoTermos, usuario.VersaoTermos);
        Assert.False(Lgpd.TermosPendentes(usuario));
    }

    // ---------------------------------------------------------------- acesso e portabilidade

    [Fact]
    public async Task Meus_dados_traz_so_os_dados_da_propria_pessoa_e_nunca_a_senha()
    {
        using var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "Garçom", Descricao = "x" });
        db.SaveChanges();
        var ana = BancoDeTeste.NovoUsuario(db);
        var beto = BancoDeTeste.NovoUsuario(db);
        ana.SenhaHash = [1, 2, 3, 4];
        var persona = db.Personas.Single();
        foreach (var (u, texto) in new[] { (ana, "mensagem da Ana"), (beto, "mensagem do Beto") })
        {
            var sessao = new Sessao { UsuarioId = u.Id, PersonaId = persona.Id, IniciadaEm = Horario.Agora };
            db.Sessaos.Add(sessao);
            db.SaveChanges();
            db.Mensagens.Add(new Mensagem { UsuarioId = u.Id, PersonaId = persona.Id, SessaoId = sessao.Id, Conteudo = texto, EnviadaEm = Horario.Agora, EhIa = false });
        }
        db.SaveChanges();

        var c = Controller(db, ana.Id);
        var resposta = Assert.IsType<OkObjectResult>(await c.MeusDados());
        var json = JsonSerializer.Serialize(resposta.Value);

        Assert.Contains("mensagem da Ana", json);
        Assert.DoesNotContain("mensagem do Beto", json);
        Assert.Contains(ana.Email, json);
        Assert.DoesNotContain(beto.Email, json);
        Assert.DoesNotContain("SenhaHash", json);
        Assert.DoesNotContain("SenhaSalt", json);
        Assert.Contains("meus-dados-ringolingo.json", c.Response.Headers.ContentDisposition.ToString());
    }

    // ---------------------------------------------------------------- correção

    [Fact]
    public async Task Editar_nome_valida_tamanho_e_nome_repetido()
    {
        using var db = BancoDeTeste.Criar();
        var ana = BancoDeTeste.NovoUsuario(db);
        var beto = BancoDeTeste.NovoUsuario(db);
        beto.Nome = "Beto";
        db.SaveChanges();
        var c = Controller(db, ana.Id);

        Assert.IsType<BadRequestObjectResult>(await c.AtualizarNome(new AtualizarNomeDto { Nome = "A" }));
        Assert.IsType<BadRequestObjectResult>(await c.AtualizarNome(new AtualizarNomeDto { Nome = new string('N', 41) }));
        Assert.IsType<BadRequestObjectResult>(await c.AtualizarNome(new AtualizarNomeDto { Nome = "  beto " }));

        Assert.IsType<OkObjectResult>(await c.AtualizarNome(new AtualizarNomeDto { Nome = "  Ana Clara " }));
        Assert.Equal("Ana Clara", ana.Nome);
    }

    // ---------------------------------------------------------------- retenção

    [Fact]
    public async Task Denuncias_com_mais_de_180_dias_sao_apagadas()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        db.Denuncias.Add(new Denuncia { UsuarioId = usuario.Id, PersonaNome = "x", Conteudo = "antiga", Motivo = "outro", CriadaEm = Horario.Agora.AddDays(-181) });
        db.Denuncias.Add(new Denuncia { UsuarioId = usuario.Id, PersonaNome = "x", Conteudo = "recente", Motivo = "outro", CriadaEm = Horario.Agora.AddDays(-10) });
        db.SaveChanges();

        Assert.Equal(1, await Lgpd.ApagarDadosVencidos(db));
        Assert.Equal("recente", db.Denuncias.Single().Conteudo);
    }
}
