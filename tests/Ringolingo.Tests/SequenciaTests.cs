using System.Security.Claims;
using System.Text.Json;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Controllers;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

/// <summary>
/// A chama (sequência de dias): só conta o dia em que a meta diária é batida
/// (mensagem = 1 ponto, cena concluída = 5 pontos).
/// </summary>
public class SequenciaTests
{
    private static void Mensagens(AppDbContext db, int usuarioId, int quantas, DateTime? quando = null)
    {
        for (var i = 0; i < quantas; i++)
            db.Mensagens.Add(new Mensagem
            {
                UsuarioId = usuarioId, SessaoId = 1, PersonaId = 1, Conteudo = "Hi",
                EnviadaEm = quando ?? Horario.Agora, EhIa = false,
            });
        db.SaveChanges();
    }

    [Fact]
    public async Task Abaixo_da_meta_o_dia_nao_conta()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        Mensagens(db, u.Id, 4);

        Assert.False(await Sequencia.RegistrarPratica(db, new XpService(db), u.Id));
        Assert.Equal(0, await Sequencia.Calcular(db, u.Id));
    }

    [Fact]
    public async Task Bater_a_meta_marca_o_dia_uma_vez_e_guarda_o_recorde()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        BancoDeTeste.MetaBatidaEm(db, u.Id, Horario.Hoje.AddDays(-1));
        Mensagens(db, u.Id, 5);
        var xp = new XpService(db);

        Assert.True(await Sequencia.RegistrarPratica(db, xp, u.Id));
        Assert.False(await Sequencia.RegistrarPratica(db, xp, u.Id)); // já contou hoje
        Assert.Equal(2, await Sequencia.Calcular(db, u.Id));
        Assert.Equal(2, db.Usuarios.Single().RecordeSequencia);
        Assert.Equal(1, db.DiasPraticados.Count(d => d.Data == Horario.Hoje));
    }

    [Fact]
    public async Task Uma_cena_concluida_vale_a_meta_normal()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        BancoDeTeste.AtividadeEm(db, u.Id, Horario.Hoje, "Cena:Garçom:pedir_cafe");

        Assert.Equal(5, await Sequencia.PontosDoDia(db, u.Id, Horario.Hoje));
        Assert.True(await Sequencia.RegistrarPratica(db, new XpService(db), u.Id));
    }

    [Fact]
    public async Task Meta_puxada_pede_mais_pratica()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        u.MetaDiaria = Sequencia.MetaPuxada;
        db.SaveChanges();
        Mensagens(db, u.Id, 9);
        var xp = new XpService(db);

        Assert.False(await Sequencia.RegistrarPratica(db, xp, u.Id));
        Mensagens(db, u.Id, 1);
        Assert.True(await Sequencia.RegistrarPratica(db, xp, u.Id));
    }

    [Fact]
    public async Task Mensagens_do_Ringo_e_de_ontem_nao_contam_para_hoje()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        Mensagens(db, u.Id, 5, Horario.Hoje.AddHours(-3)); // ontem à noite
        db.Mensagens.Add(new Mensagem { UsuarioId = u.Id, SessaoId = 1, PersonaId = 1, Conteudo = "x", EnviadaEm = Horario.Agora, EhIa = true });
        db.SaveChanges();

        Assert.Equal(0, await Sequencia.PontosDoDia(db, u.Id, Horario.Hoje));
    }

    private static UsuarioController Usuario(AppDbContext db, int usuarioId)
    {
        var xp = new XpService(db);
        return new UsuarioController(xp, db)
        {
            ControllerContext = new ControllerContext
            {
                HttpContext = new DefaultHttpContext
                {
                    User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("UserId", usuarioId.ToString())], "teste")),
                },
            },
        };
    }

    [Fact]
    public async Task Resumo_traz_a_semana_o_recorde_e_o_risco()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        BancoDeTeste.MetaBatidaEm(db, u.Id, Horario.Hoje.AddDays(-1));
        BancoDeTeste.MetaBatidaEm(db, u.Id, Horario.Hoje.AddDays(-2));

        var ok = Assert.IsType<OkObjectResult>(await Usuario(db, u.Id).GetSequencia());
        var r = JsonSerializer.SerializeToElement(ok.Value);

        Assert.Equal(2, r.GetProperty("atual").GetInt32());
        Assert.Equal(2, r.GetProperty("recorde").GetInt32());
        Assert.False(r.GetProperty("feitaHoje").GetBoolean());
        Assert.True(r.GetProperty("emRisco").GetBoolean());
        var semana = r.GetProperty("semana").EnumerateArray().ToList();
        Assert.Equal(7, semana.Count);
        Assert.True(semana[6].GetProperty("hoje").GetBoolean());
        Assert.True(semana[5].GetProperty("feito").GetBoolean());
        Assert.False(semana[6].GetProperty("feito").GetBoolean());
        Assert.InRange(r.GetProperty("segundosAteMeiaNoite").GetInt32(), 0, 86400);
    }

    [Fact]
    public async Task Meta_diaria_so_aceita_3_5_ou_10_e_conta_na_hora_se_ja_bateu()
    {
        using var db = BancoDeTeste.Criar();
        var u = BancoDeTeste.NovoUsuario(db);
        Mensagens(db, u.Id, 3);
        var controller = Usuario(db, u.Id);

        Assert.IsType<BadRequestObjectResult>(await controller.DefinirMetaDiaria(new MetaDiariaDto { Meta = 7 }));
        var ok = Assert.IsType<OkObjectResult>(await controller.DefinirMetaDiaria(new MetaDiariaDto { Meta = 3 }));

        Assert.Equal(3, db.Usuarios.Single().MetaDiaria);
        var r = JsonSerializer.SerializeToElement(ok.Value);
        Assert.True(r.GetProperty("feitaHoje").GetBoolean());
        Assert.Equal(1, r.GetProperty("atual").GetInt32());
    }
}
