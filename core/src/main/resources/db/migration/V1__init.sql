CREATE EXTENSION IF NOT EXISTS vector;

-- Bağlı kaynaklar (dosya sistemi, Postgres, S3, GitHub)
CREATE TABLE sources (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  type       text NOT NULL CHECK (type IN ('fs', 'postgres', 's3', 'github')),
  name       text NOT NULL UNIQUE,
  config     jsonb NOT NULL DEFAULT '{}',
  created_at timestamptz NOT NULL DEFAULT now()
);

-- Her doküman; external_id kaynağın kendi kimliği (dosya yolu, S3 key, repo yolu)
CREATE TABLE documents (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  source_id    uuid NOT NULL REFERENCES sources(id),
  external_id  text NOT NULL,
  title        text,
  content_hash text NOT NULL,
  version      int  NOT NULL DEFAULT 1,
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  deleted_at   timestamptz,
  UNIQUE (source_id, external_id)
);

-- Kim görebilir: kullanıcı ya da grup
CREATE TABLE document_acl (
  document_id    uuid NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
  principal_type text NOT NULL CHECK (principal_type IN ('user', 'group')),
  principal_id   text NOT NULL,
  PRIMARY KEY (document_id, principal_type, principal_id)
);
CREATE INDEX document_acl_principal_idx ON document_acl (principal_type, principal_id);

-- Grup üyelikleri
CREATE TABLE group_members (
  group_id text NOT NULL,
  user_id  text NOT NULL,
  PRIMARY KEY (group_id, user_id)
);
CREATE INDEX group_members_user_idx ON group_members (user_id);

-- Dokümanın parçaları; tsv metinden otomatik üretilir
CREATE TABLE chunks (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  document_id uuid NOT NULL REFERENCES documents(id) ON DELETE CASCADE,
  ordinal     int  NOT NULL,
  text        text NOT NULL,
  tsv         tsvector GENERATED ALWAYS AS (to_tsvector('simple', text)) STORED,
  embedding   vector(384),
  UNIQUE (document_id, ordinal)
);

-- İşlenecek olaylar (Hafta 2'de SKIP LOCKED ile tüketilecek)
CREATE TABLE ingest_jobs (
  id           bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  payload      jsonb NOT NULL,
  status       text NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending', 'running', 'done', 'failed')),
  attempts     int  NOT NULL DEFAULT 0,
  locked_until timestamptz,
  last_error   text,
  created_at   timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ingest_jobs_pending_idx ON ingest_jobs (created_at) WHERE status = 'pending';

-- Kim ne aradı, hangi chunk'lar döndü
CREATE TABLE audit_log (
  id                 bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id            text NOT NULL,
  query              text NOT NULL,
  returned_chunk_ids uuid[] NOT NULL DEFAULT '{}',
  created_at         timestamptz NOT NULL DEFAULT now()
);
