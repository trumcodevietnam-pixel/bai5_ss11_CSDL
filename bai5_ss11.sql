CREATE DATABASE bai5;
USE bai5;

--  Xử lý luồng
-- 1. Chốt 1 (Bẫy dữ liệu): Kiểm tra trạng thái bệnh nhân. Nếu là 'Completed' -> Dừng & Báo lỗi.
-- 2. Gọi Procedure phụ: Tìm mã giường trống (Bed_ID) tại khoa mới.
-- 3. Chốt 2 (Bẫy Overbooking): Nếu Procedure phụ trả về NULL -> Báo lỗi "Hết giường" & Giữ nguyên giường cũ.
-- 4. Thực hiện chuyển: Giải phóng giường cũ -> Cập nhật giường mới -> Trả kết quả.

-- Thiết kế I/O:
-- Procedure phụ (FindAvailableBed): Nhận IN p_dept_id, trả ra OUT p_bed_id
-- Procedure Master (TransferPatient): Nhận IN p_patient_id, IN p_target_dept_id, trả ra OUT p_new_bed_id và OUT p_status_message

-- Triển khai code và kiểm thử

-- tạo dữ liệu mẫu
CREATE TABLE Departments (
id INT PRIMARY KEY,
name VARCHAR(100)
);

CREATE TABLE Beds (
id INT PRIMARY KEY, 
dept_id INT, 
status ENUM('Available', 'Occupied') DEFAULT 'Available'
);

CREATE TABLE Patients (
id INT PRIMARY KEY, 
name VARCHAR(100), 
current_bed_id INT, 
status ENUM('Active', 'Completed') DEFAULT 'Active'
);

INSERT INTO Departments VALUES (1, 'Emergency'), (2, 'Pediatrics');
INSERT INTO Beds VALUES (101, 1, 'Occupied'), (201, 2, 'Available'), (202, 2, 'Occupied');
INSERT INTO Patients VALUES (10, 'Nguyen Van A', 101, 'Active'), (20, 'Tran Thi B', NULL, 'Completed');

-- Procedure phụ: Tìm giường trống
DELIMITER //
CREATE PROCEDURE sp_FindAvailableBed(IN p_dept_id INT, OUT p_bed_id INT)
BEGIN
    -- Lấy giường đầu tiên còn trống của khoa đó
    SELECT id INTO p_bed_id 
    FROM Beds 
    WHERE dept_id = p_dept_id AND status = 'Available' 
    LIMIT 1;
END //
DELIMITER ;

-- Procedure Master: Điều phối chuyển khoa
DELIMITER //
CREATE PROCEDURE sp_TransferPatient(
    IN p_patient_id INT, 
    IN p_dept_id INT,
    OUT p_final_bed_id INT,
    OUT p_message VARCHAR(255)
)
BEGIN
    DECLARE v_current_status VARCHAR(20);
    DECLARE v_old_bed_id INT;
    DECLARE v_found_bed_id INT;
    DECLARE v_dept_name VARCHAR(100);

    -- 1. Kiểm tra bệnh nhân có tồn tại và trạng thái hồ sơ
    SELECT status, current_bed_id INTO v_current_status, v_old_bed_id 
    FROM Patients WHERE id = p_patient_id;

    -- Kiểm tra tên khoa
    SELECT name INTO v_dept_name FROM Departments WHERE id = p_dept_id;

    IF v_current_status IS NULL THEN
        SET p_message = 'Error: Patient not found.';
    ELSEIF v_current_status = 'Completed' THEN
        SET p_message = 'Refused: Patient already discharged.';
    ELSEIF v_dept_name IS NULL THEN
        SET p_message = 'Error: Target department does not exist.';
    ELSE
        -- 2. Gọi procedure phụ tìm giường
        CALL sp_FindAvailableBed(p_dept_id, v_found_bed_id);

        IF v_found_bed_id IS NULL THEN
            SET p_message = CONCAT('Refused: Department ', v_dept_name, ' is full.');
        ELSE
            -- 3. Thực hiện chuyển (Logic 1 chạm)
            -- Giải phóng giường cũ
            UPDATE Beds SET status = 'Available' WHERE id = v_old_bed_id;
            -- Khóa giường mới
            UPDATE Beds SET status = 'Occupied' WHERE id = v_found_bed_id;
            -- Cập nhật hồ sơ bệnh nhân
            UPDATE Patients SET current_bed_id = v_found_bed_id WHERE id = p_patient_id;

            SET p_final_bed_id = v_found_bed_id;
            SET p_message = 'Success: Patient transferred successfully.';
        END IF;
    END IF;
END //
DELIMITER ;

-- Nghiệm thu

-- 1 Thành công: Chuyển bệnh nhân 10 sang khoa 2
CALL sp_TransferPatient(10, 2, @new_bed, @msg);
SELECT @new_bed AS NewBed, @msg AS Status;

-- 2 Bẫy hết giường: Tiếp tục chuyển thêm người vào khoa 2 (lúc này khoa 2 đã hết giường trống)
CALL sp_TransferPatient(10, 2, @new_bed, @msg); 
SELECT @new_bed AS NewBed, @msg AS Status;

-- 3 Bẫy đã xuất viện: Bệnh nhân 20 có status 'Completed'
CALL sp_TransferPatient(20, 2, @new_bed, @msg);
SELECT @new_bed AS NewBed, @msg AS Status;

-- 4 Sai mã khoa: Chuyển vào khoa 999 không tồn tại
CALL sp_TransferPatient(10, 999, @new_bed, @msg);
SELECT @new_bed AS NewBed, @msg AS Status;