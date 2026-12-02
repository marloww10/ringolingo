using Ringolingo.Models;
using Ringolingo.Service;
using Ringolingo.Service.IAService;
using Xunit;

namespace Ringolingo.Tests;

public class IdiomasTests
{
    [Theory]
    [InlineData("en", "pt", true)]
    [InlineData("fr", "es", true)]
    [InlineData("fr", "fr", true)]  // app em francês aprendendo francês (imersão)
    [InlineData("pt", "es", false)] // português não está entre os idiomas para aprender
    [InlineData("de", "pt", false)]
    [InlineData(null, "pt", false)]
    public void Valida_combinacoes(string? aprendizado, string nativo, bool esperado)
    {
        Assert.Equal(esperado, Idiomas.CombinacaoValida(aprendizado, nativo));
    }

    [Fact]
    public void Prompt_usa_o_idioma_escolhido()
    {
        var persona = new Persona { Nome = "Garçom", Descricao = "You are Ringo, an English teacher." };

        var instrucoes = ApiService.MontarInstrucoes(persona, 1, "Ana", "fr", "es");

        Assert.Contains("LANGUAGE OF THIS CONVERSATION: French", instrucoes);
        Assert.Contains("native language is Spanish", instrucoes);
        Assert.Contains("reply: your reply, in French only", instrucoes);
        Assert.Contains("translated to Spanish", instrucoes);
    }

    [Fact]
    public void Mesmo_idioma_traduz_para_portugues()
    {
        Assert.Equal("pt", Idiomas.IdiomaDasTraducoes("fr", "fr"));
        Assert.Equal("es", Idiomas.IdiomaDasTraducoes("fr", "es"));

        var persona = new Persona { Nome = "Garçom", Descricao = "You are Ringo." };
        var instrucoes = ApiService.MontarInstrucoes(persona, 1, null, "fr", "fr");
        Assert.Contains("translated to Brazilian Portuguese", instrucoes);
    }

    [Fact]
    public void Traducao_vai_para_o_idioma_nativo()
    {
        var prompt = FormatoResposta.PromptTraducao("plage", "Je vais à la plage.", "fr", "pt");

        Assert.Contains("Translate the French word", prompt);
        Assert.Contains("Brazilian Portuguese translation", prompt);
    }
}
