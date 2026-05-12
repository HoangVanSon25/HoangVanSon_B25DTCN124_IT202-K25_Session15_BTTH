DROP DATABASE IF EXISTS mini_social_network;
CREATE DATABASE mini_social_network;
USE mini_social_network;

-- bảng users
CREATE TABLE users (
    user_id INT PRIMARY KEY AUTO_INCREMENT,
    username VARCHAR(50) UNIQUE NOT NULL,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- bảng posts
CREATE TABLE posts (
    post_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    comment_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- fulltext search
CREATE FULLTEXT INDEX idx_posts_content
ON posts(content);

-- bảng comments
CREATE TABLE comments (
    comment_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    user_id INT,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (post_id)
    REFERENCES posts(post_id),

    FOREIGN KEY (user_id)
    REFERENCES users(user_id)
);

-- bảng likes
CREATE TABLE likes (
    like_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    post_id INT,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    UNIQUE(user_id, post_id),

    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    FOREIGN KEY (post_id)
    REFERENCES posts(post_id)
);

-- bảng friends
CREATE TABLE friends (
    friendship_id INT PRIMARY KEY AUTO_INCREMENT,
    user_id INT,
    friend_id INT,
    status VARCHAR(20) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (user_id)
    REFERENCES users(user_id),

    FOREIGN KEY (friend_id)
    REFERENCES users(user_id)
);

-- bảng log
CREATE TABLE post_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    post_id INT,
    post_content TEXT,
    deleted_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- users
INSERT INTO users(username, password, email)
VALUES
('alice', '123456', 'alice@gmail.com'),
('bob', '123456', 'bob@gmail.com'),
('charlie', '123456', 'charlie@gmail.com');

-- posts
INSERT INTO posts(user_id, content)
VALUES
(1, 'Hello from Alice'),
(2, 'Learning MySQL Trigger'),
(3, 'Database project is interesting');

-- likes
INSERT INTO likes(user_id, post_id)
VALUES
(2, 1),
(3, 1),
(1, 2);

-- comments
INSERT INTO comments(post_id, user_id, content)
VALUES
(1, 2, 'Nice post'),
(1, 3, 'Very good'),
(2, 1, 'Keep learning');

-- friends
INSERT INTO friends(user_id, friend_id, status)
VALUES
(1, 2, 'accepted'),
(1, 3, 'pending');


-- Câu 1
CREATE VIEW view_user_info AS 
SELECT user_id, username, email, created_at FROM users;

select * from view_user_info

-- câu 2
DELIMITER //

DROP PROCEDURE IF EXISTS sp_add_user //

CREATE PROCEDURE sp_add_user (
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    -- 1. Kiểm tra trùng Username
    IF EXISTS (SELECT 1 FROM users WHERE username = p_username) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Username bị trùng!';
    
    -- 2. Kiểm tra trùng Email
    ELSEIF EXISTS (SELECT 1 FROM users WHERE email = p_email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Email bị trùng!';
    
    -- 3. Nếu không trùng thì Insert
    ELSE
        INSERT INTO users (username, password, email) 
        VALUES (p_username, p_password, p_email);
        
        -- Thông báo thành công (tùy chọn)
        SELECT 'Đăng ký tài khoản thành công!' AS status;
    END IF;
END //

DELIMITER ;

call sp_add_user('alice2','1234', 'alice2@gmail.com');

-- câu 3
-- 3.1
DELIMITER //
create trigger tg_after_like_insert
after insert on likes
for each row
begin
	update posts
    set like_count = like_count + 1
    where post_id = new.post_id ;
end //

DELIMITER ; 
drop trigger tg_after_like_insert;

select* from posts;

insert into likes (post_id, user_id)
values (3, 2);
 
 
-- 3.2
DELIMITER //
create trigger tg_after_like_delete
after delete on likes
for each row
begin
    if (select like_count from posts where post_id = OLD.post_id) > 0 then
        update posts
        set like_count = like_count - 1
        where post_id = OLD.post_id; -- Sửa ở đây
    else 
        update posts
        set like_count = 0
        where post_id = OLD.post_id; -- Sửa ở đây
    end if;
end //
DELIMITER ;

-- 3.3 
DELIMITER //
create trigger tg_after_comment_insert
after insert on comments
for each row
begin
	update posts
    set comment_count = comment_count + 1
    where post_id = new.post_id ;
end //
DELIMITER ;

 -- 3.4 

DELIMITER //
create trigger tg_after_comment_delete
after delete on comments
for each row
begin

	if (select comment_count from posts where (post_id = OLD.post_id)) > 0 then
		update posts
		set comment_count = comment_count - 1
		where post_id = new.post_id ;
    else 
		update posts
		set comment_count = 0
		where post_id = new.post_id ;
	end if;
end //
DELIMITER ; 


-- 4
DELIMITER //
create procedure sp_user_activity_report()

begin 
	select 
		u.user_id, u.username,
        count(distinct p.post_id) as total_posts,
        count(distinct l.post_id) as total_likes,
        count(distinct c.comment_id) as total_comments
    from users u
    left join posts p on u.user_id = p.user_id
    left join likes l on l.user_id = u.user_id
    left join comments c on c.user_id = u.user_id
	group by u.user_id, u.username;
end //
DELIMITER ;


-- 5
DELIMITER //
create procedure sp_delete_user (
	IN p_user_id INT
)
begin 
	DECLARE exit handler for sqlexception
    begin
        -- Nếu có bất kỳ lỗi nào xảy ra, quay ngược lại trạng thái ban đầu
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Lỗi: Không thể xóa tài khoản, hệ thống đã Rollback!';
    end;
	start transaction;
    delete from likes where p_user_id = user_id;
    
    delete from comments where p_user_id = user_id;
    
    delete from friends where p_user_id = user_id or friend_id = p_user_id;
    
    delete from likes where post_id in (select post_id from posts where user_id = p_user_id);
    
    delete from comments where post_id in (select post_id from posts where user_id = p_user_id);
    delete from posts where user_id = p_user_id;
    DELETE FROM users WHERE user_id = p_user_id;
    COMMIT;

    select 'Xóa tài khoản thành công!' as status;
end //
DELIMITER ;

-- câu 6

DELIMITER //

create trigger tg_before_friend_insert
before insert on friends
FOR EACH ROW
begin

    if new.user_id = new.friend_id then
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Lỗi: Bạn không thể tự kết bạn với chính mình!';
    end if;

    if exists (
        select 1 from friends 
        where (user_id = new.user_id and friend_id = new.friend_id) 
           or (user_id = new.friend_id and friend_id = new.user_id)
    ) then
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Lỗi: Mối quan hệ bạn bè này đã tồn tại hoặc đang chờ xác nhận!';
    end if;
end //

DELIMITER ;





