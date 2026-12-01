using Ringolingo.Models;
using Ringolingo.Service.IAService;
using Xunit;

namespace Ringolingo.Tests;

public class OpenAiCompativelTests
{
    [Fact]
    public void Raciocinio_do_modelo_e_removido_antes_do_json()
    {
        var saida = "<think>o usuário errou a idade...</think>\n{\"english\":\"Hi!\",\"portuguese\":\"Oi!\"}";

        Assert.Equal("English:\nHi!\n\nPortuguese:\nOi!", FormatoResposta.Formatar(saida));
    }

    [Fact]
    public void Turnos_alternam_entre_usuario_e_ringo()
    {
        var historico = new List<Mensagem>
        {
            new() { Conteudo = "oi", EhIa = false },
            new() { Conteudo = "olá!", EhIa = true },
        };

        var turnos = ApiService.MontarTurnos(historico, "tudo bem?");

        Assert.Equal(new[] { false, true, false }, turnos.Select(t => t.DoRingo));
        Assert.Equal("tudo bem?", turnos[^1].Texto);
    }

    [Theory]
    [InlineData("https://api.groq.com/openai/v1", "openai/gpt-oss-120b", "reasoning_effort")]
    [InlineData("https://api.groq.com/openai/v1", "qwen/qwen3.8-27b", "reasoning_format")]
    [InlineData("http://localhost:11434/v1", "qwen3:4b", null)]
    public void Ajusta_parametros_de_modelos_que_pensam(string baseUrl, string modelo, string? esperado)
    {
        var corpo = new Dictionary<string, object>();

        OpenAiCompativelService.AjustarParaModelo(corpo, baseUrl, modelo);

        if (esperado == null) Assert.Empty(corpo);
        else Assert.True(corpo.ContainsKey(esperado));
    }
}
