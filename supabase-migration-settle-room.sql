-- ============================================================
-- Close ("settle") a room in one atomic database call.
-- Run once in Supabase Dashboard -> SQL Editor.
-- Safe to run again (CREATE OR REPLACE).
-- ============================================================
--
-- Before: the app made 4 sequential requests (read pending transactions, read the
-- last settlement, insert the settlement, update the transactions). If the browser
-- stopped between the insert and the update, a settlement existed with no
-- transactions attached, and two people clicking at once created two settlements.
-- After: one call that does all of it in a single transaction.
--
-- Same rules as the old client code:
--   * only transactions with settlement_id IS NULL ("pending") are settled
--   * start_date = end_date of the room's latest settlement, otherwise the
--     earliest pending transaction date
--   * end_date = p_end_date, sent by the app so it stays the user's local date
--     (current_date on the server is UTC and can be a day off in Vietnam)
--   * total_amount = sum of the settled transactions
--   * returns NULL and changes nothing when there is nothing pending
--
-- New: concurrent calls for the same room are serialized, so the second one
-- finds nothing pending and returns NULL instead of creating a duplicate.
--
-- SECURITY INVOKER (the default): runs with the caller's rights, so the existing
-- RLS policies (room members may insert settlements and update transactions) apply.

create or replace function public.settle_room(p_room_id uuid, p_end_date date)
returns uuid
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_ids      uuid[];
  v_min_date date;
  v_total    numeric;
  v_prev_end date;
  v_id       uuid;
begin
  perform pg_advisory_xact_lock(hashtext('settle_room:' || p_room_id::text));

  select array_agg(t.id), min(t.date), coalesce(sum(t.amount), 0)
    into v_ids, v_min_date, v_total
  from transactions t
  where t.room_id = p_room_id and t.settlement_id is null;

  if v_ids is null then
    return null;
  end if;

  select s.end_date into v_prev_end
  from settlements s
  where s.room_id = p_room_id
  order by s.created_at desc
  limit 1;

  insert into settlements (room_id, start_date, end_date, total_amount)
  values (p_room_id, coalesce(v_prev_end, v_min_date), p_end_date, v_total)
  returning id into v_id;

  -- Only the rows counted above, like the old client code (a transaction added
  -- while this runs stays pending).
  update transactions set settlement_id = v_id where id = any(v_ids);

  return v_id;
end;
$$;

grant execute on function public.settle_room(uuid, date) to authenticated;
