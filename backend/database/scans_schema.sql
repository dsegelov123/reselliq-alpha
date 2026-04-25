-- Table to log every live scan and its AI identification result
CREATE TABLE IF NOT EXISTS public.scans_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
    image_url TEXT NOT NULL,
    brand TEXT,
    pattern_name TEXT,
    estimated_value_gbp DECIMAL(10, 2),
    confidence_score FLOAT,
    ai_analysis_raw JSONB,
    status TEXT DEFAULT 'pending' -- pending, completed, failed
);

-- Enable Realtime so the Flutter app sees the result instantly
ALTER PUBLICATION supabase_realtime ADD TABLE public.scans_log;

-- Storage Policy: Allow anyone to upload to the 'scans' bucket for this test
-- (In production, we'd restrict this to authenticated users)
INSERT INTO storage.buckets (id, name, public) VALUES ('scans', 'scans', true)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "Allow public uploads to scans"
ON storage.objects FOR INSERT
TO public
WITH CHECK (bucket_id = 'scans');

CREATE POLICY "Allow public select from scans"
ON storage.objects FOR SELECT
TO public
USING (bucket_id = 'scans');
