-- Execute no SQL Editor do projeto Supabase antes de publicar os arquivos atualizados.

alter table public.paradas_rotas
  add column if not exists conta_id uuid;

alter table public.paradas_rotas
  add column if not exists id_local uuid;

alter table public.paradas_rotas
  add column if not exists quantidade_embarcada integer
  check (quantidade_embarcada is null or quantidade_embarcada >= 0);

create index if not exists paradas_rotas_horario_coleta_idx
  on public.paradas_rotas (horario_coleta);

create index if not exists paradas_rotas_rota_horario_idx
  on public.paradas_rotas (rota, horario_coleta);

create index if not exists paradas_rotas_conta_id_idx
  on public.paradas_rotas (conta_id);

create unique index if not exists paradas_rotas_conta_id_local_idx
  on public.paradas_rotas (conta_id, id_local);

create table if not exists public.contas_rotas (
  user_id uuid primary key references auth.users(id) on delete cascade,
  rota text not null unique
    check (rota ~ '^Rota (0[1-9]|1[0-9]|2[0-5])$')
);

alter table public.contas_rotas enable row level security;

revoke all on public.contas_rotas from anon, authenticated;
grant select on public.contas_rotas to authenticated;
grant all on public.contas_rotas to service_role;

drop policy if exists "conta pode consultar sua rota" on public.contas_rotas;
create policy "conta pode consultar sua rota"
  on public.contas_rotas
  for select
  to authenticated
  using (user_id = auth.uid());

drop policy if exists "gestores podem consultar todas as rotas" on public.contas_rotas;
create policy "gestores podem consultar todas as rotas"
  on public.contas_rotas
  for select
  to authenticated
  using (
    lower(coalesce(auth.jwt()->>'email', '')) like '%@gestor.local'
  );

create or replace function public.rota_conta_autenticada()
returns text
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select rota
  from public.contas_rotas
  where user_id = auth.uid()
$$;

revoke all on function public.rota_conta_autenticada() from public;
grant execute on function public.rota_conta_autenticada() to authenticated;

update public.paradas_rotas
set tipo_operacao = 'embarques'
where tipo_operacao = 'subida';

update public.paradas_rotas
set tipo_operacao = 'desembarques'
where tipo_operacao = 'descida';

alter table public.paradas_rotas enable row level security;

drop policy if exists "gestores podem ler todas as paradas" on public.paradas_rotas;
create policy "gestores podem ler todas as paradas"
  on public.paradas_rotas
  for select
  to authenticated
  using (
    lower(coalesce(auth.jwt()->>'email', '')) like '%@gestor.local'
  );

drop policy if exists "motoristas podem ler suas paradas" on public.paradas_rotas;
drop policy if exists "contas de rota podem ler seus pontos" on public.paradas_rotas;
create policy "contas de rota podem ler seus pontos"
  on public.paradas_rotas
  for select
  to authenticated
  using (conta_id = auth.uid());

drop policy if exists "motoristas podem inserir suas paradas" on public.paradas_rotas;
drop policy if exists "contas de rota podem inserir seus pontos" on public.paradas_rotas;
create policy "contas de rota podem inserir seus pontos"
  on public.paradas_rotas
  for insert
  to authenticated
  with check (
    conta_id = auth.uid()
    and rota = public.rota_conta_autenticada()
  );

drop policy if exists "gestores podem atualizar paradas" on public.paradas_rotas;
create policy "gestores podem atualizar paradas"
  on public.paradas_rotas
  for update
  to authenticated
  using (
    lower(coalesce(auth.jwt()->>'email', '')) like '%@gestor.local'
  )
  with check (
    lower(coalesce(auth.jwt()->>'email', '')) like '%@gestor.local'
  );

drop policy if exists "gestores podem excluir paradas" on public.paradas_rotas;
create policy "gestores podem excluir paradas"
  on public.paradas_rotas
  for delete
  to authenticated
  using (
    lower(coalesce(auth.jwt()->>'email', '')) like '%@gestor.local'
  );
