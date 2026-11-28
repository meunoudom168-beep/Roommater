-- Lynnaya News Feed shared file attachments (PDF, images, Office files, etc.)
-- Run in Supabase SQL Editor before deploying the updated app.
-- Existing PDF attachments continue to use the private pdf-files bucket.

alter table public.pms_news_posts
  add column if not exists attachment_storage_bucket text,
  add column if not exists attachment_mime_type text,
  add column if not exists attachment_file_size bigint;

-- Preserve compatibility for News Feed attachments uploaded before this migration.
update public.pms_news_posts
set attachment_storage_bucket = 'pdf-files'
where attachment_storage_path is not null
  and (attachment_storage_bucket is null or trim(attachment_storage_bucket) = '');

insert into storage.buckets (id, name, public, file_size_limit)
values ('news-feed-files', 'news-feed-files', false, 52428800)
on conflict (id) do update set
  public = false,
  file_size_limit = 52428800;

grant select, insert, delete on table public.pms_news_posts to anon, authenticated;
drop policy if exists "v80 news feed attachment select" on storage.objects;
create policy "v80 news feed attachment select"
on storage.objects for select to anon, authenticated
using (bucket_id = 'news-feed-files');

drop policy if exists "v80 news feed attachment upload" on storage.objects;
create policy "v80 news feed attachment upload"
on storage.objects for insert to anon, authenticated
with check (bucket_id = 'news-feed-files');

drop policy if exists "v80 news feed attachment delete" on storage.objects;
create policy "v80 news feed attachment delete"
on storage.objects for delete to anon, authenticated
using (bucket_id = 'news-feed-files');

grant select, insert, update, delete on table public.pms_news_posts to anon, authenticated;
drop policy if exists "v80 news feed attachment metadata read" on public.pms_news_posts;
create policy "v80 news feed attachment metadata read"
on public.pms_news_posts for select to anon, authenticated using (true);
drop policy if exists "v80 news feed attachment metadata insert" on public.pms_news_posts;
create policy "v80 news feed attachment metadata insert"
on public.pms_news_posts for insert to anon, authenticated
with check (length(trim(author_name)) > 0 and length(trim(content)) > 0);
drop policy if exists "v80 news feed attachment metadata delete" on public.pms_news_posts;
create policy "v80 news feed attachment metadata delete"
on public.pms_news_posts for delete to anon, authenticated using (true);
