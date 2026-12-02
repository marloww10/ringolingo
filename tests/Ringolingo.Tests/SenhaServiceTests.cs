using System.Security.Cryptography;
using System.Text;
using Microsoft.Extensions.Configuration;
using Ringolingo.Service.SenhaService;
using Xunit;

namespace Ringolingo.Tests;

public class SenhaServiceTests
{
    private readonly SenhaService _senhas = new(new ConfigurationBuilder().Build());

    [Fact]
    public void Senha_nova_confere_e_senha_errada_nao()
    {
        _senhas.CriarSenhaHash("minha-senha", out var hash, out var salt);

        Assert.True(_senhas.VerificarSenhaHash("minha-senha", hash, salt));
        Assert.False(_senhas.VerificarSenhaHash("outra-senha", hash, salt));
        Assert.False(_senhas.PrecisaAtualizarHash(hash));
    }

    [Fact]
    public void Senha_no_formato_antigo_ainda_funciona_e_pede_atualizacao()
    {
        // Exatamente como o código antigo gerava.
        using var hmac = new HMACSHA512();
        var saltAntigo = hmac.Key;
        var hashAntigo = hmac.ComputeHash(Encoding.UTF8.GetBytes("senha-antiga"));

        Assert.True(_senhas.VerificarSenhaHash("senha-antiga", hashAntigo, saltAntigo));
        Assert.False(_senhas.VerificarSenhaHash("errada", hashAntigo, saltAntigo));
        Assert.True(_senhas.PrecisaAtualizarHash(hashAntigo));
    }

    [Fact]
    public void Usuario_do_google_sem_senha_nunca_entra_com_senha()
    {
        Assert.False(_senhas.VerificarSenhaHash("", Array.Empty<byte>(), Array.Empty<byte>()));
        Assert.False(_senhas.PrecisaAtualizarHash(Array.Empty<byte>()));
    }
}
