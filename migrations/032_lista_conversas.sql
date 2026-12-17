-- 032: lista de Conversas lida do banco (chat_messages), não mais da Evolution.
-- Antes o Painel pedia todas as conversas à Evolution (findChats, ~2.400 conversas,
-- 4 MB) a cada carregamento e refresh. O histórico já está todo em chat_messages
-- (gravado pelo n8n + rotina de recuperação a cada 5 min), então a lista sai daqui:
-- uma linha por telefone com a última mensagem, os remote_jids e as não lidas.
-- Só cria índice e função: não altera nenhum dado.

create index if not exists chat_messages_phone_created_idx
  on public.chat_messages (phone, created_at desc)
  where message_id is not null;

create or replace function public.lista_conversas(p_limite int default 1000)
returns table (
  phone text,
  remote_jids text[],
  ultima_texto text,
  ultima_media_type text,
  ultima_from_me boolean,
  ultima_em timestamptz,
  nao_lidas int
)
language sql
stable
as $$
  with ultima as (
    -- última mensagem de cada telefone (telefone real: grupos e LIDs têm mais de 13 dígitos)
    select distinct on (m.phone)
      m.phone,
      coalesce(m.user_message, m.bot_message) as texto,
      m.media_type,
      m.from_me,
      m.created_at
    from public.chat_messages m
    where m.message_id is not null
      and m.phone is not null
      and length(m.phone) <= 13
    order by m.phone, m.created_at desc
  ),
  topo as (
    select * from ultima order by created_at desc limit p_limite
  )
  select
    t.phone,
    coalesce(
      (select array_agg(distinct c.remote_jid) from public.chat_messages c
        where c.phone = t.phone and c.remote_jid is not null and c.message_id is not null),
      array[]::text[]
    ) as remote_jids,
    t.texto,
    t.media_type,
    t.from_me,
    t.created_at,
    -- mensagens do cliente depois da última leitura no Painel (nunca antes de 16/09/2026,
    -- data em que a marcação de lida passou a existir: ver src/lib/data/leitura.ts)
    (select count(*)::int from public.chat_messages c
      where c.phone = t.phone
        and c.message_id is not null
        and c.from_me = false
        and c.created_at > greatest(coalesce(l.lida_em, '2026-09-16T00:00:00Z'::timestamptz), '2026-09-16T00:00:00Z'::timestamptz)
    ) as nao_lidas
  from topo t
  left join public.conversas_leitura l on l.telefone = t.phone
  order by t.created_at desc;
$$;

grant execute on function public.lista_conversas(int) to service_role;
