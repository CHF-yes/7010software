-- S1 / MySQL 8.4 / 在已选择的空数据库中执行，默认引擎 InnoDB，字符集 utf8mb4。
-- 标识、UTC 时间、密码摘要由服务端提供。

CREATE TABLE `ROLE` (
  `id` BIGINT NOT NULL,
  `code` CHAR(2) NOT NULL,
  `name` VARCHAR(16) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE (code),
  CHECK ((code='R1' AND name='使用人员') OR (code='R2' AND name='管理人员') OR (code='R3' AND name='检修人员'))
);

CREATE TABLE `USER` (
  `id` BIGINT NOT NULL,
  `account` VARCHAR(32) NOT NULL,
  `name` VARCHAR(64) NOT NULL,
  `phone` VARCHAR(20) NOT NULL,
  `password_hash` CHAR(60) NOT NULL,
  `status` VARCHAR(8) NOT NULL,
  `role_id` BIGINT NOT NULL,
  PRIMARY KEY (`id`),
  FOREIGN KEY (`role_id`) REFERENCES `ROLE` (`id`),
  UNIQUE (account),
  CHECK (status IN ('启用','停用')),
  CHECK (TRIM(account) <> '' AND TRIM(name) <> '' AND TRIM(phone) <> '')
);

CREATE TABLE `TECHNICIAN_PROFILE` (
  `user_id` BIGINT NOT NULL,
  `specialty` VARCHAR(64) NOT NULL,
  `on_duty` BOOLEAN NOT NULL,
  PRIMARY KEY (`user_id`),
  FOREIGN KEY (`user_id`) REFERENCES `USER` (`id`),
  CHECK (on_duty IN (0,1)),
  CHECK (TRIM(specialty) <> '')
);

CREATE TABLE `BUILDING` (
  `id` BIGINT NOT NULL,
  `campus` VARCHAR(64) NOT NULL,
  `name` VARCHAR(100) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE (campus,name),
  CHECK (TRIM(campus) <> '' AND TRIM(name) <> '')
);

CREATE TABLE `WORK_ORDER` (
  `order_no` CHAR(16) NOT NULL,
  `type` VARCHAR(32) NOT NULL,
  `description` VARCHAR(1000) NOT NULL,
  `location_desc` VARCHAR(100) NOT NULL,
  `priority` VARCHAR(8) NOT NULL,
  `status` VARCHAR(12) NOT NULL,
  `submitted_at` DATETIME(3) NOT NULL,
  `finished_at` DATETIME(3) NULL,
  `finish_note` VARCHAR(500) NULL,
  `image_path` VARCHAR(512) NULL,
  `building_id` BIGINT NULL,
  `reporter_id` BIGINT NOT NULL,
  `technician_id` BIGINT NULL,
  PRIMARY KEY (`order_no`),
  FOREIGN KEY (`building_id`) REFERENCES `BUILDING` (`id`),
  FOREIGN KEY (`reporter_id`) REFERENCES `USER` (`id`),
  FOREIGN KEY (`technician_id`) REFERENCES `USER` (`id`),
  CHECK (type IN ('电力照明','给排水','门窗家具','多媒体与电脑','保洁','其他')),
  CHECK (priority IN ('一般','紧急')),
  CHECK (TRIM(description) <> '' AND TRIM(location_desc) <> ''),
  CHECK ((status IN ('待派单','已取消','已驳回') AND technician_id IS NULL) OR (status IN ('待接单','检修中','已完成') AND technician_id IS NOT NULL)),
  CHECK ((status='已完成' AND finished_at IS NOT NULL AND finished_at >= submitted_at AND finish_note IS NOT NULL AND TRIM(finish_note) <> '') OR (status <> '已完成' AND finished_at IS NULL AND finish_note IS NULL))
);

CREATE TABLE `ORDER_LOG` (
  `id` BIGINT NOT NULL,
  `order_no` CHAR(16) NOT NULL,
  `operator_id` BIGINT NOT NULL,
  `action` VARCHAR(24) NOT NULL,
  `operated_at` DATETIME(3) NOT NULL,
  `note` TEXT NULL,
  PRIMARY KEY (`id`),
  FOREIGN KEY (`order_no`) REFERENCES `WORK_ORDER` (`order_no`),
  FOREIGN KEY (`operator_id`) REFERENCES `USER` (`id`),
  CHECK (action IN ('提交','审核并派单','调整优先级','改派','接单','完工','驳回','撤销')),
  CHECK (action NOT IN ('调整优先级','改派','驳回','撤销') OR (note IS NOT NULL AND TRIM(note) <> ''))
);

CREATE TABLE `PRIORITY_RULE` (
  `id` BIGINT NOT NULL,
  `order_type` VARCHAR(32) NOT NULL,
  `default_priority` VARCHAR(8) NOT NULL,
  `modified_by` BIGINT NOT NULL,
  PRIMARY KEY (`id`),
  FOREIGN KEY (`modified_by`) REFERENCES `USER` (`id`),
  UNIQUE (order_type),
  CHECK (order_type IN ('电力照明','给排水','门窗家具','多媒体与电脑','保洁','其他')),
  CHECK (default_priority IN ('一般','紧急'))
);

CREATE INDEX ix_reporter ON WORK_ORDER(reporter_id, status, submitted_at);
CREATE INDEX ix_tasks ON WORK_ORDER(technician_id, status, submitted_at);
CREATE INDEX ix_queue ON WORK_ORDER(status, priority, submitted_at, order_no);
CREATE INDEX ix_history ON ORDER_LOG(order_no, operated_at, id);

INSERT INTO `ROLE` (id,code,name) VALUES (1,'R1','使用人员'),(2,'R2','管理人员'),(3,'R3','检修人员');
-- 在应用初始化时先创建管理账号，再用实际管理人 ID 初始化六条默认规则。
