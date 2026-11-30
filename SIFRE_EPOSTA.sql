-- Yönetici, personelin şifresini yenisiyle değiştirebilir ve e-postasını düzeltebilir.
-- Şifreler görülemez (Supabase şifreleri geri çevrilemez biçimde saklar); yalnızca yenisi konur.
-- Başka bir yöneticinin hesabı bu ekrandan değiştirilemez (kendi hesabı değiştirilebilir).
-- Hiçbir kayıt silinmez. Tekrar çalıştırılırsa zarar vermez.

create or replace function public.admin_update_login(target uuid, new_email text default null, new_password text default null)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  tgt public.profiles%rowtype;
  em text := lower(trim(coalesce(new_email, '')));
  pw text := coalesce(new_password, '');
begin
  if not exists (select 1 from public.profiles pr where pr.id = auth.uid() and pr.approved is true and pr.role in ('admin', 'yonetici')) then
    raise exception 'Bu işlemi yalnızca yönetici yapabilir';
  end if;

  select * into tgt from public.profiles where id = target;
  if not found then raise exception 'Personel bulunamadı'; end if;
  if tgt.role in ('admin', 'yonetici') and target <> auth.uid() then
    raise exception 'Başka bir yöneticinin hesabı buradan değiştirilemez';
  end if;

  if em = '' and pw = '' then raise exception 'Değiştirilecek bir bilgi girin'; end if;

  if pw <> '' then
    if length(pw) < 6 then raise exception 'Şifre en az 6 karakter olmalı'; end if;
    update auth.users set encrypted_password = extensions.crypt(pw, extensions.gen_salt('bf')), updated_at = now()
    where id = target;
  end if;

  if em <> '' then
    if em !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'Geçerli bir e-posta adresi girin'; end if;
    if exists (select 1 from auth.users where lower(email) = em and id <> target) then
      raise exception 'Bu e-posta başka bir hesapta kayıtlı';
    end if;
    -- Yönetici değiştirdiği için yeni adres doğrulanmış sayılır; personel hemen giriş yapabilir.
    update auth.users set email = em, email_confirmed_at = coalesce(email_confirmed_at, now()), updated_at = now()
    where id = target and lower(coalesce(email, '')) <> em;
    update auth.identities set identity_data = jsonb_set(identity_data, '{email}', to_jsonb(em)), updated_at = now()
    where user_id = target and provider = 'email';
  end if;
end;
$function$;

revoke all on function public.admin_update_login(uuid, text, text) from public, anon;
grant execute on function public.admin_update_login(uuid, text, text) to authenticated;
