/*
# Create couple RPC functions

1. Purpose
   Provides the atomic "create space" and "join space" operations used by the
   PartnerLinking screen:
     - rpc_create_couple(invite_code, start_date) : create a couple and attach
       the caller to it.
     - rpc_join_couple(invite_code)              : join an existing couple and
       link the two partners to each other.

2. Schema
   These functions assume the CANONICAL schema already exists (see
   20260731152334_create_couples_and_profiles_schema.sql and
   20260731152348_add_couples_profiles_policies.sql). They do NOT create
   tables or policies. profiles has no `updated_at` column in the canonical
   schema, so the functions do not write to it.

3. Security
   SECURITY DEFINER with search_path = public, callable only by the
   `authenticated` role. Row security is disabled only inside the function
   body to perform the atomic profile updates without recursing through the
   profiles RLS policies.
*/

-- RPC to create a couple and attach the calling user to it atomically.
CREATE OR REPLACE FUNCTION public.rpc_create_couple(
  invite_code_text text,
  start_date_text text DEFAULT null
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  caller_id uuid := auth.uid();
  normalized_code text := upper(trim(invite_code_text));
  sid date := null;
  inserted record;
BEGIN
  PERFORM set_config('row_security', 'off', true);

  IF caller_id IS NULL THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'not_authenticated');
  END IF;

  IF normalized_code = '' THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'invalid_code');
  END IF;

  IF start_date_text IS NOT NULL AND start_date_text <> '' THEN
    BEGIN
      sid := start_date_text::date;
    EXCEPTION WHEN others THEN
      RETURN jsonb_build_object('status', 'error', 'message', 'invalid_start_date');
    END IF;
  END IF;

  INSERT INTO couples (invite_code, start_date, created_at)
  VALUES (normalized_code, sid, now())
  RETURNING * INTO inserted;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'failed_create');
  END IF;

  UPDATE profiles
  SET couple_id = inserted.id
  WHERE id = caller_id;

  RETURN jsonb_build_object(
    'status', 'ok',
    'message', 'created',
    'invite_code', normalized_code,
    'couple_id', inserted.id::text
  );

EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('status', 'error', 'message', sqlerrm);
END;
$$;

-- RPC to join a couple by invite code and safely link partners.
CREATE OR REPLACE FUNCTION public.rpc_join_couple(invite_code_text text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  caller_id uuid := auth.uid();
  c record;
  other_id uuid;
  normalized_code text := upper(trim(invite_code_text));
BEGIN
  PERFORM set_config('row_security', 'off', true);

  IF caller_id IS NULL THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'not_authenticated');
  END IF;

  IF normalized_code = '' THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'invalid_code');
  END IF;

  SELECT * INTO c
  FROM couples
  WHERE invite_code = normalized_code
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('status', 'error', 'message', 'no_couple_found');
  END IF;

  SELECT id INTO other_id
  FROM profiles
  WHERE couple_id = c.id
    AND id <> caller_id
  LIMIT 1;

  UPDATE profiles
  SET couple_id = c.id,
      partner_id = CASE WHEN other_id IS NOT NULL THEN other_id ELSE partner_id END
  WHERE id = caller_id;

  IF other_id IS NOT NULL THEN
    UPDATE profiles
    SET partner_id = caller_id
    WHERE id = other_id;

    RETURN jsonb_build_object(
      'status', 'ok',
      'message', 'paired',
      'invite_code', normalized_code,
      'partner_id', other_id::text
    );
  ELSE
    RETURN jsonb_build_object(
      'status', 'ok',
      'message', 'joined_space',
      'invite_code', normalized_code
    );
  END IF;

EXCEPTION WHEN others THEN
  RETURN jsonb_build_object('status', 'error', 'message', sqlerrm);
END;
$$;

REVOKE ALL ON FUNCTION public.rpc_create_couple(text, text) FROM public;
GRANT EXECUTE ON FUNCTION public.rpc_create_couple(text, text) TO authenticated;

REVOKE ALL ON FUNCTION public.rpc_join_couple(text) FROM public;
GRANT EXECUTE ON FUNCTION public.rpc_join_couple(text) TO authenticated;
