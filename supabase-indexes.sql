-- =============================================
-- Performance indexes. Run once in Supabase SQL Editor.
-- Safe to re-run (IF NOT EXISTS) and does NOT drop anything.
-- (Do not put these in supabase-schema.sql: that file drops tables first.)
--
-- Already covered by existing constraints, so not repeated here:
--   room_members(room_id, user_id)          <- unique(room_id, user_id)
--   transaction_splits(transaction_id, ...)  <- unique(transaction_id, user_id)
-- =============================================

-- Room page: pending transactions of a room, newest first
-- (.eq('room_id').is('settlement_id', null).order('date'))
create index if not exists idx_transactions_room_pending
  on transactions (room_id, date desc)
  where settlement_id is null;

-- Settlement report: transactions of one settlement (.eq('settlement_id'))
create index if not exists idx_transactions_settlement
  on transactions (settlement_id);

-- Settlement list of a room, newest first
create index if not exists idx_settlements_room_created
  on settlements (room_id, created_at desc);

-- Rooms list: rooms a user belongs to (.eq('user_id'))
create index if not exists idx_room_members_user
  on room_members (user_id);

-- Personal tables are not in supabase-schema.sql: create only if they exist.
do $$
begin
  if to_regclass('public.personal_expenses') is not null then
    -- .eq/RLS on user_id, .gte/.lte/.order on date
    create index if not exists idx_personal_expenses_user_date
      on public.personal_expenses (user_id, date desc);
  end if;
  if to_regclass('public.personal_labels') is not null then
    -- RLS on user_id, .order('created_at')
    create index if not exists idx_personal_labels_user_created
      on public.personal_labels (user_id, created_at);
  end if;
end $$;
