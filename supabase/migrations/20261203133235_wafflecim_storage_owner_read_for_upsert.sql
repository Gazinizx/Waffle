create policy "Wafflecim owners read own images"
on storage.objects
for select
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