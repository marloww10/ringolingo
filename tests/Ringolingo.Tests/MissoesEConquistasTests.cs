using Microsoft.EntityFrameworkCore;
using Ringolingo.Models;
using Ringolingo.Service;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

public class MissoesEConquistasTests
{
    [Fact]
    public void Missoes_do_dia_tem_4_sem_repetir_e_mudam_com_o_dia()
    {
        var combinacoes = new HashSet<string>();
        for (var d = 0; d < 6; d++)
        {
            var missoes = Catalogo.MissoesDoDia(new DateTime(2026, 11, 1).AddDays(d));
            Assert.Equal(4, missoes.Length);
            Assert.Equal(4, missoes.Select(m => m.Id).Distinct().Count());
            Assert.Contains(missoes, m => m.Nome == "Conversador");
            combinacoes.Add(string.Join(",", missoes.Select(m => m.Id)));
        }
        Assert.Equal(6, combinacoes.Count); // seis dias, seis conjuntos diferentes
    }

    [Fact]
    public void Catalogo_sem_nomes_repetidos_e_sem_emojis()
    {
        Assert.Equal(Catalogo.DefMissoes.Length, Catalogo.DefMissoes.Select(m => m.Nome).Distinct().Count());
        Assert.Equal(Catalogo.DefConquistas.Length, Catalogo.DefConquistas.Select(c => c.Titulo).Distinct().Count());
        Assert.All(Catalogo.Missoes(), m => Assert.Equal("", m.Emoji));
        Assert.True(Catalogo.DefConquistas.Length >= 14);
    }

    [Fact]
    public async Task Primeira_mensagem_libera_so_a_conquista_certa()
    {
        using var db = BancoDeTeste.Criar();
        db.Conquistas.AddRange(Catalogo.Conquistas());
        db.SaveChanges();
        var usuario = BancoDeTeste.NovoUsuario(db);
        BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje);

        var xp = new XpService(db);
        await new ConquistaService(db, xp).VerificarTodas(usuario.Id);
        await new ConquistaService(db, xp).VerificarTodas(usuario.Id); // não libera duas vezes

        var liberadas = await db.conquistaUsuarios
            .Where(c => c.UsuarioId == usuario.Id)
            .Join(db.Conquistas, cu => cu.ConquistaId, c => c.Id, (cu, c) => c.Titulo)
            .ToListAsync();
        Assert.Equal(["Primeiros passos"], liberadas);
        Assert.Equal(25, usuario.XpTotal);
    }

    [Fact]
    public async Task Palavras_consultadas_contam_para_a_missao_de_hoje()
    {
        using var db = BancoDeTeste.Criar();
        db.missaos.AddRange(Catalogo.Missoes());
        db.SaveChanges();
        var usuario = BancoDeTeste.NovoUsuario(db);
        for (var i = 0; i < 3; i++)
            BancoDeTeste.AtividadeEm(db, usuario.Id, Horario.Hoje, "Palavra consultada");

        var xp = new XpService(db);
        Assert.Equal(3, await Medidor.Medir(db, xp, usuario.Id, Medida.PalavrasConsultadas, soHoje: true));

        await new MissaoService(db, xp).ProcessarMissao(usuario.Id, "Investigador", "MissaoInvestigador", 3);
        Assert.True(db.missaoUsuarios.Single(m => m.UsuarioId == usuario.Id).Concluida);
        Assert.Equal(30, usuario.XpTotal);
    }
}
