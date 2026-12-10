insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'wafflecim-images',
  'wafflecim-images',
  true,
  5242880,
  array['image/jpeg','image/png','image/webp']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

create policy "Wafflecim images public download"
on storage.objects
for select
to anon, authenticated
using (
  bucket_id = 'wafflecim-images'
  and storage.allow_any_operation(array['object.get_authenticated_info', 'object.get_authenticated'])
);

create policy "Wafflecim users upload own profile and business images"
on storage.objects
for insert
to authenticated
with check (
  bucket_id = 'wafflecim-images'
  and (
    (
      (storage.foldername(name))[1] = 'profiles'
      and (storage.foldername(name))[2] = (select auth.uid())::text
    )
    or
    (
      (storage.foldername(name))[1] = 'businesses'
      and exists (
        select 1
        from public.businesses b
        where b.id::text = (storage.foldername(name))[2]
          and b.owner_id = (select auth.uid())
      )
    )
  )
);

create policy "Wafflecim users update own profile and business images"
on storage.objects
for update
to authenticated
using (
  bucket_id = 'wafflecim-images'
  and (
    (
      (storage.foldername(name))[1] = 'profiles'
      and (storage.foldername(name))[2] = (select auth.uid())::text
    )
    or
    (
      (storage.foldername(name))[1] = 'businesses'
      and exists (
        select 1
        from public.businesses b
        where b.id::text = (storage.foldername(name))[2]
          and b.owner_id = (select auth.uid())
      )
    )
  )
)
with check (
  bucket_id = 'wafflecim-images'
  and (
    (
      (storage.foldername(name))[1] = 'profiles'
      and (storage.foldername(name))[2] = (select auth.uid())::text
    )
    or
    (
      (storage.foldername(name))[1] = 'businesses'
      and exists (
        select 1
        from public.businesses b
        where b.id::text = (storage.foldername(name))[2]
          and b.owner_id = (select auth.uid())
      )
    )
  )
);

create policy "Wafflecim users delete own profile and business images"
on storage.objects
for delete
to authenticated
using (
  bucket_id = 'wafflecim-images'
  and (
    (
      (storage.foldername(name))[1] = 'profiles'
      and (storage.foldername(name))[2] = (select auth.uid())::text
    )
    or
    (
      (storage.foldername(name))[1] = 'businesses'
      and exists (
        select 1
        from public.businesses b
        where b.id::text = (storage.foldername(name))[2]
          and b.owner_id = (select auth.uid())
      )
    )
  )
);
