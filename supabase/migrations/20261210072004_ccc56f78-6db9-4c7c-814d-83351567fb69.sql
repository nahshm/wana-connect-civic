CREATE TYPE public.feed_promotion_type AS ENUM ('paid_sponsorship', 'official_promotion');
CREATE TYPE public.feed_promotion_status AS ENUM ('draft', 'active', 'paused', 'completed');
GRANT USAGE ON TYPE public.feed_promotion_type, public.feed_promotion_status TO anon, authenticated, service_role;

CREATE TABLE public.feed_promotions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  promotion_type public.feed_promotion_type NOT NULL,
  organization_name text NOT NULL,
  title text NOT NULL,
  body text NOT NULL DEFAULT '',
  media jsonb NOT NULL DEFAULT '[]'::jsonb,
  cta_label text NOT NULL DEFAULT 'Learn more',
  destination_url text NOT NULL,
  status public.feed_promotion_status NOT NULL DEFAULT 'draft',
  starts_at timestamptz NOT NULL DEFAULT now(),
  ends_at timestamptz,
  created_by uuid NOT NULL DEFAULT auth.uid(),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.feed_promotions TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.feed_promotions TO authenticated;
GRANT ALL ON public.feed_promotions TO service_role;
ALTER TABLE public.feed_promotions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "Anyone can view live feed promotions" ON public.feed_promotions
  FOR SELECT TO anon, authenticated
  USING (
    (status = 'active' AND starts_at <= now() AND (ends_at IS NULL OR ends_at > now()))
    OR public.is_admin((SELECT auth.uid()))
  );
CREATE POLICY "Admins can create feed promotions" ON public.feed_promotions
  FOR INSERT TO authenticated
  WITH CHECK (public.is_admin((SELECT auth.uid())) AND created_by = (SELECT auth.uid()));
CREATE POLICY "Admins can update feed promotions" ON public.feed_promotions
  FOR UPDATE TO authenticated
  USING (public.is_admin((SELECT auth.uid())))
  WITH CHECK (public.is_admin((SELECT auth.uid())));
CREATE POLICY "Admins can delete feed promotions" ON public.feed_promotions
  FOR DELETE TO authenticated
  USING (public.is_admin((SELECT auth.uid())));

CREATE INDEX feed_promotions_active_schedule_idx
  ON public.feed_promotions (starts_at, created_at)
  WHERE status = 'active';

CREATE OR REPLACE FUNCTION public.validate_feed_promotion()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  media_count integer;
  video_count integer;
  image_count integer;
BEGIN
  IF NULLIF(BTRIM(NEW.organization_name), '') IS NULL OR LENGTH(NEW.organization_name) > 160 THEN
    RAISE EXCEPTION 'Organization name is required and must be 160 characters or fewer';
  END IF;
  IF NULLIF(BTRIM(NEW.title), '') IS NULL OR LENGTH(NEW.title) > 200 THEN
    RAISE EXCEPTION 'Title is required and must be 200 characters or fewer';
  END IF;
  IF LENGTH(NEW.body) > 5000 THEN
    RAISE EXCEPTION 'Promotion text must be 5000 characters or fewer';
  END IF;
  IF NULLIF(BTRIM(NEW.cta_label), '') IS NULL OR LENGTH(NEW.cta_label) > 40 THEN
    RAISE EXCEPTION 'Button label is required and must be 40 characters or fewer';
  END IF;
  IF NEW.destination_url !~* '^https://[^[:space:]]+$' THEN
    RAISE EXCEPTION 'Destination must be a valid HTTPS URL';
  END IF;
  IF NEW.ends_at IS NOT NULL AND NEW.ends_at <= NEW.starts_at THEN
    RAISE EXCEPTION 'End date must be later than start date';
  END IF;
  IF NEW.media IS NULL OR jsonb_typeof(NEW.media) <> 'array' THEN
    RAISE EXCEPTION 'Promotion media must be a list';
  END IF;
  SELECT COUNT(*)::integer,
         COUNT(*) FILTER (WHERE item->>'type' LIKE 'video/%')::integer,
         COUNT(*) FILTER (WHERE item->>'type' LIKE 'image/%')::integer
    INTO media_count, video_count, image_count
    FROM jsonb_array_elements(NEW.media) AS item;
  IF media_count > 10 THEN
    RAISE EXCEPTION 'A promotion can include at most 10 media items';
  END IF;
  IF EXISTS (
    SELECT 1
    FROM jsonb_array_elements(NEW.media) AS item
    WHERE jsonb_typeof(item) <> 'object'
       OR NULLIF(item->>'path', '') IS NULL
       OR (item->>'type' NOT LIKE 'image/%' AND item->>'type' NOT LIKE 'video/%')
  ) THEN
    RAISE EXCEPTION 'Promotion media must contain an image or video path and type';
  END IF;
  IF video_count > 1 OR (video_count > 0 AND image_count > 0) THEN
    RAISE EXCEPTION 'A promotion can use one video or a photo carousel, not both';
  END IF;
  IF TG_OP = 'INSERT' THEN
    NEW.created_by := COALESCE(auth.uid(), NEW.created_by);
  ELSIF NEW.created_by IS DISTINCT FROM OLD.created_by THEN
    RAISE EXCEPTION 'Promotion creator cannot be changed';
  END IF;
  IF NEW.created_by IS NULL THEN
    RAISE EXCEPTION 'Promotion creator is required';
  END IF;
  RETURN NEW;
END;
$$;
CREATE TRIGGER validate_feed_promotion_before_write
  BEFORE INSERT OR UPDATE ON public.feed_promotions
  FOR EACH ROW EXECUTE FUNCTION public.validate_feed_promotion();
CREATE TRIGGER update_feed_promotions_updated_at
  BEFORE UPDATE ON public.feed_promotions
  FOR EACH ROW EXECUTE FUNCTION public.update_updated_at_column();