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

/// <summary>Fluxo completo das cenas no ChatController, com uma IA falsa.</summary>
public class CenasTests
{
    /// <summary>Responde na ordem da fila e guarda o que recebeu.</summary>
    private sealed class IaFalsa : IApiService
    {
        public readonly Queue<string> Respostas = new();
        public readonly List<(string Mensagem, string? Cena)> Chamadas = new();

        public Task<ResultadoIa> GerarResposta(Persona persona, IReadOnlyList<Mensagem> historico, string mensagemUsuario,
            int nivelUsuario, string? nomeUsuario, string idiomaAprendizado, string idiomaNativo, string? objetivoCena = null)
        {
            Chamadas.Add((mensagemUsuario, objetivoCena));
            return Task.FromResult(FormatoResposta.Processar(Respostas.Dequeue()));
        }

        public Task<TraducaoPalavra> TraduzirPalavra(string palavra, string frase, string idiomaAprendizado, string idiomaNativo) =>
            throw new NotImplementedException();
    }

    private static string Json(string reply, string correction = "", params int[] passos) =>
        JsonSerializer.Serialize(new
        {
            reply,
            translation = "tradução",
            correction,
            tip = "",
            tipTranslation = "",
            mistakeType = correction == "" ? "none" : "other",
            stepsCompleted = passos,
        });

    private static readonly JsonSerializerOptions OpcoesJson = new() { ReferenceHandler = ReferenceHandler.IgnoreCycles };

    /// <summary>Corpo da resposta (objeto anônimo) como JSON, para ler os campos.</summary>
    private static JsonElement Corpo(IActionResult resultado)
    {
        var ok = Assert.IsAssignableFrom<ObjectResult>(resultado);
        return JsonSerializer.SerializeToElement(ok.Value, OpcoesJson);
    }

    private static (AppDbContext Db, ChatController Chat, IaFalsa Ia, Usuario Aluno) Montar(int nivelAluno = 1)
    {
        var db = BancoDeTeste.Criar();
        db.Personas.Add(new Persona { Nome = "Garçom", Descricao = "x", NivelNecessario = 1 });
        db.Personas.Add(new Persona { Nome = "Boyfriend", Descricao = "x", NivelNecessario = 3 });
        db.SaveChanges();
        var aluno = BancoDeTeste.NovoUsuario(db, nivel: nivelAluno);

        var ia = new IaFalsa();
        var xp = new XpService(db);
        var chat = new ChatController(db, ia, xp, new MissaoService(db, xp), new ConquistaService(db, xp))
        {
            ControllerContext = new ControllerContext
            {
                HttpContext = new DefaultHttpContext
                {
                    User = new ClaimsPrincipal(new ClaimsIdentity([new Claim("UserId", aluno.Id.ToString())], "teste")),
                },
            },
        };
        return (db, chat, ia, aluno);
    }

    private static Task<IActionResult> Iniciar(ChatController chat, bool recomecar = false) =>
        chat.IniciarCena(new IniciarCenaDto { NomePersona = "Garçom", CenaId = "pedir_cafe", Recomecar = recomecar });

    [Fact]
    public async Task Iniciar_cria_conversa_separada_com_a_fala_do_ringo()
    {
        var (db, chat, ia, _) = Montar();
        ia.Respostas.Enqueue(Json("Welcome to Café Ringo! What can I get you?"));

        var estado = Corpo(await Iniciar(chat));

        Assert.Equal(Cenas.SinalInicio, ia.Chamadas.Single().Mensagem);
        Assert.Contains("CURRENT SCENE", ia.Chamadas.Single().Cena);
        var mensagens = estado.GetProperty("mensagens");
        Assert.Equal(1, mensagens.GetArrayLength());
        Assert.Contains("Welcome to Café Ringo", mensagens[0].GetProperty("Conteudo").GetString());
        Assert.False(estado.GetProperty("concluida").GetBoolean());

        // O chat normal com o Garçom continua vazio.
        var historico = Assert.IsType<OkObjectResult>(await chat.GetHistorico("Garçom"));
        Assert.Empty(Assert.IsAssignableFrom<IEnumerable<Mensagem>>(historico.Value));
        Assert.Equal("pedir_cafe", db.Sessaos.Single().CenaId);
    }

    [Fact]
    public async Task Passos_acumulam_e_a_cena_termina_com_xp_e_resumo()
    {
        var (db, chat, ia, aluno) = Montar();
        ia.Respostas.Enqueue(Json("Welcome! What can I get you?"));
        var sessaoId = Corpo(await Iniciar(chat)).GetProperty("sessaoId").GetInt32();

        ia.Respostas.Enqueue(Json("Great, one coffee.", "", 1));
        var r1 = Corpo(await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = sessaoId, Conteudo = "A coffee, please." }));
        Assert.Equal(new[] { 1 }, r1.GetProperty("passosFeitos").EnumerateArray().Select(p => p.GetInt32()));
        Assert.False(r1.GetProperty("concluida").GetBoolean());

        // A IA "esquece" o passo 1: o servidor não desmarca.
        ia.Respostas.Enqueue(Json("It's three dollars.", "How much does it cost?", 2));
        var r2 = Corpo(await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = sessaoId, Conteudo = "How much cost?" }));
        Assert.Equal(new[] { 1, 2 }, r2.GetProperty("passosFeitos").EnumerateArray().Select(p => p.GetInt32()));
        Assert.Contains("Steps already done: 1.", ia.Chamadas[^1].Cena);
        Assert.Contains("Welcome!", ia.Chamadas[^1].Cena); // a abertura continua no contexto

        var xpAntes = aluno.XpTotal;
        ia.Respostas.Enqueue(Json("Here's your bill. Bye!", "", 1, 2, 3));
        var r3 = Corpo(await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = sessaoId, Conteudo = "The bill, please." }));

        Assert.True(r3.GetProperty("concluida").GetBoolean());
        Assert.Equal(50, r3.GetProperty("xpGanho").GetInt32());
        Assert.True(aluno.XpTotal >= xpAntes + 50);
        var resumo = r3.GetProperty("resumo");
        Assert.Equal(3, resumo.GetProperty("mensagens").GetInt32());
        var correcao = resumo.GetProperty("correcoes").EnumerateArray().Single();
        Assert.Equal("How much cost?", correcao.GetProperty("original").GetString());
        Assert.Equal("How much does it cost?", correcao.GetProperty("correcao").GetString());

        // Terminou: não aceita mais mensagens.
        Assert.IsType<ConflictObjectResult>(
            await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = sessaoId, Conteudo = "Thanks" }));

        // Repetir no mesmo dia: cena nova, sem XP de novo.
        ia.Respostas.Enqueue(Json("Welcome back!"));
        var nova = Corpo(await Iniciar(chat)).GetProperty("sessaoId").GetInt32();
        Assert.NotEqual(sessaoId, nova);
        ia.Respostas.Enqueue(Json("All done!", "", 1, 2, 3));
        var repetida = Corpo(await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = nova, Conteudo = "Coffee, how much, the bill." }));
        Assert.Equal(0, repetida.GetProperty("xpGanho").GetInt32());
        Assert.True(repetida.GetProperty("xpJaGanhoHoje").GetBoolean());
        // Concluir a cena bate a meta do dia (cena = 5 pontos): a chama acende.
        Assert.True(r3.GetProperty("recompensas").GetProperty("MetaConcluidaAgora").GetBoolean());

        // Trilha: duas conclusões; a melhor nota é a da tentativa sem correções.
        var cafe = Corpo(await chat.ListarCenas()).EnumerateArray()
            .Single(c => c.GetProperty("id").GetString() == "pedir_cafe");
        Assert.Equal(2, cafe.GetProperty("vezesConcluida").GetInt32());
        Assert.Equal(3, cafe.GetProperty("estrelas").GetInt32());
    }

    [Fact]
    public async Task Continuar_volta_para_a_mesma_tentativa_e_recomecar_descarta()
    {
        var (db, chat, ia, _) = Montar();
        ia.Respostas.Enqueue(Json("Welcome!"));
        var primeira = Corpo(await Iniciar(chat)).GetProperty("sessaoId").GetInt32();
        ia.Respostas.Enqueue(Json("One coffee.", "", 1));
        await chat.EnviarNaCena(new EnviarCenaDto { SessaoId = primeira, Conteudo = "A coffee." });

        var continuar = Corpo(await Iniciar(chat));
        Assert.Equal(primeira, continuar.GetProperty("sessaoId").GetInt32());
        Assert.Equal(3, continuar.GetProperty("mensagens").GetArrayLength());

        var lista = Corpo(await chat.ListarCenas()).EnumerateArray()
            .Single(c => c.GetProperty("id").GetString() == "pedir_cafe");
        Assert.True(lista.GetProperty("emAndamento").GetBoolean());

        ia.Respostas.Enqueue(Json("Welcome again!"));
        var recomecar = Corpo(await Iniciar(chat, recomecar: true));
        Assert.NotEqual(primeira, recomecar.GetProperty("sessaoId").GetInt32());
        Assert.Equal(1, recomecar.GetProperty("mensagens").GetArrayLength());
        Assert.Single(db.Sessaos);
    }

    [Fact]
    public async Task Ringo_bloqueado_nao_abre_cena_e_aparece_por_ultimo()
    {
        var (_, chat, ia, _) = Montar(nivelAluno: 1);

        var resposta = await chat.IniciarCena(new IniciarCenaDto { NomePersona = "Boyfriend", CenaId = "planejar_passeio" });
        Assert.Equal(403, Assert.IsAssignableFrom<ObjectResult>(resposta).StatusCode);
        Assert.Empty(ia.Chamadas);

        var cenas = Corpo(await chat.ListarCenas()).EnumerateArray().ToList();
        Assert.All(cenas.Where(c => c.GetProperty("nomePersona").GetString() == "Boyfriend"),
            c => Assert.True(c.GetProperty("bloqueada").GetBoolean()));
        Assert.False(cenas[0].GetProperty("bloqueada").GetBoolean());
        Assert.True(cenas[^1].GetProperty("bloqueada").GetBoolean());
    }

    [Fact]
    public async Task Mensagem_normal_nao_cai_na_sessao_da_cena()
    {
        var (db, chat, ia, _) = Montar();
        ia.Respostas.Enqueue(Json("Welcome!"));
        await Iniciar(chat);

        ia.Respostas.Enqueue(Json("Hi there!"));
        await chat.EnviarMensagem(new ChatDto { NomePersona = "Garçom", Conteudo = "Hello" });

        Assert.Equal(2, db.Sessaos.Count());
        Assert.Null(ia.Chamadas[^1].Cena); // conversa livre não recebe a cena
        var normal = db.Sessaos.Single(s => s.CenaId == null);
        Assert.Equal(2, db.Mensagens.Count(m => m.SessaoId == normal.Id));
    }
}
