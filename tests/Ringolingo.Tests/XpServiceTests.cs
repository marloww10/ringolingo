using Microsoft.EntityFrameworkCore;
using Ringolingo.Service;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

public class XpServiceTests
{
    [Fact]
    public async Task GanharXp_sobe_varios_niveis_de_uma_vez()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        var xp = new XpService(db);

        // Nível 1 precisa de 200 e nível 2 de 300: 600 XP => nível 3 com 100 sobrando.
        await xp.GanharXpAsync(usuario.Id, 600, "teste");

        Assert.Equal(3, usuario.Nivel);
        Assert.Equal(100, usuario.XpDoNivel);
        Assert.Equal(600, usuario.XpTotal);
    }

    [Fact]
    public async Task Streak_conta_dias_seguidos_ate_hoje()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        var hoje = Horario.Hoje;
        BancoDeTeste.AtividadeEm(db, usuario.Id, hoje);
        BancoDeTeste.AtividadeEm(db, usuario.Id, hoje.AddDays(-1));
        BancoDeTeste.AtividadeEm(db, usuario.Id, hoje.AddDays(-2));
        BancoDeTeste.AtividadeEm(db, usuario.Id, hoje.AddDays(-4)); // buraco: não conta

        Assert.Equal(3, await new XpService(db).CalcularStreakAsync(usuario.Id));
    }

    [Fact]
    public async Task Streak_continua_valendo_se_a_ultima_atividade_foi_ontem()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje.AddDays(-1));
        BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje.AddDays(-2));

        Assert.Equal(2, await new XpService(db).CalcularStreakAsync(usuario.Id));
    }

    [Fact]
    public async Task Streak_zera_se_parou_ha_mais_de_um_dia()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        for (var i = 3; i < 10; i++)
            BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje.AddDays(-i));

        Assert.Equal(0, await new XpService(db).CalcularStreakAsync(usuario.Id));
    }

    [Fact]
    public async Task Bonus_de_sequencia_e_dado_so_uma_vez_por_dia()
    {
        using var db = BancoDeTeste.Criar();
        var usuario = BancoDeTeste.NovoUsuario(db);
        for (var i = 0; i < 5; i++)
            BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje.AddDays(-i));
        var xp = new XpService(db);

        // Simula vários logins no mesmo dia (antes cada um dava +200 XP).
        await xp.VerificarSequenciaDiasAsync(usuario.Id);
        await xp.VerificarSequenciaDiasAsync(usuario.Id);
        await xp.VerificarSequenciaDiasAsync(usuario.Id);

        var bonus = await db.HistoricoXps.CountAsync(h => h.Motivo == "Sequência de dias ativos");
        Assert.Equal(1, bonus);
    }
}
