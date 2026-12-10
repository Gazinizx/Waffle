drop policy if exists "Wafflecim users upload own profile and business images" on storage.objects;
drop policy if exists "Wafflecim users update own profile and business images" on storage.objects;
drop policy if exists "Wafflecim users delete own profile and business images" on storage.objects;
drop policy if exists "Wafflecim owners read own images" on storage.objects;

create policy "Wafflecim users upload own profile and business images"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'wafflecim-images'
  and (
    ((storage.foldername(storage.objects.name))[1] = 'profiles'
      and (storage.foldername(storage.objects.name))[2] = (select auth.uid())::text)
    or
    ((storage.foldername(storage.objects.name))[1] = 'businesses'
      and exists (
        select 1 from public.businesses b
        where b.id::text = (storage.foldername(storage.objects.name))[2]
          and b.owner_id = (select auth.uid())
      ))
  )
);

create policy "Wafflecim users update own profile and business images"
on storage.objects for update to authenticated
using (
  bucket_id = 'wafflecim-images'
  and (
    ((storage.foldername(storage.objects.name))[1] = 'profiles'
      and (storage.foldername(storage.objects.name))[2] = (select auth.uid())::text)
    or
    ((storage.foldername(storage.objects.name))[1] = 'businesses'
      and exists (
        select 1 from public.businesses b
        where b.id::text = (storage.foldername(storage.objects.name))[2]
          and b.owner_id = (select auth.uid())
      ))
  )
)
with check (
  bucket_id = 'wafflecim-images'
  and (
    ((storage.foldername(storage.objects.name))[1] = 'profiles'
      and (storage.foldername(storage.objects.name))[2] = (select auth.uid())::text)
    or
    ((storage.foldername(storage.objects.name))[1] = 'businesses'
      and exists (
        select 1 from public.businesses b
        where b.id::text = (storage.foldername(storage.objects.name))[2]
          and b.owner_id = (select auth.uid())
      ))
  )
);

create policy "Wafflecim users delete own profile and business images"
on storage.objects for delete to authenticated
using (
  bucket_id = 'wafflecim-images'
  and (
    ((storage.foldername(storage.objects.name))[1] = 'profiles'
      and (storage.foldername(storage.objects.name))[2] = (select auth.uid())::text)
    or
    ((storage.foldername(storage.objects.name))[1] = 'businesses'
      and exists (
        select 1 from public.businesses b
        where b.id::text = (storage.foldername(storage.objects.name))[2]
          and b.owner_id = (select auth.uid())
      ))
  )
);

create policy "Wafflecim owners read own images"
on storage.objects for select to authenticated
using (
  bucket_id = 'wafflecim-images'
  and (
    ((storage.foldername(storage.objects.name))[1] = 'profiles'
      and (storage.foldername(storage.objects.name))[2] = (select auth.uid())::text)
    or
    ((storage.foldername(storage.objects.name))[1] = 'businesses'
      and exists (
        select 1 from public.businesses b
        where b.id::text = (storage.foldername(storage.objects.name))[2]
          and b.owner_id = (select auth.uid())
      ))
  )
);
