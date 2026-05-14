      
CREATE TABLE IF NOT EXISTS users (
    user_id int PRIMARY KEY AUTO_INCREMENT,
    username varchar(50) NOT NULL UNIQUE,
    password varchar(255) NOT NULL,
    email varchar(100) NOT NULL UNIQUE,
    created_at datetime DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS posts (
    post_id int PRIMARY KEY AUTO_INCREMENT,
    user_id int NOT NULL,
    content text NOT NULL,
    created_at datetime DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_posts_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS comments (
    comment_id int PRIMARY KEY AUTO_INCREMENT,
    post_id int NOT NULL,
    user_id int NOT NULL,
    content text NOT NULL,
    created_at datetime DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comments_post FOREIGN KEY (post_id) REFERENCES posts (post_id) ON DELETE CASCADE,
    CONSTRAINT fk_comments_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS friends (
    user_id int NOT NULL,
    friend_id int NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'pending',
    PRIMARY KEY (user_id, friend_id),
    CONSTRAINT fk_friends_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT fk_friends_friend FOREIGN KEY (friend_id) REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT chk_status CHECK (status IN ('pending', 'accepted')),
    CONSTRAINT chk_self_add_friend CHECK (user_id != friend_id)
);

CREATE TABLE IF NOT EXISTS likes (
    user_id int NOT NULL,
    post_id int NOT NULL,
    PRIMARY KEY (user_id, post_id),
    CONSTRAINT fk_likes_user FOREIGN KEY (user_id) REFERENCES users (user_id) ON DELETE CASCADE,
    CONSTRAINT fk_likes_post FOREIGN KEY (post_id) REFERENCES posts (post_id) ON DELETE CASCADE
);

INSERT INTO users (username, password, email)
VALUES
    ('warmdev', 'hashed_password_1', 'warmdev@example.com'),
    ('mai_phuong', 'hashed_password_2', 'maiphuong@example.com'),
    ('john_doe', 'hashed_password_3', 'john@example.com'),
    ('alice', 'hashed_password_4', 'alice@example.com'),
    ('bob', 'hashed_password_5', 'bob@example.com');

INSERT INTO posts (user_id, content)
VALUES
    (1, 'Hello mọi người, đây là bài viết đầu tiên của mình!'),
    (1, 'Hôm nay học MySQL Stored Procedure khá căng.'),
    (2, 'Một ngày đẹp trời để đi cà phê.'),
    (3, 'Đang tìm hiểu về database design.'),
    (4, 'Ai có tài liệu học SQL hay không?'),
    (5, 'Vừa hoàn thành project social network mini.');

INSERT INTO comments (post_id, user_id, content)
VALUES
    (1, 2, 'Chào mừng bro lên sóng!'),
    (1, 3, 'Bài đầu tiên chất đó.'),
    (2, 4, 'Stored Procedure ban đầu hơi khó nhưng quen là ổn.'),
    (2, 5, 'Tui cũng đang học phần này.'),
    (3, 1, 'Đi cà phê học SQL luôn không?'),
    (4, 2, 'Database design quan trọng lắm.'),
    (5, 1, 'Có nha, tui gửi sau.'),
    (6, 3, 'Project nghe hay đó!');

INSERT INTO friends (user_id, friend_id, status)
VALUES
    (1, 2, 'accepted'),
    (1, 3, 'accepted'),
    (1, 4, 'pending'),
    (2, 3, 'accepted'),
    (2, 5, 'pending'),
    (3, 4, 'accepted'),
    (4, 5, 'accepted');

INSERT INTO likes (user_id, post_id)
VALUES
    (2, 1),
    (3, 1),
    (4, 1),
    (5, 1),
    (1, 3),
    (3, 3),
    (5, 3),
    (1, 4),
    (2, 4),
    (4, 4),
    (1, 5),
    (2, 5),
    (5, 5),
    (1, 6),
    (3, 6),
    (4, 6);

-- 4.1 Truy vấn & Phân quyền (Views)
-- REQ-01: Hiển thị hồ sơ người dùng an toàn
create or replace view vw_UserInfo AS
SELECT
    user_id,
    username,
    email,
    created_at
FROM
    users;

-- REQ-02: Báo cáo tương tác bài viết
-- Cách 1:
CREATE OR REPLACE VIEW vw_PostStatistics AS
SELECT
    p.post_id,
    p.content,
    u.username,
    count(DISTINCT l.user_id) AS like_count,
    count(DISTINCT cm.comment_id) AS comment_count
FROM
    posts p
    JOIN users u ON p.user_id = u.user_id
    LEFT JOIN likes l ON p.post_id = l.post_id
    LEFT JOIN comments cm ON p.post_id = cm.post_id
GROUP BY
    p.post_id,
    p.content,
    u.username;

-- Cách 2:
CREATE OR REPLACE VIEW vw_PostStatistics AS
SELECT
    p.post_id,
    p.content,
    u.username,
    COALESCE(l.like_count, 0) AS like_count,
    COALESCE(cm.comment_count, 0) AS comment_count
FROM
    posts p
    JOIN users u ON p.user_id = u.user_id
    LEFT JOIN (
        SELECT
            post_id,
            COUNT(*) AS like_count
        FROM
            likes
        GROUP BY
            post_id) l ON p.post_id = l.post_id
    LEFT JOIN (
        SELECT
            post_id,
            COUNT(*) AS comment_count
        FROM
            comments
        GROUP BY
            post_id) cm ON p.post_id = cm.post_id;

-- 4.2 Xử lý Nghiệp vụ (STORED PROCEDURES)
-- REQ-03: Đăng ký người dùng mới
DELIMITER //
CREATE PROCEDURE sp_RegisterUser (IN p_username varchar(50), IN p_password varchar(255), IN p_email varchar(100))
BEGIN
DECLARE
    existsEmail int DEFAULT 0;
    SELECT
        COUNT(*) INTO existsEmail
    FROM
        users
    WHERE
        email = p_email;
    IF existsEmail > 0 THEN
        SELECT
            'Email đã tồn tại, vui lòng sử dụng email khác.' AS message;
    ELSE
        INSERT INTO users (username, password, email)
            VALUES (p_username, p_password, p_email);
        SELECT
            'Đăng ký thành công!' AS message;
    END IF;
END //
DELIMITER ;
    CALL sp_RegisterUser ('warmdevul', 'hashed_password_6', 'warm@hihi.com');
    -- REQ-04: Đăng bài viết mới
    DELIMITER //
    CREATE PROCEDURE sp_Posting (IN p_user_id int, IN p_content text, out p_post_id int)
BEGIN
    INSERT INTO posts (user_id, content)
        VALUES (p_user_id, p_content);

SET p_post_id = LAST_INSERT_ID ();

END //
DELIMITER ;

CALL sp_Posting (1, 'Đây là bài viết mới từ stored procedure!', @new_post_id);

SELECT
    @new_post_id AS new_post_id;

-- REQ-05: Lấy danh sách bạn bè phân trang
DELIMITER //
CREATE PROCEDURE sp_GetFriendsList (IN p_user_id int, IN p_limit int, IN p_offset int)
BEGIN
    SELECT
        u.username, u.email
    FROM
        friends f
        JOIN users u ON f.friend_id = u.user_id
    WHERE
        f.user_id = p_user_id AND f.status = 'accepted'
    LIMIT p_limit OFFSET p_offset;

END //
DELIMITER ;

CALL sp_GetFriendsList (1, 1, 0);

-- 5.1 Hiệu năng truy vấn (Performance)
-- REQ-06: Tối ưu hóa Newsfeed
CREATE INDEX idx_post_created_at ON posts (created_at);

-- 5.2 Toàn vẹn dữ liệu (Data Integrity)
-- REQ-07: Xóa dữ liệu phân tầng (Cascade Delete)

    