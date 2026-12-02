using Ringolingo.Controllers;
using Ringolingo.Models;
using Ringolingo.Service;
using Ringolingo.Service.IAService;
using Xunit;

namespace Ringolingo.Tests;

public class NovidadesTests
{
    private static readonly Persona Garcom = new() { Nome = "Garçom", Descricao = "You are Ringo, an English teacher (texto antigo)." };

    [Fact]
    public void Persona_usa_prompt_neutro_no_idioma_da_conversa()
    {
        var instrucoes = ApiService.MontarInstrucoes(Garcom, 1, null, "fr", "pt");

        Assert.Contains("You are Ringo, a French teacher playing the role of a polite and attentive waiter", instrucoes);
        Assert.DoesNotContain("texto antigo", instrucoes);
    }

    [Fact]
    public void Regras_de_seguranca_valem_para_todas_as_personas()
    {
        foreach (var nome in new[] { "BestFriend", "Garçom", "Entrevistador", "Boyfriend", "Girlfriend", "Desconhecida" })
        {
            var instrucoes = ApiService.MontarInstrucoes(new Persona { Nome = nome, Descricao = "x" }, 1, null);
            Assert.Contains("SAFETY RULES", instrucoes);
            Assert.Contains("CVV at 188", instrucoes);
        }
    }

    [Fact]
    public void Cena_com_passos_vai_para_o_prompt()
    {
        var cena = Cenas.Buscar("pedir_cafe", "Garçom")!;
        var com = ApiService.MontarInstrucoes(Garcom, 1, null, objetivoCena: Cenas.Instrucao(cena, [1], "Welcome to Café Ringo!"));
        var sem = ApiService.MontarInstrucoes(Garcom, 1, null);

        Assert.Contains("CURRENT SCENE", com);
        Assert.Contains("3. Ask for the bill.", com);
        Assert.Contains("Steps already done: 1.", com);
        Assert.Contains("Welcome to Café Ringo!", com);
        Assert.Contains(Cenas.SinalInicio, com);
        Assert.Contains("stepsCompleted: always []", sem);
        Assert.DoesNotContain("CURRENT SCENE", sem);
        Assert.Null(Cenas.Buscar("pedir_cafe", "BestFriend")); // cena de outro Ringo
    }

    [Fact]
    public void Resposta_com_passos_da_cena_e_tipo_de_erro()
    {
        var r = FormatoResposta.Processar(
            """{"reply":"Here's your bill!","translation":"Aqui está a conta!","correction":"Can I have the bill?","tip":"t","tipTranslation":"d","mistakeType":"word_order","stepsCompleted":[1,"3",3]}""");

        Assert.Equal(new[] { 1, 3 }, r.PassosFeitos.Order());
        Assert.Equal("word_order", FormatoResposta.Secoes(r.Texto)["mistake"]);
        Assert.Equal("Can I have the bill?", FormatoResposta.Secoes(r.Texto)["correction"]);
    }

    [Fact]
    public void Sem_correcao_nao_grava_tipo_de_erro()
    {
        var r = FormatoResposta.Processar("""{"reply":"Hi","translation":"Oi","correction":"","mistakeType":"none","stepsCompleted":[]}""");
        Assert.Empty(r.PassosFeitos);
        Assert.DoesNotContain("Mistake:", r.Texto);
    }

    [Fact]
    public void Passos_gravados_ignoram_numeros_fora_da_cena()
    {
        var cena = Cenas.Buscar("pedir_cafe", "Garçom")!;
        Assert.Equal(new[] { 1, 3 }, Cenas.LerPassos("3,x,1,9,0", cena));
        Assert.Equal("1,3", Cenas.GravarPassos([3, 1]));
    }
}
