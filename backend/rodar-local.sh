#!/usr/bin/env bash
# Sobe o backend na sua máquina em http://localhost:5269 usando o Postgres
# local (banco "ringolingo_local"). No emulador Android esse endereço é
# http://10.0.2.2:5269.
#
# Segredos ficam em backend/.env.local (fora do git). Exemplo:
#   AppSettings__Token=uma-chave-longa-e-aleatoria-de-pelo-menos-64-caracteres
#   IA__Provedor=openai
#   IA__BaseUrl=https://api.groq.com/openai/v1
#   IA__Modelo=openai/gpt-oss-120b
#   IA__ApiKey=sua-chave-do-groq
# (sem IA__Provedor, usa o Gemini com Gemini__ApiKey)
set -euo pipefail
cd "$(dirname "$0")"

# Já tem um backend rodando? (ex.: em outra aba do terminal)
if (exec 3<>/dev/tcp/127.0.0.1/5269) 2>/dev/null; then
  echo "❌ Já existe um backend rodando em http://localhost:5269."
  echo "   Vá até o terminal onde ele está, aperte Ctrl+C e rode este script de novo."
  exit 1
fi

if [ -f .env.local ]; then
  set -a; source .env.local; set +a
else
  echo "⚠️  Não achei $(pwd)/.env.local (é lá que ficam a chave do Gemini e o token)."
fi

# Nunca usa o banco da nuvem sem querer.
unset DATABASE_URL
export ConnectionStrings__PostgresSql="${ConnectionStrings__PostgresSql:-Host=/var/run/postgresql;Database=ringolingo_local;Username=$USER}"

# O projeto é net9.0; se só o runtime 10 estiver instalado, roda nele.
export DOTNET_ROLL_FORWARD=Major

if [ "${IA__Provedor:-}" = "openai" ]; then
  echo "🤖 IA: ${IA__Modelo:-?} em ${IA__BaseUrl:-?}"
elif [ -z "${Gemini__ApiKey:-}" ]; then
  echo "⚠️  Gemini__ApiKey vazia em backend/.env.local: o chat vai responder 503."
fi

exec dotnet run --launch-profile http
