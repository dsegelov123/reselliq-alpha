-- Enable pgvector extension
create extension if not exists vector;

-- Table for the "Layer 2" Proprietary Intelligence
create table if not exists marketplace_items (
    id uuid primary key default gen_random_uuid(),
    title text not null,
    category text,
    brand text,
    pattern_name text,
    sold_price numeric(10, 2),
    currency text default 'GBP',
    sold_date timestamp with time zone,
    image_url text,
    -- The visual fingerprint (embedding)
    visual_embedding vector(1536),
    source_platform text default 'ebay_uk',
    source_url text,
    created_at timestamp with time zone default now()
);

-- Index for fast vector similarity search
create index on marketplace_items using ivfflat (visual_embedding vector_cosine_ops)
with (lists = 100);

-- Table for User Test Scans (The "Black Box" Logger)
create table if not exists test_scans (
    id uuid primary key default gen_random_uuid(),
    raw_image_url text,
    ai_guess_title text,
    matched_item_id uuid references marketplace_items(id),
    confidence_score numeric(5, 4),
    user_feedback_correct boolean,
    location_region text,
    created_at timestamp with time zone default now()
);
