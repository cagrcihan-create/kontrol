-- Yönetici bir kullanıcıyı uygulamadan "kaldırır": kişi giriş yapamaz ve listelerden kalkar.
-- SİLME YOK: hesabı, geçmiş checklistleri ve eksik işleri olduğu gibi durur; "Geri al" ile geri gelir.
-- Yönetici kendini ya da başka bir yöneticiyi kaldıramaz.
-- Yalnızca yeni bir sütun ve fonksiyon ekler. Tekrar çalıştırılırsa zarar vermez.

alter table public.profiles add column if not exists removed boolean not null default false;

create or replace function public.admin_set_removed(target uuid, remove boolean)
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  tgt public.profiles%rowtype;
begin
  if not exists (select 1 from public.profiles pr where pr.id = auth.uid() and pr.approved is true and pr.role in ('admin', 'yonetici')) then
    raise exception 'Bu işlemi yalnızca yönetici yapabilir';
  end if;
  select * into tgt from public.profiles where id = target;
  if not found then raise exception 'Kullanıcı bulunamadı'; end if;
  if target = auth.uid() then raise exception 'Kendi hesabını kaldıramazsın'; end if;
  if tgt.role in ('admin', 'yonetici') then raise exception 'Yönetici hesabı buradan kaldırılamaz'; end if;

  if remove then
    -- Girişi kapat: onayı kaldır, yeni girişi engelle
    update public.profiles set removed = true, approved = false where id = target;
    -- Girişi engelle; açık oturumu da yenilenemez (banned), veriye erişimi onay kaldırıldığı için hemen kapanır
    update auth.users set banned_until = 'infinity', updated_at = now() where id = target;
  else
    -- Geri al: kişi tekrar listede, onay bekleyen olarak döner; yönetici onaylayınca girer
    update public.profiles set removed = false where id = target;
    update auth.users set banned_until = null, updated_at = now() where id = target;
  end if;
end;
$function$;

revoke all on function public.admin_set_removed(uuid, boolean) from public, anon;
grant execute on function public.admin_set_removed(uuid, boolean) to authenticated;
