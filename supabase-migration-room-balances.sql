-- ============================================================
-- Room balances computed in the database for the "Settle" tab.
-- Run once in Supabase Dashboard -> SQL Editor.
-- Safe to run again (CREATE OR REPLACE).
-- ============================================================
--
-- Before: the Settle tab downloaded every pending transaction with all of its
-- splits and summed them in the browser.
-- After: one aggregate query returns one row per user.
--
-- SECURITY INVOKER (the default) on purpose: the function runs with the caller's
-- rights, so the existing RLS policies on transactions / transaction_splits still
-- decide what a user can see. A non-member gets no rows.
--
-- Pending = settlement_id is null, the same filter the app already uses.
-- The app keeps a fallback to the old client-side sum when this function is not deployed.

create or replace function public.get_room_balances(p_room_id uuid)
returns table (user_id uuid, total_paid numeric, total_owed numeric)
language sql
stable
security invoker
set search_path = public
as $$
  with paid as (
    select t.paid_by as user_id, sum(t.amount) as total
    from transactions t
    where t.room_id = p_room_id and t.settlement_id is null
    group by t.paid_by
  ),
  owed as (
    select s.user_id, sum(s.amount) as total
    from transaction_splits s
    join transactions t on t.id = s.transaction_id
    where t.room_id = p_room_id and t.settlement_id is null
    group by s.user_id
  )
  select
    coalesce(p.user_id, o.user_id) as user_id,
    coalesce(p.total, 0)           as total_paid,
    coalesce(o.total, 0)           as total_owed
  from paid p
  full join owed o on o.user_id = p.user_id;
$$;

grant execute on function public.get_room_balances(uuid) to authenticated;
