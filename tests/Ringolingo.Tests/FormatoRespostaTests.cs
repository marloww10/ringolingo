using Ringolingo.Models;
using Ringolingo.Service.IAService;
using Xunit;

namespace Ringolingo.Tests;

public class FormatoRespostaTests
{
    [Fact]
    public void Json_vira_texto_com_rotulos()
    {
        var json = """
            {"reply":"Hi! How are you?","translation":"Oi! Tudo bem?",
             "correction":"I am 20 years old.",
             "tip":"Use 'be' for age.","tipTranslation":"Use 'be' para idade."}
            """;

        var texto = FormatoResposta.Formatar(json);

        Assert.Equal(
            "English:\nHi! How are you?\n\nPortuguese:\nOi! Tudo bem?\n\nCorrection:\nI am 20 years old.\n\n" +
            "Teacher's Tip (English):\nUse 'be' for age.\n\nDica do Professor (Português):\nUse 'be' para idade.",
            texto);
    }

    [Fact]
    public void Correcao_vazia_nao_aparece()
    {
        var texto = FormatoResposta.Formatar(
            """{"english":"Hello","portuguese":"Olá","correction":"","tipEnglish":"Tip","tipPortuguese":"Dica"}""");

        Assert.DoesNotContain("Correction:", texto);
        Assert.StartsWith("English:\nHello", texto);
    }

    [Fact]
    public void Json_dentro_de_bloco_markdown_tambem_funciona()
    {
        var texto = FormatoResposta.Formatar("```json\n{\"english\":\"Yo\",\"portuguese\":\"E aí\"}\n```");

        Assert.Equal("English:\nYo\n\nPortuguese:\nE aí", texto);
    }

    [Fact]
    public void Texto_que_nao_e_json_volta_como_veio()
    {
        Assert.Equal("English:\nHi", FormatoResposta.Formatar("English:\r\nHi"));
    }

    [Fact]
    public void Conversa_junta_falas_seguidas_e_comeca_pelo_usuario()
    {
        var historico = new List<Mensagem>
        {
            new() { Conteudo = "fala antiga do ringo", EhIa = true },
            new() { Conteudo = "oi", EhIa = false },
            new() { Conteudo = "oi de novo (reenvio)", EhIa = false },
            new() { Conteudo = "resposta", EhIa = true },
        };

        var conversa = ApiService.MontarConversa(historico, "nova mensagem");

        // user(oi + oi de novo) -> model(resposta) -> user(nova mensagem)
        Assert.Equal(3, conversa.Count);
        Assert.Contains("\"role\":\"user\"", System.Text.Json.JsonSerializer.Serialize(conversa[0]));
        Assert.Contains("oi de novo", System.Text.Json.JsonSerializer.Serialize(conversa[0]));
        Assert.Contains("\"role\":\"model\"", System.Text.Json.JsonSerializer.Serialize(conversa[1]));
        Assert.Contains("nova mensagem", System.Text.Json.JsonSerializer.Serialize(conversa[2]));
    }
}

public class SecoesTests
{
    [Fact]
    public void Secoes_le_o_texto_gerado_pelo_proprio_formato()
    {
        var texto = Ringolingo.Service.IAService.FormatoResposta.ParaTexto(
            new Ringolingo.Service.IAService.RespostaRingo("Hi!", "Oi!", "I am 20 years old.", "Use be.", "Use be para idade."));

        var secoes = Ringolingo.Service.IAService.FormatoResposta.Secoes(texto);

        Assert.Equal("I am 20 years old.", secoes["correction"]);
        Assert.Equal("Use be para idade.", secoes["tipPortuguese"]);
        Assert.Equal("Hi!", secoes["english"]);
    }

    [Fact]
    public void Traducao_em_json_e_lida()
    {
        var t = Ringolingo.Service.IAService.FormatoResposta.LerTraducao("{\"traducao\":\"praia\",\"explicacao\":\"Lugar com areia.\"}");

        Assert.Equal("praia", t.Traducao);
        Assert.Equal("Lugar com areia.", t.Explicacao);
    }
}

public class HistoricoEnxutoTests
{
    [Fact]
    public void Resposta_antiga_do_ringo_vai_so_com_a_fala()
    {
        var antiga = Ringolingo.Service.IAService.FormatoResposta.ParaTexto(
            new Ringolingo.Service.IAService.RespostaRingo("Hi there!", "Oi!", "", "Tip", "Dica"));

        Assert.Equal("Hi there!", Ringolingo.Service.IAService.ApiService.SoAFala(antiga));
        Assert.Equal("texto sem rótulos", Ringolingo.Service.IAService.ApiService.SoAFala("texto sem rótulos"));
    }

    [Fact]
    public void Json_com_nomes_antigos_ainda_funciona()
    {
        var texto = Ringolingo.Service.IAService.FormatoResposta.Formatar("{\"english\":\"Yo\",\"portuguese\":\"E aí\"}");
        Assert.Equal("English:\nYo\n\nPortuguese:\nE aí", texto);
    }
}
