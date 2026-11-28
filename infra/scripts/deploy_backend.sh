#!/usr/bin/env bash
# Atualiza o backend em producao (via SSM, sem SSH) e so termina com sucesso se
# o comando na EC2 der certo e a API responder.
#
# Usado pelo `make deploy` e pelo workflow de deploy (.github/workflows/deploy.yml).
#
# Variaveis: INSTANCE_ID (obrigatoria); BRANCH (padrao main), AWS_REGION (padrao
# us-east-1) e API_BASE_URL (padrao https://rumo-app.duckdns.org).

set -euo pipefail

: "${INSTANCE_ID:?defina INSTANCE_ID (ex.: i-0123...)}"
branch="${BRANCH:-main}"
region="${AWS_REGION:-us-east-1}"
api_base_url="${API_BASE_URL:-https://rumo-app.duckdns.org}"

# O nome vai dentro de um comando de shell executado como root na EC2.
[[ "$branch" =~ ^[A-Za-z0-9._/-]+$ ]] || { echo "ERRO: nome de branch invalido" >&2; exit 2; }

# Os containers de producao logam no CloudWatch (docker-compose.prod.yml): sem o
# grupo (criado pela stack infra/aws/backend-stack.yaml) eles nem sobem.
# shellcheck disable=SC2016  # as crases sao sintaxe do --query da AWS, nao do shell
aws logs describe-log-groups --region "$region" --log-group-name-prefix /rumo-app/backend \
  --query 'logGroups[?logGroupName==`/rumo-app/backend`].logGroupName' --output text | grep -q . \
  || { echo "Log group /rumo-app/backend nao existe: atualize a stack rumo-app-backend antes (ver README, Logs)." >&2; exit 1; }

command_id=$(aws ssm send-command --region "$region" \
  --instance-ids "$INSTANCE_ID" --document-name AWS-RunShellScript \
  --parameters "commands=[\"cd /opt/rumo-app && git fetch --depth 1 origin $branch && git checkout -B $branch FETCH_HEAD && docker compose -f docker-compose.backend.yml -f docker-compose.prod.yml --env-file infra/.env up -d --build\"]" \
  --query Command.CommandId --output text)
echo "Comando SSM $command_id enviado; aguardando a EC2..."

query() {
  aws ssm get-command-invocation --region "$region" \
    --command-id "$command_id" --instance-id "$INSTANCE_ID" \
    --query "$1" --output text
}

# Laco proprio: o `aws ssm wait` desiste em ~100 s, pouco pra um build na t3.micro.
status=Pending
for _ in $(seq 1 90); do
  sleep 10
  # logo apos o envio a invocacao pode ainda nao existir
  status=$(query Status 2>/dev/null) || status=Pending
  case "$status" in
    Pending | InProgress | Delayed) ;;
    *) break ;;
  esac
done

if [ "$status" != "Success" ]; then
  echo "ERRO: deploy terminou com status $status" >&2
  query StandardErrorContent >&2 || true
  exit 1
fi

for _ in $(seq 1 30); do
  if curl -fsS --max-time 10 "$api_base_url/backend/health" > /dev/null; then
    echo "Backend atualizado e respondendo em $api_base_url/backend/health"
    exit 0
  fi
  sleep 5
done
echo "ERRO: $api_base_url/backend/health nao respondeu depois do deploy" >&2
exit 1
