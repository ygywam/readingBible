-- ==============================================================================
-- 회정교회 성경 대행진: 2027 새해 전환 통합 마이그레이션 SQL
-- Supabase > SQL Editor 에 전체 복사하여 [Run] 을 1회 실행해 주세요!
-- (기존 2026년 기록을 완벽하게 보존하면서, 로그인 아이디(login_id)와
--  연도별 시즌 자동 분리(season_year)를 활성화합니다.)
-- ==============================================================================

-- 1. bible_members: 동명이인 지원을 위한 login_id 컬럼 추가 및 기존 데이터 이관
ALTER TABLE bible_members ADD COLUMN IF NOT EXISTS login_id TEXT;

WITH ranked AS (
  SELECT
    id,
    name,
    team,
    ROW_NUMBER() OVER (
      PARTITION BY name
      ORDER BY CASE WHEN status = '가입완료' THEN 0 ELSE 1 END, created_at ASC, id ASC
    ) AS rn
  FROM bible_members
  WHERE login_id IS NULL OR login_id = ''
)
UPDATE bible_members m
SET login_id = CASE WHEN r.rn = 1 THEN r.name ELSE r.name || '_' || r.team END
FROM ranked r
WHERE m.id = r.id;

ALTER TABLE bible_members ALTER COLUMN login_id SET NOT NULL;
ALTER TABLE bible_members DROP CONSTRAINT IF EXISTS bible_members_name_team_key;
CREATE UNIQUE INDEX IF NOT EXISTS idx_bible_members_login_id_unique ON bible_members (login_id);

-- 2. bible_read_logs: 연도별 분리(season_year) & login_id 컬럼 추가
--    (2027년 성경읽기 기록이 2026년 기록을 덮어쓰지 않도록 보호)
ALTER TABLE bible_read_logs ADD COLUMN IF NOT EXISTS season_year INT;
ALTER TABLE bible_read_logs ADD COLUMN IF NOT EXISTS login_id TEXT;

UPDATE bible_read_logs
SET season_year = EXTRACT(YEAR FROM read_at AT TIME ZONE 'Asia/Seoul')::int
WHERE season_year IS NULL;

UPDATE bible_read_logs
SET login_id = name
WHERE login_id IS NULL OR login_id = '';

ALTER TABLE bible_read_logs
  ALTER COLUMN season_year SET DEFAULT EXTRACT(YEAR FROM CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Seoul')::int;
ALTER TABLE bible_read_logs ALTER COLUMN season_year SET NOT NULL;
ALTER TABLE bible_read_logs ALTER COLUMN login_id SET NOT NULL;

ALTER TABLE bible_read_logs DROP CONSTRAINT IF EXISTS bible_read_logs_name_team_book_chapter_lap_key;
ALTER TABLE bible_read_logs DROP CONSTRAINT IF EXISTS bible_read_logs_season_unique;
ALTER TABLE bible_read_logs
  ADD CONSTRAINT bible_read_logs_season_unique UNIQUE (login_id, team, book, chapter, lap, season_year);

CREATE INDEX IF NOT EXISTS idx_bible_read_logs_season_user ON bible_read_logs (season_year, login_id, team);

-- 3. 연도별 통계 뷰 (과거 2026년 및 현재 2027년 이후 모든 연도 지원)
DROP VIEW IF EXISTS bible_view_team_rankings;
DROP VIEW IF EXISTS bible_view_individual_rankings;
DROP VIEW IF EXISTS bible_user_book_summary;
DROP VIEW IF EXISTS bible_view_individual_rankings_by_year;
DROP VIEW IF EXISTS bible_user_book_summary_by_year;

-- 3-1. 연도별 성도/책 진행 요약 뷰
CREATE OR REPLACE VIEW bible_user_book_summary_by_year AS
SELECT
    l.season_year,
    l.login_id,
    l.name,
    l.team,
    l.book,
    MAX((l.lap - 1) * b.total_chapters + LEAST(l.chapter, b.total_chapters)) AS max_read_chapters,
    MAX(l.read_at) AS last_read_at
FROM bible_read_logs l
JOIN bible_books b ON l.book = b.book_name
GROUP BY l.season_year, l.login_id, l.name, l.team, l.book;

-- 3-2. 연도별 개인 순위 뷰
CREATE OR REPLACE VIEW bible_view_individual_rankings_by_year AS
SELECT
    s.season_year,
    s.login_id,
    s.name,
    s.team,
    SUM(s.max_read_chapters)::int AS "totalScore",
    ROUND((SUM(s.max_read_chapters)::numeric / 1189.0) * 100, 1) AS percent,
    FLOOR(SUM(s.max_read_chapters)::numeric / 1189.0)::int + 1 AS lap,
    (
        SELECT sub.book
        FROM bible_user_book_summary_by_year sub
        WHERE sub.season_year = s.season_year
          AND sub.login_id = s.login_id
          AND sub.team = s.team
        ORDER BY sub.last_read_at DESC LIMIT 1
    ) AS "currentBook",
    (
        SELECT
            CASE
                WHEN (sub.max_read_chapters % b.total_chapters) = 0 THEN b.total_chapters
                ELSE (sub.max_read_chapters % b.total_chapters)
            END
        FROM bible_user_book_summary_by_year sub
        JOIN bible_books b ON sub.book = b.book_name
        WHERE sub.season_year = s.season_year
          AND sub.login_id = s.login_id
          AND sub.team = s.team
        ORDER BY sub.last_read_at DESC LIMIT 1
    ) AS "currentChapter"
FROM bible_user_book_summary_by_year s
GROUP BY s.season_year, s.login_id, s.name, s.team
ORDER BY "totalScore" DESC;

-- 3-3. 당해 연도(KST) 책별 요약 뷰
CREATE OR REPLACE VIEW bible_user_book_summary AS
SELECT
    login_id,
    name,
    team,
    book,
    max_read_chapters,
    last_read_at
FROM bible_user_book_summary_by_year
WHERE season_year = EXTRACT(YEAR FROM CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Seoul')::int;

-- 3-4. 당해 연도(KST) 개인 순위 뷰
CREATE OR REPLACE VIEW bible_view_individual_rankings AS
SELECT
    login_id,
    name,
    team,
    "totalScore",
    percent,
    lap,
    "currentBook",
    "currentChapter"
FROM bible_view_individual_rankings_by_year
WHERE season_year = EXTRACT(YEAR FROM CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Seoul')::int
ORDER BY "totalScore" DESC;

-- 3-5. 당해 연도(KST) 소그룹 대항전 순위 뷰
CREATE OR REPLACE VIEW bible_view_team_rankings AS
WITH member_counts AS (
    SELECT team, COUNT(*)::int AS "memberCount"
    FROM bible_members
    GROUP BY team
),
team_sums AS (
    SELECT
        team,
        SUM("totalScore") AS sum_score
    FROM bible_view_individual_rankings
    GROUP BY team
)
SELECT
    m.team,
    m."memberCount",
    ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) AS "totalPercent",
    CASE
        WHEN ((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100 > 0
             AND (ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) % 100) = 0 THEN 100
        ELSE (ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) % 100)
    END AS "displayPercent",
    FLOOR(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0))::int + 1 AS lap
FROM member_counts m
LEFT JOIN team_sums t ON m.team = t.team
ORDER BY "totalPercent" DESC;

-- 4. anon / authenticated 조회 권한 부여
GRANT SELECT ON bible_user_book_summary_by_year TO anon, authenticated;
GRANT SELECT ON bible_view_individual_rankings_by_year TO anon, authenticated;
GRANT SELECT ON bible_user_book_summary TO anon, authenticated;
GRANT SELECT ON bible_view_individual_rankings TO anon, authenticated;
GRANT SELECT ON bible_view_team_rankings TO anon, authenticated;
