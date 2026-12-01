using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;

namespace Ringolingo.Tests;

/// <summary>Banco em memória novo para cada teste.</summary>
internal static class BancoDeTeste
{
    public static AppDbContext Criar() =>
        new(new DbContextOptionsBuilder<AppDbContext>()
            .UseInMemoryDatabase(Guid.NewGuid().ToString())
            .Options);

    public static Usuario NovoUsuario(AppDbContext db, int nivel = 1, int xpDoNivel = 0, int xpTotal = 0)
    {
        var usuario = new Usuario
        {
            Nome = "Teste",
            Email = $"{Guid.NewGuid()}@teste.com",
            SupabaseId = "",
            SenhaHash = Array.Empty<byte>(),
            SenhaSalt = Array.Empty<byte>(),
            Nivel = nivel,
            XpDoNivel = xpDoNivel,
            XpTotal = xpTotal,
        };
        db.Usuarios.Add(usuario);
        db.SaveChanges();
        return usuario;
    }

    public static void AtividadeEm(AppDbContext db, int usuarioId, DateTime dia, string motivo = "Mensagem enviada")
    {
        db.HistoricoXps.Add(new HistoricoXp
        {
            UsuarioId = usuarioId,
            Quantidade = 10,
            Motivo = motivo,
            Data = dia.AddHours(12),
        });
        db.SaveChanges();
    }
}
