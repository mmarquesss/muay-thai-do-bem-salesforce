const MOEDA = new Intl.NumberFormat("pt-BR", {
  style: "currency",
  currency: "BRL",
  maximumFractionDigits: 0
});
const INTEIRO = new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 0 });
const PERCENTUAL = new Intl.NumberFormat("pt-BR", { maximumFractionDigits: 1 });

/** Formata um número do painel conforme o formato vindo do Apex. */
export function formatar(valor, formato) {
  if (valor === null || valor === undefined || Number.isNaN(Number(valor)))
    return "—";
  const n = Number(valor);
  if (formato === "moeda") return MOEDA.format(n);
  if (formato === "percentual") return `${PERCENTUAL.format(n)}%`;
  return INTEIRO.format(n);
}

/** URL de um relatório pelo Id, ou undefined quando o usuário não o enxerga. */
export function urlRelatorio(relatorios, nome) {
  const id = relatorios && nome ? relatorios[nome] : undefined;
  return id ? `/lightning/r/Report/${id}/view` : undefined;
}

/** Normaliza o pacote do Apex para o template (KPIs, gráficos e listas). */
export function prepararPainel(dados) {
  const rel = dados?.relatorios || {};
  return {
    kpis: (dados?.kpis || []).map((k) => ({
      ...k,
      valorTexto: formatar(k.valor, k.formato),
      classe: `kpi kpi--${k.tom || "neutro"}`,
      url: urlRelatorio(rel, k.relatorio)
    })),
    graficos: (dados?.graficos || []).map((g) => ({
      ...g,
      url: urlRelatorio(rel, g.relatorio)
    })),
    listas: (dados?.listas || []).map((l) => ({
      ...l,
      url: urlRelatorio(rel, l.relatorio),
      temLinhas: (l.linhas || []).length > 0,
      linhas: (l.linhas || []).map((x) => ({
        ...x,
        url: x.id ? `/${x.id}` : undefined,
        classe: `selo selo--${x.tom || "neutro"}`
      }))
    })),
    geradoEm: dados?.geradoEm
  };
}