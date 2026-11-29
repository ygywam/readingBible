-- ==============================================================================
-- 📖 성경 대행진 웹앱: 원클릭 통합 초기화 SQL (Supabase 전용)
-- 복사 후 Supabase > SQL Editor에 붙여넣고 [Run]을 누르면 10초 만에 DB 구축이 완료됩니다!
-- ==============================================================================

-- 1. 성도 회원명부 테이블
CREATE TABLE IF NOT EXISTS bible_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    team TEXT NOT NULL,
    password TEXT,
    status TEXT DEFAULT '미가입', -- '가입완료' / '미가입'
    role TEXT DEFAULT 'member',   -- 'admin' / 'member'
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(name, team)
);

-- 2. 성경 읽기 기록 로그 테이블
CREATE TABLE IF NOT EXISTS bible_read_logs (
    id BIGSERIAL PRIMARY KEY,
    read_at TIMESTAMPTZ DEFAULT NOW(),
    name TEXT NOT NULL,
    team TEXT NOT NULL,
    book TEXT NOT NULL,
    chapter INT NOT NULL,
    lap INT DEFAULT 1,            -- 1독, 2독 등
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(name, team, book, chapter, lap)
);

-- 읽기 로그 고속 조회를 위한 인덱스
CREATE INDEX IF NOT EXISTS idx_bible_read_logs_user ON bible_read_logs (name, team);
CREATE INDEX IF NOT EXISTS idx_bible_read_logs_team ON bible_read_logs (team);
CREATE INDEX IF NOT EXISTS idx_bible_read_logs_date ON bible_read_logs (read_at);

-- 3. 오늘의 묵상 나눔 테이블
CREATE TABLE IF NOT EXISTS bible_devotions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    date DATE NOT NULL DEFAULT CURRENT_DATE,
    name TEXT NOT NULL,
    team TEXT NOT NULL,
    read_range TEXT,
    content TEXT,
    likes TEXT[] DEFAULT ARRAY[]::TEXT[], -- 좋아요 누른 성도 이름 배열
    created_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(date, name)
);

-- 4. 관리자 공지사항 테이블
CREATE TABLE IF NOT EXISTS bible_notices (
    id SERIAL PRIMARY KEY,
    status TEXT DEFAULT 'OFF',
    title TEXT,
    content TEXT,
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 5. 성경 66권 기본 메타데이터 테이블
CREATE TABLE IF NOT EXISTS bible_books (
    id SERIAL PRIMARY KEY,
    book_order INT NOT NULL,
    testament TEXT NOT NULL,        -- '구약' / '신약'
    book_name TEXT NOT NULL UNIQUE, -- '창세기', '출애굽기' ...
    total_chapters INT NOT NULL     -- 총 장수
);

-- 6. 성경 66권 기본 데이터 삽입
INSERT INTO bible_books (book_order, testament, book_name, total_chapters) 
VALUES 
    (1, '구약', '창세기', 50),
    (2, '구약', '출애굽기', 40),
    (3, '구약', '레위기', 27),
    (4, '구약', '민수기', 36),
    (5, '구약', '신명기', 34),
    (6, '구약', '여호수아', 24),
    (7, '구약', '사사기', 21),
    (8, '구약', '룻기', 4),
    (9, '구약', '사무엘상', 31),
    (10, '구약', '사무엘하', 24),
    (11, '구약', '열왕기상', 22),
    (12, '구약', '열왕기하', 25),
    (13, '구약', '역대상', 29),
    (14, '구약', '역대하', 36),
    (15, '구약', '에스라', 10),
    (16, '구약', '느헤미야', 13),
    (17, '구약', '에스더', 10),
    (18, '구약', '욥기', 42),
    (19, '구약', '시편', 150),
    (20, '구약', '잠언', 31),
    (21, '구약', '전도서', 12),
    (22, '구약', '아가', 8),
    (23, '구약', '이사야', 66),
    (24, '구약', '예레미야', 52),
    (25, '구약', '예레미야애가', 5),
    (26, '구약', '에스겔', 48),
    (27, '구약', '다니엘', 12),
    (28, '구약', '호세아', 14),
    (29, '구약', '요엘', 3),
    (30, '구약', '아모스', 9),
    (31, '구약', '오바댜', 1),
    (32, '구약', '요나', 4),
    (33, '구약', '미가', 7),
    (34, '구약', '나훔', 3),
    (35, '구약', '하박국', 3),
    (36, '구약', '스바냐', 3),
    (37, '구약', '학개', 2),
    (38, '구약', '스가랴', 14),
    (39, '구약', '말라기', 4),
    (40, '신약', '마태복음', 28),
    (41, '신약', '마가복음', 16),
    (42, '신약', '누가복음', 24),
    (43, '신약', '요한복음', 21),
    (44, '신약', '사도행전', 28),
    (45, '신약', '로마서', 16),
    (46, '신약', '고린도전서', 16),
    (47, '신약', '고린도후서', 13),
    (48, '신약', '갈라디아서', 6),
    (49, '신약', '에베소서', 6),
    (50, '신약', '빌립보서', 4),
    (51, '신약', '골로새서', 4),
    (52, '신약', '데살로니가전서', 5),
    (53, '신약', '데살로니가후서', 3),
    (54, '신약', '디모데전서', 6),
    (55, '신약', '디모데후서', 4),
    (56, '신약', '디도서', 3),
    (57, '신약', '빌레몬서', 1),
    (58, '신약', '히브리서', 13),
    (59, '신약', '야고보서', 5),
    (60, '신약', '베드로전서', 5),
    (61, '신약', '베드로후서', 3),
    (62, '신약', '요한일서', 5),
    (63, '신약', '요한이서', 1),
    (64, '신약', '요한삼서', 1),
    (65, '신약', '유다서', 1),
    (66, '신약', '요한계시록', 22)
ON CONFLICT (book_name) DO NOTHING;

-- 7. 기본 공지사항 레코드 삽입
INSERT INTO bible_notices (id, status, title, content) 
VALUES (1, 'OFF', '성경 대행진에 오신 것을 환영합니다!', '올 한 해 말씀을 깊이 묵상하고 통독의 기쁨을 함께 누리시길 기도합니다.')
ON CONFLICT (id) DO NOTHING;

-- 8. 초기 기본 관리자 계정 생성 (로그인용)
-- 이름: 관리자 / 소그룹: 교역자 / 비밀번호: admin1234
INSERT INTO bible_members (name, team, password, status, role)
VALUES ('관리자', '교역자', 'admin1234', '가입완료', 'admin')
ON CONFLICT (name, team) DO NOTHING;

-- 9. 통계 및 랭킹 조회용 고속 뷰(View) 생성
-- 9-1. 성도별 성경 책별 진행 요약 뷰 (당해 연도 시즌 자동 분리 & 초과 장수 클램핑 포함)
CREATE OR REPLACE VIEW bible_user_book_summary AS
SELECT 
    l.name, 
    l.team, 
    l.book, 
    MAX((l.lap - 1) * b.total_chapters + LEAST(l.chapter, b.total_chapters)) as max_read_chapters,
    MAX(l.read_at) as last_read_at
FROM bible_read_logs l
JOIN bible_books b ON l.book = b.book_name
WHERE l.read_at >= (DATE_TRUNC('year', CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Seoul') AT TIME ZONE 'Asia/Seoul')
  AND l.read_at < ((DATE_TRUNC('year', CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Seoul') + INTERVAL '1 year') AT TIME ZONE 'Asia/Seoul')
GROUP BY l.name, l.team, l.book;

-- 9-2. 개인별 순위 랭킹 뷰
CREATE OR REPLACE VIEW bible_view_individual_rankings AS
SELECT 
    s.name,
    s.team,
    SUM(s.max_read_chapters)::int as "totalScore",
    ROUND((SUM(s.max_read_chapters)::numeric / 1189.0) * 100, 1) as percent,
    FLOOR(SUM(s.max_read_chapters)::numeric / 1189.0)::int + 1 as lap,
    (
        SELECT sub.book 
        FROM bible_user_book_summary sub 
        WHERE sub.name = s.name AND sub.team = s.team 
        ORDER BY sub.last_read_at DESC LIMIT 1
    ) as "currentBook",
    (
        SELECT 
            CASE 
                WHEN (sub.max_read_chapters % b.total_chapters) = 0 THEN b.total_chapters 
                ELSE (sub.max_read_chapters % b.total_chapters) 
            END
        FROM bible_user_book_summary sub 
        JOIN bible_books b ON sub.book = b.book_name
        WHERE sub.name = s.name AND sub.team = s.team 
        ORDER BY sub.last_read_at DESC LIMIT 1
    ) as "currentChapter"
FROM bible_user_book_summary s
GROUP BY s.name, s.team
ORDER BY "totalScore" DESC;

-- 9-3. 소그룹 대항전 랭킹 뷰
CREATE OR REPLACE VIEW bible_view_team_rankings AS
WITH member_counts AS (
    SELECT team, COUNT(*)::int as "memberCount"
    FROM bible_members
    GROUP BY team
),
team_sums AS (
    SELECT 
        team, 
        SUM("totalScore") as sum_score
    FROM bible_view_individual_rankings
    GROUP BY team
)
SELECT 
    m.team,
    m."memberCount",
    ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) as "totalPercent",
    CASE 
        WHEN ((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100 > 0 
             AND (ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) % 100) = 0 THEN 100
        ELSE (ROUND(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0) * 100, 1) % 100)
    END as "displayPercent",
    FLOOR(((COALESCE(t.sum_score, 0)::numeric / GREATEST(m."memberCount", 1)) / 1189.0))::int + 1 as lap
FROM member_counts m
LEFT JOIN team_sums t ON m.team = t.team
ORDER BY "totalPercent" DESC;

-- 10. RLS 보안 정책 및 공개 웹앱 접근 허용 정책
ALTER TABLE bible_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE bible_read_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE bible_devotions ENABLE ROW LEVEL SECURITY;
ALTER TABLE bible_notices ENABLE ROW LEVEL SECURITY;
ALTER TABLE bible_books ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Allow public all on bible_members" ON bible_members;
CREATE POLICY "Allow public all on bible_members" ON bible_members FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow public all on bible_read_logs" ON bible_read_logs;
CREATE POLICY "Allow public all on bible_read_logs" ON bible_read_logs FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow public all on bible_devotions" ON bible_devotions;
CREATE POLICY "Allow public all on bible_devotions" ON bible_devotions FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow public all on bible_notices" ON bible_notices;
CREATE POLICY "Allow public all on bible_notices" ON bible_notices FOR ALL USING (true) WITH CHECK (true);

DROP POLICY IF EXISTS "Allow public all on bible_books" ON bible_books;
CREATE POLICY "Allow public all on bible_books" ON bible_books FOR ALL USING (true) WITH CHECK (true);

-- 뷰에 대한 접근 권한 부여
GRANT SELECT ON bible_user_book_summary TO anon, authenticated;
GRANT SELECT ON bible_view_individual_rankings TO anon, authenticated;
GRANT SELECT ON bible_view_team_rankings TO anon, authenticated;
