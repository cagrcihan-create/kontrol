-- Yönetici, kayıtlı personeli bilgileriyle görür: e-posta, kayıt tarihi, son giriş, e-posta doğrulaması.
-- Yalnızca okur; hiçbir kaydı değiştirmez ya da silmez. Tekrar çalıştırılırsa zarar vermez.
create or replace function public.admin_list_staff()
returns table (
  id uuid, full_name text, business text, role text, approved boolean,
  email text, created_at timestamptz, last_sign_in_at timestamptz, email_confirmed_at timestamptz
)
language plpgsql
security definer
set search_path to 'public'
as $function$
begin
  if not exists (select 1 from public.profiles pr where pr.id = auth.uid() and pr.approved is true and pr.role in ('admin', 'yonetici')) then
    raise exception 'Bu bilgileri yalnızca yönetici görebilir';
  end if;
  return query
    select p.id, p.full_name, p.business, p.role, p.approved,
           u.email::text, u.created_at, u.last_sign_in_at, u.email_confirmed_at
    from public.profiles p
    join auth.users u on u.id = p.id
    order by p.full_name;
end;
$function$;

revoke all on function public.admin_list_staff() from public, anon;
grant execute on function public.admin_list_staff() to authenticated;
