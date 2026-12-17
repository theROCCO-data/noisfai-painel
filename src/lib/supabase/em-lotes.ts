import "server-only";

/**
 * `.in("telefone", lista)` vai na URL do PostgREST: com ~1600 telefones a URL
 * passa do limite e a consulta volta com erro — e quem só lê `data` recebe
 * vazio, sem aviso (achado 17/12/2026: faixas de pendências e marcação de
 * lida zeradas na lista de Conversas). Divide a lista em lotes e junta as linhas.
 */
const TAMANHO_LOTE = 150;

export async function emLotes<T>(
  valores: string[],
  consulta: (lote: string[]) => PromiseLike<{ data: T[] | null; error: { message: string } | null }>
): Promise<T[]> {
  const lotes: string[][] = [];
  for (let i = 0; i < valores.length; i += TAMANHO_LOTE) lotes.push(valores.slice(i, i + TAMANHO_LOTE));
  const resultados = await Promise.all(lotes.map((lote) => consulta(lote)));
  const linhas: T[] = [];
  for (const { data, error } of resultados) {
    if (error) throw new Error(error.message);
    linhas.push(...(data ?? []));
  }
  return linhas;
}
