-- Migração: login por usuário + PIN, dados individuais por usuário.
-- Rodar no SQL Editor do painel do Supabase, na ordem abaixo.
-- Antes: Authentication > Providers > Email: desligar "Confirm email"
--        e reduzir o tamanho mínimo da senha para 4 (Authentication > Sign In / Providers).

-- ===== PARTE A: rodar ANTES de publicar o index.html novo =====

-- 1. Coluna de dono (aceita nulo para as linhas antigas)
alter table comissoes_state add column if not exists user_id uuid references auth.users(id) default auth.uid();

-- 2. Remove a chave primária antiga (id) e cria (user_id, id)
do $$
declare c text;
begin
  select conname into c from pg_constraint where conrelid = 'comissoes_state'::regclass and contype = 'p';
  if c is not null then
    execute format('alter table comissoes_state drop constraint %I', c);
  end if;
end $$;

create unique index if not exists comissoes_state_user_id_id on comissoes_state (user_id, id);

-- ===== Publicar o index.html novo e entrar uma vez com o usuário victor (isso cria a conta) =====

-- ===== PARTE B: rodar DEPOIS do primeiro login do victor =====

-- 3. Atribui os dados atuais à conta victor
update comissoes_state
set user_id = (select id from auth.users where email = 'victor@comissoes.local')
where user_id is null;

-- 4. Ativa RLS: cada usuário só vê e altera as próprias linhas
alter table comissoes_state enable row level security;

drop policy if exists "dono acessa suas linhas" on comissoes_state;
create policy "dono acessa suas linhas" on comissoes_state
  for all to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Observação: com o RLS ativo, o acesso anônimo (chave pública sem login) é bloqueado.
-- O job .github/workflows/keepalive.yml usa esse acesso anônimo e vai falhar até ser ajustado.
