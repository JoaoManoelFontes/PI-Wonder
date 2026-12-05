import http from 'k6/http';
import { check, fail } from 'k6';
import { Counter, Rate, Trend } from 'k6/metrics';

const taxa = Number(__ENV.K6_TAXA || 1);
const duracao = __ENV.K6_DURACAO || '30s';
const vusIniciais = Number(__ENV.K6_VUS_INICIAIS || 2);
const vusMaximos = Number(__ENV.K6_VUS_MAXIMOS || 20);
const modo = __ENV.K6_MODO || 'carga';
const baseUrl = (__ENV.K6_BASE_URL || 'http://host.docker.internal:8080').replace(/\/$/, '');
const dataInicio = __ENV.K6_DATA_INICIO || '2026-01-01';
const dataFim = __ENV.K6_DATA_FIM || '2026-12-31';

const exportacoesAceitas = new Counter('exportacoes_aceitas');
const exportacoesFalhas = new Counter('exportacoes_falhas');
const exportacoesSucesso = new Rate('exportacoes_sucesso');
const exportacoesDuracao = new Trend('exportacoes_duracao', true);

const cenarioCarga = {
  exportacoes: {
    executor: 'constant-arrival-rate',
    rate: taxa,
    timeUnit: '1s',
    duration: duracao,
    preAllocatedVUs: vusIniciais,
    maxVUs: vusMaximos,
    gracefulStop: '10s',
  },
};

const cenarioSmoke = {
  smoke: {
    executor: 'shared-iterations',
    vus: 1,
    iterations: 1,
    maxDuration: '30s',
  },
};

export const options = {
  scenarios: modo === 'smoke' ? cenarioSmoke : cenarioCarga,
  thresholds: {
    checks: ['rate>0.99'],
    http_req_failed: ['rate<0.01'],
    exportacoes_sucesso: ['rate>0.99'],
  },
  tags: {
    fluxo: 'exportacao-agendamentos',
  },
};

export function setup() {
  if (!__ENV.K6_ACCESS_TOKEN) {
    fail('Informe K6_ACCESS_TOKEN com um token administrativo válido.');
  }
  if (!['carga', 'smoke'].includes(modo)) {
    fail('K6_MODO deve ser carga ou smoke.');
  }
  if (!Number.isFinite(taxa) || taxa <= 0) {
    fail('K6_TAXA deve ser um número maior que zero.');
  }
  if (!Number.isInteger(vusIniciais) || vusIniciais <= 0 ||
      !Number.isInteger(vusMaximos) || vusMaximos < vusIniciais) {
    fail('Os VUs devem ser inteiros positivos e K6_VUS_MAXIMOS não pode ser menor que K6_VUS_INICIAIS.');
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(dataInicio) || !/^\d{4}-\d{2}-\d{2}$/.test(dataFim) || dataInicio > dataFim) {
    fail('Informe K6_DATA_INICIO e K6_DATA_FIM no formato YYYY-MM-DD e em ordem válida.');
  }
}

export default function () {
  const url = `${baseUrl}/admin/dashboard/agendamentos/exportacoes` +
    `?data_inicio=${encodeURIComponent(dataInicio)}&data_fim=${encodeURIComponent(dataFim)}`;

  const resposta = http.post(url, null, {
    headers: {
      Accept: 'application/json',
      Authorization: `Bearer ${__ENV.K6_ACCESS_TOKEN}`,
    },
    tags: { endpoint: 'exportacao-agendamentos' },
    timeout: '30s',
  });

  let possuiIdentificador = false;
  if (resposta.status === 200) {
    try {
      possuiIdentificador = typeof resposta.json('exportacao_id') === 'string';
    } catch (_) {
      possuiIdentificador = false;
    }
  }

  const aceita = check(resposta, {
    'responde com HTTP 200': respostaAtual => respostaAtual.status === 200,
    'retorna identificador da exportação': () => possuiIdentificador,
  });

  if (!aceita) {
    const corpo = typeof resposta.body === 'string'
      ? resposta.body.replace(/\s+/g, ' ').slice(0, 240)
      : '';
    console.error(`Falha na exportação: HTTP ${resposta.status}${corpo ? ` - ${corpo}` : ''}`);
  }

  exportacoesAceitas.add(aceita ? 1 : 0);
  exportacoesFalhas.add(aceita ? 0 : 1);
  exportacoesSucesso.add(aceita);
  exportacoesDuracao.add(resposta.timings.duration);
}
