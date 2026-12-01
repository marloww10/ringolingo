using Microsoft.AspNetCore.HttpOverrides;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using Microsoft.OpenApi.Models;
using Ringolingo.Data;
using Ringolingo.Service;
using Ringolingo.Service.AuthService;
using Ringolingo.Service.IAService;
using Ringolingo.Service.SenhaService;
using Ringolingo.Service.XpService;
using Swashbuckle.AspNetCore.Filters;
using System.Text;
using System.Threading.RateLimiting;

namespace Ringolingo
{
    public class Program
    {
        public static void Main(string[] args)
        {
            var builder = WebApplication.CreateBuilder(args);

            // Nenhuma requisição do app passa de alguns KB: corpo gigante (antes até
            // 30 MB) só serviria para gastar memória do servidor.
            builder.WebHost.ConfigureKestrel(o => o.Limits.MaxRequestBodySize = 64 * 1024);

            // No Render o app fica atrás de um proxy: sem isto, todo mundo teria o IP
            // do proxy e o limite por IP (login) bloquearia todos ao mesmo tempo.
            builder.Services.Configure<ForwardedHeadersOptions>(o =>
            {
                o.ForwardedHeaders = ForwardedHeaders.XForwardedFor | ForwardedHeaders.XForwardedProto;
                o.ForwardLimit = 1; // só o IP que o proxy do Render acrescentou
                o.KnownNetworks.Clear();
                o.KnownProxies.Clear();
            });

            // Add services to the container.
            // O filtro devolve 401 quando o token aponta para um usuário que não
            // existe mais (ex.: banco recriado) — antes dava erro 500.
            builder.Services.AddControllers(options =>
                options.Filters.Add<Ringolingo.Filters.UsuarioAtivoFilter>());
            builder.Services.AddOpenApi();
            builder.Services.AddSwaggerGen();

            builder.Services.AddScoped<IAuthService, AuthService>();
            builder.Services.AddScoped<ISenhaService, SenhaService>();
            builder.Services.AddScoped<IXpService, XpService>();
            builder.Services.AddScoped<IMissaoService, MissaoService>();
            builder.Services.AddScoped<IConquistaService, ConquistaService>();
            // Qual IA usar: IA__Provedor=openai -> qualquer serviço no formato da
            // OpenAI (Groq, Ollama, OpenRouter...); vazio -> Gemini (padrão antigo).
            var timeoutIa = TimeSpan.FromSeconds(
                int.TryParse(builder.Configuration["IA:TimeoutSegundos"], out var segundos) ? segundos : 60);
            if (string.Equals(builder.Configuration["IA:Provedor"], "openai", StringComparison.OrdinalIgnoreCase))
                builder.Services.AddHttpClient<IApiService, OpenAiCompativelService>(c => c.Timeout = timeoutIa);
            else
                builder.Services.AddHttpClient<IApiService, ApiService>(c => c.Timeout = timeoutIa);

            // Limite de mensagens no chat por usuário: protege a cota/custo do
            // Gemini contra spam (ou um bug que reenvie em loop).
            builder.Services.AddRateLimiter(options =>
            {
                options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
                options.OnRejected = async (contexto, cancel) =>
                {
                    await contexto.HttpContext.Response.WriteAsJsonAsync(
                        new { mensagem = "Calma! Você mandou muitas mensagens seguidas. Espere um minutinho." },
                        cancel);
                };
                // Login e cadastro: por IP (não há usuário ainda). Barra força bruta.
                options.AddPolicy("auth", http =>
                    RateLimitPartition.GetFixedWindowLimiter(
                        http.Connection.RemoteIpAddress?.ToString() ?? "anonimo",
                        _ => new FixedWindowRateLimiterOptions
                        {
                            PermitLimit = 10,
                            Window = TimeSpan.FromMinutes(1),
                            QueueLimit = 0,
                        }));
                // Teto geral por usuário (ou IP) para qualquer rota.
                options.GlobalLimiter = PartitionedRateLimiter.Create<HttpContext, string>(http =>
                    RateLimitPartition.GetFixedWindowLimiter(
                        http.User.FindFirst("UserId")?.Value ?? http.Connection.RemoteIpAddress?.ToString() ?? "anonimo",
                        _ => new FixedWindowRateLimiterOptions
                        {
                            PermitLimit = 300,
                            Window = TimeSpan.FromMinutes(1),
                            QueueLimit = 0,
                        }));
                options.AddPolicy("chat", http =>
                    RateLimitPartition.GetFixedWindowLimiter(
                        http.User.FindFirst("UserId")?.Value
                            ?? http.Connection.RemoteIpAddress?.ToString()
                            ?? "anonimo",
                        _ => new FixedWindowRateLimiterOptions
                        {
                            PermitLimit = 15,
                            Window = TimeSpan.FromMinutes(1),
                            QueueLimit = 0,
                        }));
            });

            // --- CONFIGURAÇÃO DO BANCO DE DADOS (RAILWAY FRIENDLY) ---
            var rawUrl = Environment.GetEnvironmentVariable("DATABASE_URL");
            string connectionString;

            if (!string.IsNullOrEmpty(rawUrl))
            {
                // Converte postgres:// para o formato que o Npgsql entende
                connectionString = ConverterUrlParaConnectionString(rawUrl);
            }
            else
            {
                // Se não achar na nuvem, usa o local do appsettings.json
                connectionString = builder.Configuration.GetConnectionString("PostgresSql");
            }

            builder.Services.AddDbContext<AppDbContext>(options =>
                options.UseNpgsql(connectionString));
            // -------------------------------------------------------

            // Só em desenvolvimento: deixa o app rodando no navegador (flutter run
            // -d web-server, em localhost) chamar o backend local. O app de
            // celular não precisa de CORS.
            builder.Services.AddCors(options =>
                options.AddPolicy("dev", politica => politica
                    .SetIsOriginAllowed(origem => Uri.TryCreate(origem, UriKind.Absolute, out var uri) && uri.IsLoopback)
                    .AllowAnyHeader()
                    .AllowAnyMethod()));

            builder.Services.AddSwaggerGen(options =>
            {
                options.AddSecurityDefinition("oauth2", new OpenApiSecurityScheme
                {
                    Description = "Para a autorização coloque (bearer {token}).",
                    In = ParameterLocation.Header,
                    Name = "Authorization",
                    Type = SecuritySchemeType.ApiKey
                });
                options.OperationFilter<SecurityRequirementsOperationFilter>();
            });

            builder.Services.AddAuthentication(options =>
            {
                options.DefaultAuthenticateScheme = "Local";
                options.DefaultChallengeScheme = "Local";
            })
            .AddJwtBearer("Local", options =>
            {
                // Sem chave (ou com chave curta) o servidor nem sobe.
                options.TokenValidationParameters =
                    Seguranca.ParametrosDoToken(Seguranca.ChaveDoToken(builder.Configuration));
            })
                .AddJwtBearer("Supabase", options =>
                {
                    // ALTERE ESTA LINHA:
                    options.Authority = "https://bdzfsdduaqngcivxpplj.supabase.co/auth/v1"; 
                    options.TokenValidationParameters = new TokenValidationParameters
                    {
                        ValidateIssuer = true,
                        ValidIssuer = "https://bdzfsdduaqngcivxpplj.supabase.co/auth/v1", // Adicione isso por segurança
                        ValidateAudience = true,
                        ValidAudience = "authenticated", // tokens de usuários logados no Supabase
                        ValidateLifetime = true,
                        ValidateIssuerSigningKey = true
                    };
                });

            AppContext.SetSwitch("Npgsql.EnableLegacyTimestampBehavior", true);

            var app = builder.Build();

            // CRIAÇÃO AUTOMÁTICA DAS TABELAS NO RAILWAY
            using (var scope = app.Services.CreateScope())
            {
                var db = scope.ServiceProvider.GetRequiredService<AppDbContext>();
                // Como deletamos as migrations antigas, o EnsureCreated vai criar o banco do zero no Railway
                db.Database.EnsureCreated(); 

                // O EnsureCreated não mexe em tabelas que já existem, então
                // colunas novas precisam ser criadas aqui (de forma idempotente).
                db.Database.ExecuteSqlRaw(
                    @"ALTER TABLE ""Mensagens"" ADD COLUMN IF NOT EXISTS ""EhIa"" boolean NULL;");

                // Índices de segurança e dados que os impediriam (banco já existente).
                foreach (var sql in Seguranca.AjustesDoBanco)
                {
                    try
                    {
                        db.Database.ExecuteSqlRaw(sql);
                    }
                    catch (Exception ex)
                    {
                        Console.WriteLine($"[aviso] ajuste do banco não aplicado ({ex.Message.Split('\n')[0]}): {sql.Trim().Split('\n')[0]}");
                    }
                }

                // Classifica as mensagens antigas (de antes da coluna existir)
                // pelo formato do texto. Só afeta linhas com EhIa nulo, então
                // roda de verdade uma única vez.
                db.Database.ExecuteSqlRaw(
                    @"UPDATE ""Mensagens""
                      SET ""EhIa"" = (""Conteudo"" ILIKE '%English:%'
                                   OR ""Conteudo"" ILIKE '%Teacher%Tip%'
                                   OR ""Conteudo"" ILIKE 'Erro ao chamar IA%')
                      WHERE ""EhIa"" IS NULL;");
            }

            app.UseForwardedHeaders();

            // Documentação da API só no computador de quem desenvolve: em produção
            // ela entregava o mapa de todas as rotas.
            if (app.Environment.IsDevelopment())
            {
                app.UseSwagger();
                app.UseSwaggerUI();
            }
            else
            {
                app.UseHsts();
            }

            // Cabeçalhos básicos de segurança (valem para a página de privacidade).
            app.Use(async (contexto, proximo) =>
            {
                var cabecalhos = contexto.Response.Headers;
                cabecalhos["X-Content-Type-Options"] = "nosniff";
                cabecalhos["X-Frame-Options"] = "DENY";
                cabecalhos["Referrer-Policy"] = "no-referrer";
                await proximo();
            });

            if (app.Environment.IsDevelopment())
            {
                app.MapOpenApi();
            }

            if (app.Environment.IsDevelopment())
                app.UseCors("dev");

            app.UseHttpsRedirection();
            app.UseAuthentication();
            app.UseAuthorization();
            app.UseRateLimiter(); // depois da autenticação, para saber quem é o usuário
            app.UseStaticFiles();
            app.MapControllers();

            app.Run();
        }

        // FUNÇÃO PARA TRADUZIR A URL DO RAILWAY

        static string ConverterUrlParaConnectionString(string url)
        {
            var uri = new Uri(url);

            var port = uri.Port > 0 ? uri.Port : 5432;
            var database = Uri.UnescapeDataString(
                uri.AbsolutePath.Trim('/'));

            var credentials = uri.UserInfo.Split(':', 2);

            if (credentials.Length != 2)
            {
                throw new ArgumentException(
                    "A DATABASE_URL não contém credenciais válidas.");
            }

            var user = Uri.UnescapeDataString(credentials[0]);
            var password = Uri.UnescapeDataString(credentials[1]);

            var builder = new Npgsql.NpgsqlConnectionStringBuilder
            {
                Host = uri.Host,
                Port = port,
                Database = database,
                Username = user,
                Password = password,
                // Confere o certificado do servidor do banco (antes aceitava qualquer
                // um, o que permitiria interceptar a conexão). DB_SSL_MODE=Require
                // desliga a conferência, se algum provedor precisar.
                SslMode = Enum.TryParse<Npgsql.SslMode>(Environment.GetEnvironmentVariable("DB_SSL_MODE"), true, out var modo)
                    ? modo
                    : Npgsql.SslMode.VerifyFull,
            };

            return builder.ConnectionString;
        }

    }
}