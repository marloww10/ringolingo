namespace Ringolingo.Service
{
    /// <summary>
    /// O servidor (Render) roda em UTC, então DateTime.Now/Today faziam o "dia"
    /// virar às 21h no horário de Brasília — missões diárias, XP de login e a
    /// sequência de dias resetavam no meio da noite. Use sempre esta classe.
    /// </summary>
    public static class Horario
    {
        private static readonly TimeZoneInfo Fuso = CarregarFuso();

        private static TimeZoneInfo CarregarFuso()
        {
            // IANA (Linux/Docker) e Windows
            foreach (var id in new[] { "America/Sao_Paulo", "E. South America Standard Time" })
            {
                try { return TimeZoneInfo.FindSystemTimeZoneById(id); }
                catch (TimeZoneNotFoundException) { }
                catch (InvalidTimeZoneException) { }
            }
            // O Brasil não tem horário de verão desde 2019.
            return TimeZoneInfo.CreateCustomTimeZone("BRT", TimeSpan.FromHours(-3), "Brasília", "Brasília");
        }

        /// <summary>Data e hora atuais em Brasília.</summary>
        public static DateTime Agora => DateTime.SpecifyKind(
            TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow, Fuso),
            DateTimeKind.Unspecified);

        /// <summary>Data de hoje (00:00) em Brasília.</summary>
        public static DateTime Hoje => Agora.Date;
    }
}
