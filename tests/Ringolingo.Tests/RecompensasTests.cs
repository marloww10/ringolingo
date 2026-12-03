using System.Security.Claims;
using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Ringolingo.Controllers;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service;
using Ringolingo.Service.IAService;
using Ringolingo.Service.XpService;
using Xunit;

namespace Ringolingo.Tests;

/// <summary>
/// Cada mensagem devolve "recompensas": o que ela trouxe de novo (XP,
/// missões, conquistas, nível e sequência), para o app comemorar.
/// </summary>
public class RecompensasTests
{
    private sealed class IaSempreResponde : IApiService
    {
        public Task<ResultadoIa> GerarResposta(Persona persona, IReadOnlyList<Mensagem> historico, string mensagemUsuario,
            int nivelUsuario, string? nomeUsuario, string idiomaAprendizado, string idiomaNativo, string? objetivoCena = null) =>
            Task.FromResult(FormatoResposta.Processar(JsonSerializer.Serialize(new
            {
                reply = "Nice!",
                translation = "Legal!",
                correction = "",
                tip = "",
                tipTranslation = "",
                mistakeType = "none",
            })));

        public Task<TraducaoPalavra> TraduzirPalavra(string palavra, string frase, string idiomaAprendizado, string idiomaNativo) =>
            throw new NotImplementedException();
    }

    private static readonly JsonSerializerOptions OpcoesJson = new() { ReferenceHandler = ReferenceHandler.IgnoreCycles };

    private static (AppDbContext Db, ChatController Chat) Montar()
    {
        var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "BestFriend", Descricao = "x", NivelNecessario = 0 });
        db.missaos.AddRange(Catalogo.Missoes());
        db.Conquistas.AddRange(Catalogo.Conquistas());
        db.SaveChanges();
        var aluno = BancoDeTeste.NovoUsuario(db);
        var xp = new XpService(db);
        var chat = new ChatController(db, new IaSempreResponde(), xp, new MissaoService(db, xp), new ConquistaService(db, xp))
        {
            ControllerContext = new ControllerContext
            {
                HttpContext = new DefaultHttpContext
                {
                    User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("UserId", aluno.Id.ToString())], "teste")),
                },
            },
        };
        return (db, chat);
    }

    private static async Task<JsonElement> Enviar(ChatController chat)
    {
        var r = await chat.EnviarMensagem(new ChatDto { NomePersona = "BestFriend", Conteudo = "Hello!" });
        var ok = Assert.IsType<OkObjectResult>(r);
        return JsonSerializer.SerializeToElement(ok.Value, OpcoesJson).GetProperty("recompensas");
    }

    private static List<string> Nomes(JsonElement lista) =>
        lista.EnumerateArray().Select(i => i.GetProperty("Nome").GetString()!).ToList();

    [Fact]
    public async Task Primeira_mensagem_traz_xp_e_primeira_conquista()
    {
        var (_, chat) = Montar();

        var r = await Enviar(chat);

        Assert.True(r.GetProperty("PrimeiraDoDia").GetBoolean());
        Assert.True(r.GetProperty("XpGanho").GetInt32() > 0);
        Assert.Contains("Primeiros passos", Nomes(r.GetProperty("Conquistas")));
        Assert.True(r.GetProperty("XpNecessario").GetInt32() > 0);
        // Uma mensagem (1 ponto) ainda não bate a meta normal (5 pontos).
        Assert.Equal(0, r.GetProperty("Sequencia").GetInt32());
        Assert.False(r.GetProperty("MetaConcluidaAgora").GetBoolean());
        Assert.Equal(1, r.GetProperty("PontosHoje").GetInt32());
        Assert.Equal(5, r.GetProperty("Meta").GetInt32());
    }

    [Fact]
    public async Task A_quinta_mensagem_bate_a_meta_e_acende_a_chama_uma_vez()
    {
        var (_, chat) = Montar();
        var vezes = 0;
        JsonElement ultima = default;
        for (var i = 0; i < 7; i++)
        {
            ultima = await Enviar(chat);
            if (ultima.GetProperty("MetaConcluidaAgora").GetBoolean())
            {
                vezes++;
                Assert.Equal(5, ultima.GetProperty("PontosHoje").GetInt32());
            }
        }
        Assert.Equal(1, vezes);
        Assert.Equal(1, ultima.GetProperty("Sequencia").GetInt32());
    }

    [Fact]
    public async Task O_que_ja_foi_ganho_nao_volta_na_mensagem_seguinte()
    {
        var (_, chat) = Montar();
        await Enviar(chat);

        var r = await Enviar(chat);

        Assert.False(r.GetProperty("PrimeiraDoDia").GetBoolean());
        Assert.DoesNotContain("Primeiros passos", Nomes(r.GetProperty("Conquistas")));
    }

    [Fact]
    public async Task Missao_concluida_aparece_uma_vez_so()
    {
        var (db, chat) = Montar();
        var vezes = 0;
        for (var i = 0; i < 12; i++)
        {
            var r = await Enviar(chat);
            vezes += Nomes(r.GetProperty("Missoes")).Count(n => n == "Conversador" || n == "Tagarela");
        }

        // Conversador (5 msgs) e Tagarela (10 msgs) só contam se forem do dia.
        var doDia = Catalogo.MissoesDoDia(Horario.Hoje).Select(m => m.Nome).ToHashSet();
        var esperadas = new[] { "Conversador", "Tagarela" }.Count(doDia.Contains);
        Assert.Equal(esperadas, vezes);
        Assert.Equal(esperadas, db.missaoUsuarios.Count(m => m.Concluida && (m.MissaoId == 1 || m.MissaoId == 2)));
    }

    [Fact]
    public async Task Subir_de_nivel_aparece_com_o_nivel_anterior()
    {
        var (db, chat) = Montar();
        var aluno = db.Usuarios.Single();
        aluno.XpDoNivel = 199; // falta 1 XP para o nível 2
        aluno.XpTotal = 199;
        db.SaveChanges();

        var r = await Enviar(chat);

        Assert.Equal(1, r.GetProperty("NivelAnterior").GetInt32());
        Assert.True(r.GetProperty("Nivel").GetInt32() >= 2);
    }
}
