-- ========================================================
-- 회정교회 성경 대행진: 초고속 랭킹 조회를 위한 통계 뷰 (View)
-- (2027년 전환 완료: season_year & login_id 기준 연도별 분리 지원)
-- ========================================================

DROP VIEW IF EXISTS bible_view_team_rankings;
DROP VIEW IF EXISTS bible_view_individual_rankings;
DROP VIEW IF EXISTS bible_user_book_summary;
DROP VIEW IF EXISTS bible_view_individual_rankings_by_year;
DROP VIEW IF EXISTS bible_user_book_summary_by_year;

-- 1. 연도별 성도별 성경 책 진행 요약 뷰 (초과 장수 클램핑 적용)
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

-- 2. 연도별 개인별 순위 랭킹 뷰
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

-- 3. 당해 연도(KST) 책별 요약 뷰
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

-- 4. 당해 연도(KST) 개인 순위 뷰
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

-- 5. 당해 연도(KST) 소그룹 대항전 랭킹 뷰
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

-- 6. 뷰에 대한 anon 조회 권한 부여
GRANT SELECT ON bible_user_book_summary_by_year TO anon, authenticated;
GRANT SELECT ON bible_view_individual_rankings_by_year TO anon, authenticated;
GRANT SELECT ON bible_user_book_summary TO anon, authenticated;
GRANT SELECT ON bible_view_individual_rankings TO anon, authenticated;
GRANT SELECT ON bible_view_team_rankings TO anon, authenticated;
