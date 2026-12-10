-- KINDO: permanently delete an archived contribution.
-- Run this migration in the Supabase SQL Editor before using the dashboard button.
-- The dashboard removes the associated objects from the kindo-media bucket first.
create or replace function public.admin_permanently_delete_kindo_post(p_post_id uuid)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted integer;
begin
  if (select auth.uid()) is null or not public.is_kindo_admin() then
    raise exception 'Administrator access required';
  end if;

  if not exists (
    select 1
    from public.kindo_posts
    where id = p_post_id
      and status = 'deleted'
  ) then
    raise exception 'Only archived contributions can be permanently deleted';
  end if;

  delete from public.kindo_post_media
  where post_id = p_post_id;

  delete from public.kindo_posts
  where id = p_post_id
    and status = 'deleted';

  get diagnostics v_deleted = row_count;
  if v_deleted <> 1 then
    raise exception 'Contribution was not deleted';
  end if;

  return v_deleted;
end;
$$;

revoke all on function public.admin_permanently_delete_kindo_post(uuid) from public;
revoke all on function public.admin_permanently_delete_kindo_post(uuid) from anon;
grant execute on function public.admin_permanently_delete_kindo_post(uuid) to authenticated;
