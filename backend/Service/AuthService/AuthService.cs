using Ringolingo.Service;
using Microsoft.EntityFrameworkCore;
using Ringolingo.Data;
using Ringolingo.Models;
using Ringolingo.Models.Dto;
using Ringolingo.Service.SenhaService;
using Ringolingo.Service.XpService;

namespace Ringolingo.Service.AuthService
{
    public class AuthService : IAuthService
    {
        private readonly AppDbContext _context;
        private readonly ISenhaService _senhaService;
        private readonly IXpService _xpService;

        public AuthService(AppDbContext dbContext, ISenhaService senhaService, IXpService xpService)
        {
            _context = dbContext; 
            _senhaService = senhaService; 
            _xpService = xpService;
        }

        public async Task<Response<UsuarioCadastrar>> CadastroUsuario (UsuarioCadastrar usuarioCadastrar)
        {
            Response<UsuarioCadastrar> resposta = new Response<UsuarioCadastrar> ();

            try
            {
                // Normaliza e valida (antes aceitava senha de 1 caractere, nome
                // de qualquer tamanho e o mesmo e-mail com maiúsculas como outra conta).
                usuarioCadastrar.Nome = Seguranca.NormalizarNome(usuarioCadastrar.Nome);
                usuarioCadastrar.Email = Seguranca.NormalizarEmail(usuarioCadastrar.Email);
                var erro = Seguranca.ValidarCadastro(usuarioCadastrar.Nome, usuarioCadastrar.Email,
                    usuarioCadastrar.Senha, usuarioCadastrar.ConfirmarSenha);
                if (erro != null)
                {
                    resposta.Dados = null;
                    resposta.Mensagem = erro;
                    resposta.status = false;
                    return resposta;
                }

                // LGPD: o app novo manda o aceite e a idade; recusar é recusar o cadastro.
                // (Sem os campos, um app antigo: a conta é criada com o aceite pendente.)
                if (usuarioCadastrar.AceitouTermos == false)
                {
                    resposta.Mensagem = "É preciso aceitar os Termos de Uso e a Política de Privacidade.";
                    resposta.status = false;
                    return resposta;
                }
                if (usuarioCadastrar.Tem13AnosOuMais == false)
                {
                    resposta.Mensagem = $"O RingoLingo é para quem tem {Lgpd.IdadeMinima} anos ou mais.";
                    resposta.status = false;
                    return resposta;
                }

                if (await VerificarUsuarioExistente(usuarioCadastrar) == true)
                {
                    resposta.Dados = null;
                    resposta.Mensagem = "Nome/email já existentes";
                    resposta.status = false;
                    return resposta;
                }

                _senhaService.CriarSenhaHash(usuarioCadastrar.Senha, out byte[] SenhaHash, out byte[] SenhaSalt);

                Usuario usuario = new Usuario()
                {
                    Nome = usuarioCadastrar.Nome,
                    Email = usuarioCadastrar.Email,
                    SenhaHash = SenhaHash,
                    SenhaSalt = SenhaSalt,
                    SupabaseId = ""
                };
                if (usuarioCadastrar.AceitouTermos == true && usuarioCadastrar.Tem13AnosOuMais == true)
                    Lgpd.RegistrarAceite(usuario);

                await _context.AddAsync(usuario);
                try
                {
                    await _context.SaveChangesAsync();
                }
                catch (DbUpdateException)
                {
                    // Dois cadastros com o mesmo e-mail ao mesmo tempo: o índice único barra o segundo.
                    resposta.Dados = null;
                    resposta.Mensagem = "Nome/email já existentes";
                    resposta.status = false;
                    return resposta;
                }

                // Não devolve o DTO: ele contém a senha e a confirmação em texto puro.
                resposta.Dados = null;
                resposta.Mensagem = "Usuario Cadastrado!";
                resposta.status = true; 
                return resposta;

            }
            catch (Exception ex)
            {
                // O detalhe vai para o log; o usuário recebe uma mensagem genérica
                // (antes ex.Message expunha detalhes internos do servidor/banco).
                Console.WriteLine("[erro] ERRO NO CADASTRO: " + ex);
                resposta.Dados = null;
                resposta.Mensagem = "Não foi possível concluir o cadastro. Tente novamente.";
                resposta.status = false;
                return resposta;
            }
        }

        public async Task<Response<RespostaLogin>> LoginUsuario(UsuarioLogin usuarioLogin)
        {
            Response<RespostaLogin> resposta = new Response<RespostaLogin>();

            try
            {
                var email = Seguranca.NormalizarEmail(usuarioLogin.Email);
                var senha = usuarioLogin.Senha ?? "";
                // Senha gigante não chega ao PBKDF2 (evita gastar CPU à toa).
                var usuario = senha.Length is 0 or > Seguranca.SenhaMaxima
                    ? null
                    : await _context.Usuarios.FirstOrDefaultAsync(x => x.Email.ToLower() == email && x.Ativo);

                if (usuario == null)
                {
                    resposta.Dados = null;
                    resposta.Mensagem = "Credencias inválidadas";
                    resposta.status = false;
                    return resposta;
                }

                if (!_senhaService.VerificarSenhaHash(senha, usuario.SenhaHash, usuario.SenhaSalt))
                {
                    resposta.Mensagem = "Credencias inválidadas";
                    resposta.status = false;
                    return resposta;
                }

                // Converte senhas antigas (HMAC) para o formato novo (PBKDF2).
                if (_senhaService.PrecisaAtualizarHash(usuario.SenhaHash))
                {
                    _senhaService.CriarSenhaHash(senha, out var novoHash, out var novoSalt);
                    usuario.SenhaHash = novoHash;
                    usuario.SenhaSalt = novoSalt;
                    await _context.SaveChangesAsync();
                }

                var token = _senhaService.CriarToken(usuario);

                var hoje = Horario.Hoje;
                var amanha = hoje.AddDays(1);

                var jaGanhouHoje = await _context.HistoricoXps
                    .AnyAsync(h => h.UsuarioId == usuario.Id
                                && h.Motivo == "Login diário"
                                && h.Data >= hoje
                                && h.Data < amanha);

                if (!jaGanhouHoje)
                    await _xpService.GanharXpPorLoginAsync(usuario.Id);

                await _xpService.VerificarSequenciaDiasAsync(usuario.Id);

                resposta.Dados = new RespostaLogin
                {
                    Id = usuario.Id,
                    Nome = usuario.Nome,
                    Nivel = usuario.Nivel,
                    XpDoNivel = usuario.XpDoNivel,
                    Token = token,
                    XPTotal = usuario.XpTotal,
                    FotoUrl = usuario.FotoUrl,
                    IdiomaAprendizado = usuario.IdiomaAprendizado,
                    IdiomaNativo = usuario.IdiomaNativo,
                    TermosPendentes = Lgpd.TermosPendentes(usuario)
                };
                resposta.Mensagem = "Usuario logado!";
                resposta.status = true;
                return resposta;
            }
            catch (Exception ex)
            {
                Console.WriteLine("[erro] ERRO NO LOGIN: " + ex);
                resposta.Mensagem = "Não foi possível entrar agora. Tente novamente.";
                resposta.status = false;
                return resposta;
            }
        }

        public async Task<bool> VerificarUsuarioExistente (UsuarioCadastrar usuarioCadastrar)
        {
            var email = Seguranca.NormalizarEmail(usuarioCadastrar.Email);
            var nome = usuarioCadastrar.Nome.ToLower();
            var usuario = await _context.Usuarios.FirstOrDefaultAsync(x => x.Nome.ToLower() == nome || x.Email.ToLower() == email);

            if (usuario == null)
            {
                return false;
            }
            else
            {
                return true;
            }
        }

        /// <summary>
        /// Entra com o token do Supabase (Google). A conta é achada pelo id do
        /// Supabase; pelo e-mail só quando o Supabase confirma que o e-mail foi
        /// verificado (senão alguém com uma conta no Supabase usando o e-mail de
        /// outra pessoa entraria na conta dela).
        /// </summary>
        public async Task<Response<RespostaLogin>> LoginSocial(string email, string supabaseId, string nome, bool emailVerificado)
        {
            Response<RespostaLogin> resposta = new Response<RespostaLogin>();

            try
            {
                email = Seguranca.NormalizarEmail(email);
                var usuario = await _context.Usuarios.FirstOrDefaultAsync(u => u.SupabaseId == supabaseId);

                if (usuario == null)
                {
                    var mesmoEmail = await _context.Usuarios.FirstOrDefaultAsync(u => u.Email.ToLower() == email);
                    if (mesmoEmail != null)
                    {
                        // E-mail já usado por outra conta: só vincula se o e-mail foi
                        // verificado e a conta ainda não está ligada a outro login social.
                        if (!emailVerificado || !string.IsNullOrEmpty(mesmoEmail.SupabaseId))
                        {
                            resposta.Mensagem = "Este e-mail já tem uma conta. Entre com e-mail e senha.";
                            resposta.status = false;
                            return resposta;
                        }
                        mesmoEmail.SupabaseId = supabaseId;
                        await _context.SaveChangesAsync();
                        usuario = mesmoEmail;
                    }
                }

                if (usuario == null)
                {
                    // Se não existe, cria o registro com os dados do Google
                    var nomeLimpo = Seguranca.NormalizarNome(nome);
                    if (nomeLimpo.Length > Seguranca.NomeMaximo) nomeLimpo = nomeLimpo[..Seguranca.NomeMaximo].Trim();
                    usuario = new Usuario
                    {
                        Email = email,
                        Nome = nomeLimpo.Length >= Seguranca.NomeMinimo ? nomeLimpo : email.Split('@')[0], // Prioriza o nome real
                        SupabaseId = supabaseId,
                        XpTotal = 0,
                        Nivel = 1,
                        XpDoNivel = 0,
                        // Inicializa campos de senha como vazios para o Postgres aceitar
                        SenhaHash = Array.Empty<byte>(),
                        SenhaSalt = Array.Empty<byte>()
                    };

                    _context.Usuarios.Add(usuario);
                    await _context.SaveChangesAsync();
                }
                var token = _senhaService.CriarToken(usuario);

                var hoje = Horario.Hoje;
                var amanha = hoje.AddDays(1);

                var jaGanhouHoje = await _context.HistoricoXps
                    .AnyAsync(h => h.UsuarioId == usuario.Id
                                && h.Motivo == "Login diário"
                                && h.Data >= hoje
                                && h.Data < amanha);

                if (!jaGanhouHoje)
                    await _xpService.GanharXpPorLoginAsync(usuario.Id);

                await _xpService.VerificarSequenciaDiasAsync(usuario.Id);

                resposta.Dados = new RespostaLogin
                {
                    Id = usuario.Id,
                    Nome = usuario.Nome,
                    Nivel = usuario.Nivel,
                    XpDoNivel = usuario.XpDoNivel,
                    Token = token,
                    XPTotal = usuario.XpTotal,
                    FotoUrl = usuario.FotoUrl,
                    IdiomaAprendizado = usuario.IdiomaAprendizado,
                    IdiomaNativo = usuario.IdiomaNativo,
                    TermosPendentes = Lgpd.TermosPendentes(usuario)
                };
                resposta.Mensagem = "Usuario logado!";
                resposta.status = true;
                return resposta;
            }
            catch (Exception ex)
            {
                Console.WriteLine("[erro] ERRO NO LOGIN: " + ex);
                resposta.Mensagem = "Não foi possível entrar agora. Tente novamente.";
                resposta.status = false;
                return resposta;
            }
        }
    }
}