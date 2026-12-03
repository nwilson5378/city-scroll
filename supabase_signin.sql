-- =====================================================================
-- City Scroll: Google sign-in for business accounts
-- How to use: Supabase dashboard > SQL Editor > New query > paste this whole file > Run.
-- Run it once, after supabase_setup.sql and supabase_safety.sql.
--
-- Accounts made with "Continue with Google" start as explorer accounts.
-- If the person picked "I'm a business" first, the app calls this right after
-- sign-up to switch the new account to a business account. It only works on
-- an account created in the last 15 minutes that has no business yet, so
-- existing accounts can't change type.
-- =====================================================================
create function public.choose_business_role() returns void
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  update public.profiles set role = 'business'
  where id = auth.uid()
    and role = 'explorer'
    and created_at > now() - interval '15 minutes'
    and not exists (select 1 from public.businesses where owner = auth.uid());
end;
$$;

revoke all on function public.choose_business_role() from public, anon;
grant execute on function public.choose_business_role() to authenticated;
