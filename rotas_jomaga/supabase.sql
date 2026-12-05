-- Execute este arquivo no SQL Editor do Supabase.

alter table public.paradas_rotas
  add column if not exists motorista_id uuid;

alter table public.paradas_rotas
  add column if not exists dispositivo_id text;

create index if not exists paradas_rotas_horario_coleta_idx
  on public.paradas_rotas (horario_coleta);

create index if not exists paradas_rotas_motorista_id_idx
  on public.paradas_rotas (motorista_id);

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
create policy "motoristas podem ler suas paradas"
  on public.paradas_rotas
  for select
  to authenticated
  using (motorista_id = auth.uid());

drop policy if exists "motoristas podem inserir suas paradas" on public.paradas_rotas;
create policy "motoristas podem inserir suas paradas"
  on public.paradas_rotas
  for insert
  to authenticated
  with check (motorista_id = auth.uid());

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
