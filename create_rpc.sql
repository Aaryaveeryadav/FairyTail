-- Couple RPC functions: rpc_create_couple and rpc_join_couple.
--
-- The canonical database schema (tables, RLS policies, storage buckets) is
-- defined in the files under supabase/migrations/. This script contains ONLY
-- the two RPC functions the PartnerLinking screen calls. It is safe to run
-- manually in the Supabase SQL editor; the same functions are also applied
-- automatically by the migration
-- supabase/migrations/20260731153200_create_couple_rpc_functions.sql.
--
-- NOTE: these functions assume the canonical schema already exists. They do
-- NOT create tables or policies here.

create extension if not exists pgcrypto;

-- RPC to create a couple and attach the calling user to it atomically.
create or replace function public.rpc_create_couple(invite_code_text text, start_date_text text default null)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$\ndeclare
  caller_id uuid := auth.uid();
  normalized_code text := upper(trim(invite_code_text));
  sid date := null;
  inserted record;
begin
  perform set_config('row_security', 'off', true);
  if caller_id is null then
    return jsonb_build_object('status','error','message','not_authenticated');
  end if;

  if normalized_code = '' then
    return jsonb_build_object('status','error','message','invalid_code');
  end if;

  if start_date_text is not null and start_date_text <> '' then
    begin
      sid := start_date_text::date;
    exception when others then
      return jsonb_build_object('status','error','message','invalid_start_date');
    end;
  end if;

  insert into couples (invite_code, start_date, created_at)
  values (normalized_code, sid, now())
  returning * into inserted;

  if not found then
    return jsonb_build_object('status','error','message','failed_create');
  end if;

  update profiles
  set couple_id = inserted.id
  where id = caller_id;

  return jsonb_build_object('status','ok','message','created','invite_code', normalized_code, 'couple_id', inserted.id::text);

exception when others then
  return jsonb_build_object('status','error','message', sqlerrm);
end;
$$;

-- RPC to join a couple by invite code and safely update partner links.
create or replace function public.rpc_join_couple(invite_code_text text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$\ndeclare
  caller_id uuid := auth.uid();
  c record;
  other_id uuid;
  normalized_code text := upper(trim(invite_code_text));
begin
  perform set_config('row_security', 'off', true);
  if caller_id is null then
    return jsonb_build_object('status','error','message','not_authenticated');
  end if;

  if normalized_code = '' then
    return jsonb_build_object('status','error','message','invalid_code');
  end if;

  select * into c
  from couples
  where invite_code = normalized_code
  limit 1;

  if not found then
    return jsonb_build_object('status','error','message','no_couple_found');
  end if;

  select id into other_id
  from profiles
  where couple_id = c.id
    and id <> caller_id
  limit 1;

  update profiles
  set couple_id = c.id,
      partner_id = case when other_id is not null then other_id else partner_id end
  where id = caller_id;

  if other_id is not null then
    update profiles
    set partner_id = caller_id
    where id = other_id;
    return jsonb_build_object('status','ok','message','paired','invite_code', normalized_code, 'partner_id', other_id::text);
  else
    return jsonb_build_object('status','ok','message','joined_space','invite_code', normalized_code);
  end if;

exception when others then
  return jsonb_build_object('status','error','message', sqlerrm);
end;
$$;

-- Restrict execute and grant to authenticated role.
revoke all on function public.rpc_create_couple(text, text) from public;
grant execute on function public.rpc_create_couple(text, text) to authenticated;

revoke all on function public.rpc_join_couple(text) from public;
grant execute on function public.rpc_join_couple(text) to authenticated;
